//! Roc migrations: each one takes a slot of the step pool, and its step replays the Roc schema data
//! inside the transaction that the framework opens.

use std::sync::OnceLock;

use laravel::console::{Commands, Console, clap};
use laravel::db::schema::{Blueprint, ColumnDefinition};
use laravel::foundation::ApplicationBuilder;
use laravel::db::{__Migration, __Step, __StepFuture, AnyTransaction, Migrations};
use serde::{Deserialize, Serialize};

mod make;

mod cache_tables {
    laravel::cache::tables!();
}

mod queue_tables {
    laravel::queue::tables!();
}

// Keep equal to `Migration.limit` in `platform/Migration.roc`.
pub const POOL_SIZE: usize = 1024;

#[derive(Clone, Default, Deserialize, Serialize)]
#[serde(default)]
pub struct MigrationDescription {
    pub name: String,
    pub schemas: Vec<SchemaDescription>,
}

#[derive(Clone, Default, Deserialize, Serialize)]
#[serde(default)]
pub struct SchemaDescription {
    pub operation: String,
    pub table: String,
    pub items: Vec<ItemDescription>,
}

#[derive(Clone, Default, Deserialize, Serialize)]
#[serde(default)]
pub struct ItemDescription {
    pub kind: String,
    pub name: String,
    pub modifiers: Vec<ModifierDescription>,
}

#[derive(Clone, Default, Deserialize, Serialize)]
#[serde(default)]
pub struct ModifierDescription {
    pub name: String,
    pub value: u64,
}

// Each name must be `&'static str`, so the table lives for the whole process. The command `test`
// configures one application per test from the same description, so the first one fills it.
static TABLE: OnceLock<Vec<MigrationDescription>> = OnceLock::new();

const PRUNE: &str = "`schema:dump --prune` deletes the `.rs` migrations of a Rust app. A Roc app keeps its \
migrations in database/migrations/Migrations.roc. Run `schema:dump` without `--prune`, then remove the \
migrations from `all` yourself";

pub fn install(builder: ApplicationBuilder, list: Vec<MigrationDescription>) -> ApplicationBuilder {
    builder.with_migrations(register(list)).with_commands(|commands: &mut Commands, _| {
        commands.add::<MakeMigration>();
    })
}

/// `schema:dump --prune` deletes files that a Roc app does not have. The framework command is
/// private, so the host refuses the flag before the framework parses the arguments.
pub fn refuse_prune(arguments: &[String]) -> Result<(), String> {
    let command = arguments.iter().skip(1).find(|argument| !argument.starts_with('-'));
    if command.map(String::as_str) == Some("schema:dump") && arguments.iter().any(|argument| argument == "--prune") {
        Err(PRUNE.to_owned())
    } else {
        Ok(())
    }
}

/// Create a migration.
#[derive(clap::Parser)]
#[command(name = "make:migration")]
struct MakeMigration {
    /// What the migration does, such as `create_posts_table`.
    name: String,
    /// The table to create.
    #[arg(long, value_name = "TABLE", conflicts_with = "table")]
    create: Option<String>,
    /// The table to change.
    #[arg(long, value_name = "TABLE")]
    table: Option<String>,
}

#[laravel::console::command]
impl MakeMigration {
    async fn handle(self, console: &mut Console) -> laravel::Result<()> {
        let stamp = laravel::now().strftime("%Y_%m_%d_%H%M%S").to_string();
        let base = &laravel::config().app.base_path;
        let made = make::make(base, &stamp, &self.name, self.create.as_deref(), self.table.as_deref()).map_err(laravel::Error::msg)?;
        console.success(format!("Migration created at `{}`.", made.path));
        if let Some(make::Registration { import, entry }) = made.by_hand {
            console.warn("database/migrations/Migrations.roc is missing, or this command cannot edit its `all` list. Add these two lines to it, or the migration never runs:");
            console.line(format!("    {import}"));
            console.line(format!("    {entry}"));
        }
        Ok(())
    }
}

