//! Roc migrations: each one takes a slot of the step pool, and its step replays the Roc schema data
//! inside the transaction that the framework opens.

use std::sync::OnceLock;

use laravel::console::{Commands, clap};
use laravel::db::schema::{Blueprint, ColumnDefinition};
use laravel::foundation::ApplicationBuilder;
use laravel::db::{__Migration, __Step, __StepFuture, AnyTransaction, Migrations};
use serde::{Deserialize, Serialize};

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

const MAKE_MIGRATION: &str = "a Roc app writes each migration as data. Add a module to database/migrations/ \
that defines `migration = Migration.new(\"<date>_<name>\", [Schema.create(..)])`, then add it to \
`all` in database/migrations/Migrations.roc";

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

/// Create a migration. A Roc app writes migrations as Roc data, so this command only explains how.
#[derive(clap::Parser)]
#[command(name = "make:migration")]
struct MakeMigration {
    /// What the migration does, such as `create_posts_table`.
    #[arg(trailing_var_arg = true, allow_hyphen_values = true)]
    rest: Vec<String>,
}

#[laravel::console::command]
impl MakeMigration {
    async fn handle(self) -> laravel::Result<()> {
        Err(laravel::Error::msg(MAKE_MIGRATION))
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
    let migration = &TABLE.get().expect("the host fills the table before configure")[slot];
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
    item.modifiers.iter().try_for_each(|modifier| modify(column, modifier))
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