/// The migrations of the Roc description, one pool slot each, in app order.
fn register(list: Vec<MigrationDescription>) -> Migrations {
    let table = TABLE.get_or_init(|| list);
    assert!(table.len() <= POOL_SIZE, "{} migrations, and the pool has {POOL_SIZE} slots", table.len());
    let steps = pool();
    let registered = table
        .iter()
        .zip(steps)
        .map(|(migration, step)| __Migration::__new(migration.name.as_str(), step))
        .collect();
    Migrations::__new(fingerprint(table), false, registered)
}

/// FNV-1a of the migration data, so a changed migration rebuilds the test database and the
/// number does not change with the Rust version.
fn fingerprint(table: &[MigrationDescription]) -> u64 {
    let text = serde_json::to_string(table).expect("the migration data serializes");
    text.bytes().fold(0xcbf2_9ce4_8422_2325, |hash, byte| (hash ^ u64::from(byte)).wrapping_mul(0x0100_0000_01b3))
}

fn step<'a, const SLOT: usize>(tx: &'a mut AnyTransaction<'_>) -> __StepFuture<'a> {
    Box::pin(replay(SLOT, tx))
}

macro_rules! block {
    ($steps:ident, $high:literal, $($low:literal)*) => {
        $( $steps.push(__Step::Transaction(step::<{ $high * 32 + $low }>)); )*
    };
}

macro_rules! pool {
    ($($high:literal)*) => {
        fn pool() -> Vec<__Step> {
            let mut steps = Vec::with_capacity(POOL_SIZE);
            $( block!(steps, $high, 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31); )*
            steps
        }
    };
}

pool!(0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31);

async fn replay(slot: usize, tx: &mut AnyTransaction<'_>) -> laravel::Result<()> {
    run(&TABLE.get().expect("the host fills the table before configure")[slot], tx).await
}

async fn run(migration: &MigrationDescription, tx: &mut AnyTransaction<'_>) -> laravel::Result<()> {
    for schema in &migration.schemas {
        match (schema.operation.as_str(), schema.table.as_str()) {
            ("framework", "cache") => cache_tables::migrate(tx).await?,
            ("framework", "queue") => queue_tables::migrate(tx).await?,
            ("create" | "table", _) => {
                let mut problem = None;
                let define = |table: &mut Blueprint| {
                    for item in &schema.items {
                        if let Err(message) = apply(table, item) {
                            problem.get_or_insert(message);
                        }
                    }
                };
                // The blueprint runs inside the call, so `problem` is set before the check below.
                let change = if schema.operation == "create" {
                    tx.schema().create(&schema.table, define)
                } else {
                    tx.schema().alter(&schema.table, define)
                };
                if let Some(message) = problem {
                    return Err(laravel::Error::msg(format!("migration '{}', table '{}': {message}", migration.name, schema.table)));
                }
                change.await?;
            }
            ("drop", _) => tx.schema().drop(&schema.table).await?,
            ("drop_if_exists", _) => tx.schema().drop_if_exists(&schema.table).await?,
            (operation, table) => {
                return Err(laravel::Error::msg(format!("migration '{}': unknown schema operation '{operation}' on '{table}'", migration.name)));
            }
        }
    }
    Ok(())
}

fn apply(table: &mut Blueprint, item: &ItemDescription) -> Result<(), String> {
    let name = item.name.as_str();
    if item.kind == "timestamps" {
        table.timestamps();
        return match item.modifiers.first() {
            Some(modifier) => Err(format!("`timestamps` takes no modifier `{}`", modifier.name)),
            None => Ok(()),
        };
    }
    let column = match item.kind.as_str() {
        "id" => table.id(),
        "increments" => table.increments(name),
        "big_increments" => table.big_increments(name),
        "integer" => table.integer(name),
        "big_integer" => table.big_integer(name),
        "small_integer" => table.small_integer(name),
        "tiny_integer" => table.tiny_integer(name),
        "float" => table.float(name),
        "double" => table.double(name),
        "boolean" => table.boolean(name),
        "char" => table.char(name),
        "string" => table.string(name),
        "text" => table.text(name),
        "medium_text" => table.medium_text(name),
        "long_text" => table.long_text(name),
        "json" => table.json(name),
        "date" => table.date(name),
        "date_time" => table.date_time(name),
        "time" => table.time(name),
        "timestamp" => table.timestamp(name),
        "binary" => table.binary(name),
        "uuid" => table.uuid(name),
        "ulid" => table.ulid(name),
        "foreign_id" => table.foreign_id(name),
        "remember_token" => table.remember_token(),
        "soft_deletes" => table.soft_deletes(),
        kind => return Err(format!("unknown column kind `{kind}`")),
    };
    // Modifiers before `constrained` go to the column, and modifiers after it go to the foreign key.
    let split = item.modifiers.iter().position(|modifier| modifier.name == "constrained");
    let (column_modifiers, key_modifiers) = item.modifiers.split_at(split.unwrap_or(item.modifiers.len()));
    for modifier in column_modifiers {
        if modifier.name == "cascade_on_delete" {
            return Err("`cascade_on_delete` must come after `constrained`".to_owned());
        }
        modify(column, modifier)?;
    }
    let Some((_, key_modifiers)) = key_modifiers.split_first() else {
        return Ok(());
    };
    if item.kind != "foreign_id" {
        return Err(format!("`constrained` needs a `foreign_id` column, not `{}`", item.kind));
    }
    let key = column.constrained();
    for modifier in key_modifiers {
        match modifier.name.as_str() {
            "cascade_on_delete" => key.cascade_on_delete(),
            "constrained" => return Err("`constrained` comes twice".to_owned()),
            name => return Err(format!("`{name}` must come before `constrained`")),
        };
    }
    Ok(())
}

fn modify(column: &mut ColumnDefinition, modifier: &ModifierDescription) -> Result<(), String> {
    match modifier.name.as_str() {
        "nullable" => column.nullable(),
        "unique" => column.unique(),
        "primary" => column.primary(),
        "index" => column.index(),
        "unsigned" => column.unsigned(),
        "use_current" => column.use_current(),
        "length" => column.length(u32::try_from(modifier.value).map_err(|_| format!("length {} is too large", modifier.value))?),
        name => return Err(format!("unknown modifier `{name}`")),
    };
    Ok(())
}

#[cfg(test)]
mod tests {
    use std::sync::atomic::{AtomicUsize, Ordering};

    use laravel::config::database::{ConnectionConfig, Database};
    use laravel::db::schema::ReferentialAction;
    use laravel::db::{AnyConnection, DatabaseManager};

    use super::{ItemDescription, MigrationDescription, ModifierDescription, SchemaDescription, run};

    // A file, not `sqlite::memory:`: each pooled connection to memory opens its own empty database.
    fn database() -> AnyConnection {
        static NEXT: AtomicUsize = AtomicUsize::new(0);
        let file = format!("roc-host-migrations-{}-{}.sqlite", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed));
        let path = std::env::temp_dir().join(file);
        let _ = std::fs::remove_file(&path);
        DatabaseManager::new(&Database::default(), std::env::temp_dir())
            .connect(ConnectionConfig::new(format!("sqlite://{}?mode=rwc", path.display())))
            .expect("the test database connects")
    }

    fn block_on<T>(future: impl Future<Output = T>) -> T {
        tokio::runtime::Builder::new_current_thread().enable_all().build().expect("a runtime").block_on(future)
    }

    fn item(kind: &str, name: &str, modifiers: &[&str]) -> ItemDescription {
        ItemDescription {
            kind: kind.to_owned(),
            name: name.to_owned(),
            modifiers: modifiers.iter().map(|name| ModifierDescription { name: (*name).to_owned(), value: 0 }).collect(),
        }
    }

    fn create(table: &str, items: Vec<ItemDescription>) -> SchemaDescription {
        SchemaDescription { operation: "create".to_owned(), table: table.to_owned(), items }
    }

    /// `users`, then `notes` with `note_user` as its user column.
    fn notes_migration(note_user: ItemDescription) -> MigrationDescription {
        MigrationDescription {
            name: "create_notes".to_owned(),
            schemas: vec![
                create("users", vec![item("id", "", &[])]),
                create("notes", vec![item("id", "", &[]), note_user, item("string", "title", &[])]),
            ],
        }
    }

    async fn migrate(db: &AnyConnection, migration: &MigrationDescription) -> laravel::Result<()> {
        db.transaction(async |tx| run(migration, tx).await).await
    }

    #[test]
    fn constrained_cascade_on_delete_adds_a_foreign_key_to_users_id() {
        let db = database();
        let migration = notes_migration(item("foreign_id", "user_id", &["constrained", "cascade_on_delete"]));
        let keys = block_on(async {
            migrate(&db, &migration).await.expect("the migration runs");
            db.schema().foreign_keys("notes").await.expect("the foreign keys")
        });
        assert_eq!(keys.len(), 1);
        assert_eq!(keys[0].columns, ["user_id"]);
        assert_eq!(keys[0].foreign_table, "users");
        assert_eq!(keys[0].foreign_columns, ["id"]);
        assert_eq!(keys[0].on_delete, ReferentialAction::Cascade);
    }

    fn cascading_notes() -> AnyConnection {
        let db = database();
        let migration = notes_migration(item("foreign_id", "user_id", &["constrained", "cascade_on_delete"]));
        block_on(migrate(&db, &migration)).expect("the migration runs");
        db
    }

    #[test]
    fn deleting_a_user_deletes_its_notes() {
        let db = cascading_notes();
        let remaining = block_on(async {
            db.query("insert into users (id) values (1), (2)").statement().await.expect("the users");
            db.query("insert into notes (user_id, title) values (1, 'a'), (1, 'b'), (2, 'c')").statement().await.expect("the notes");
            db.query("delete from users where id = 1").statement().await.expect("the delete");
            db.query("select count(*) from notes").scalar::<i64>().await.expect("the count")
        });
        assert_eq!(remaining, Some(1));
    }

    #[test]
    fn a_note_with_no_user_fails_to_insert() {
        let db = cascading_notes();
        let inserted = block_on(db.query("insert into notes (user_id, title) values (7, 'a')").statement());
        let error = inserted.err().expect("the insert fails").to_string();
        assert!(error.contains("FOREIGN KEY constraint failed"), "{error}");
    }

    #[test]
    fn nullable_before_constrained_makes_a_nullable_column() {
        let db = database();
        let migration = notes_migration(item("foreign_id", "user_id", &["nullable", "constrained"]));
        let (columns, keys) = block_on(async {
            migrate(&db, &migration).await.expect("the migration runs");
            (db.schema().columns("notes").await.expect("the columns"), db.schema().foreign_keys("notes").await.expect("the keys"))
        });
        let user_id = columns.iter().find(|column| column.name == "user_id").expect("the user_id column");
        assert!(user_id.nullable);
        assert_eq!(keys.len(), 1);
        assert_eq!(keys[0].foreign_table, "users");
    }

    fn migration_error(note_user: ItemDescription) -> String {
        let db = database();
        block_on(migrate(&db, &notes_migration(note_user))).err().expect("the migration fails").to_string()
    }

    #[test]
    fn cascade_on_delete_before_constrained_fails_the_migration() {
        let error = migration_error(item("foreign_id", "user_id", &["cascade_on_delete", "constrained"]));
        assert!(error.contains("table 'notes': `cascade_on_delete` must come after `constrained`"), "{error}");
    }

    #[test]
    fn cascade_on_delete_with_no_constrained_fails_the_migration() {
        let error = migration_error(item("foreign_id", "user_id", &["cascade_on_delete"]));
        assert!(error.contains("`cascade_on_delete` must come after `constrained`"), "{error}");
    }

    #[test]
    fn a_column_modifier_after_constrained_fails_the_migration() {
        let error = migration_error(item("foreign_id", "user_id", &["constrained", "nullable"]));
        assert!(error.contains("table 'notes': `nullable` must come before `constrained`"), "{error}");
    }

    #[test]
    fn constrained_on_a_column_that_is_not_foreign_id_fails_the_migration() {
        let error = migration_error(item("big_integer", "user_id", &["constrained"]));
        assert!(error.contains("table 'notes': `constrained` needs a `foreign_id` column, not `big_integer`"), "{error}");
    }
}
