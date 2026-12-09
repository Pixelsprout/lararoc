//! `make:migration` for a Roc app: writes the migration module and adds it to `Migrations.roc`.

use std::io::Write as _;
use std::path::Path;

use laravel::str::Str as _;

pub struct Made {
    /// The new file, relative to the base path.
    pub path: String,
    /// Set when `Migrations.roc` could not take the migration.
    pub by_hand: Option<Registration>,
}

/// The two lines that add a migration to `Migrations.roc`.
#[derive(Debug, PartialEq)]
pub struct Registration {
    pub import: String,
    pub entry: String,
}

pub fn make(base: &Path, stamp: &str, name: &str, create: Option<&str>, table: Option<&str>) -> Result<Made, String> {
    let snake = name.snake();
    if !is_name(&snake) {
        return Err(format!("migration name `{name}` can only have letters, digits, and underscores"));
    }
    if let Some(table) = [create, table].into_iter().flatten().find(|table| !is_name(table)) {
        return Err(format!("table name `{table}` can only have letters, digits, and underscores"));
    }
    let name = snake.as_str();
    let migration = format!("{stamp}_{name}");
    let module = format!("M{migration}");
    let path = format!("database/migrations/{module}.roc");
    let stub = match (table, create) {
        (Some(table), _) => Stub::Alter(table.to_owned()),
        (None, Some(table)) => Stub::Create(table.to_owned()),
        (None, None) => Stub::guess(name),
    };
    let contents = stub.contents(&module, &migration);
    let file = base.join(&path);
    let write = || {
        std::fs::create_dir_all(file.parent().expect("the path has a directory"))?;
        std::fs::OpenOptions::new().write(true).create_new(true).open(&file)?.write_all(contents.as_bytes())
    };
    write().map_err(|error| format!("failed to write `{path}`: {error}"))?;
    let import = format!("import {module}");
    let entry = format!("{module}.migration,");
    let list = base.join(MIGRATIONS);
    let registered = std::fs::read_to_string(&list)
        .ok()
        .and_then(|source| register(&source, &import, &entry))
        .is_some_and(|source| std::fs::write(&list, source).is_ok());
    let by_hand = (!registered).then_some(Registration { import, entry });
    Ok(Made { path, by_hand })
}

const MIGRATIONS: &str = "database/migrations/Migrations.roc";

/// The schema operation that the new migration starts with.
enum Stub {
    Create(String),
    Alter(String),
    Blank,
}

impl Stub {
    /// The table of a name such as `create_posts_table` or `add_slug_to_posts_table`.
    fn guess(name: &str) -> Self {
        if let Some(table) = name.strip_prefix("create_").and_then(table_of) {
            return Self::Create(table.to_owned());
        }
        table_after_marker(name).map_or(Self::Blank, |table| Self::Alter(table.to_owned()))
    }

    fn contents(&self, module: &str, migration: &str) -> String {
        let (imports, schemas) = match self {
            Self::Create(table) => (
                "import pf.Migration\nimport pf.Schema\nimport pf.Table\n",
                format!("[\n\t\tSchema.create(\"{table}\", [\n\t\t\tTable.id(),\n\t\t\tTable.timestamps(),\n\t\t]),\n\t]"),
            ),
            Self::Alter(table) => ("import pf.Migration\nimport pf.Schema\n", format!("[\n\t\tSchema.table(\"{table}\", []),\n\t]")),
            Self::Blank => ("import pf.Migration\n", "[]".to_owned()),
        };
        format!(
            "{imports}\n{module} := [].{{\n\tmigration : Migration\n\tmigration = Migration.new(\"{migration}\", {schemas})\n}}\n"
        )
    }
}

/// `posts` from `posts_table` or `posts`.
fn table_of(rest: &str) -> Option<&str> {
    let table = rest.strip_suffix("_table").filter(|table| !table.is_empty()).unwrap_or(rest);
    (!table.is_empty()).then_some(table)
}

/// The table after the last `_to_`, `_from_`, or `_in_` that has a word before it and a table after it.
fn table_after_marker(name: &str) -> Option<&str> {
    let candidates = [name.strip_suffix("_table"), Some(name)];
    candidates.into_iter().flatten().find_map(|candidate| {
        (1..candidate.len()).rev().find_map(|start| {
            let rest = &candidate[start..];
            ["_to_", "_from_", "_in_"]
                .into_iter()
                .find_map(|marker| rest.strip_prefix(marker))
                .filter(|table| !table.is_empty())
        })
    })
}

/// `source` with `import` after its last import line and `entry` at the end of `all`.
fn register(source: &str, import: &str, entry: &str) -> Option<String> {
    let mut lines: Vec<String> = source.lines().map(str::to_owned).collect();
    let open = lines.iter().position(|line| line.trim() == "all = [")?;
    let close = open + lines[open..].iter().position(|line| line.trim() == "]")?;
    let entries: Vec<usize> = (open + 1..close).filter(|&index| !is_blank_or_comment(lines[index].trim())).collect();
    let (&last, others) = entries.split_last()?;
    let modules = others.iter().map(|&index| lines[index].trim().strip_suffix(".migration,"));
    if !modules.chain([module_of_last(lines[last].trim())]).all(|module| module.is_some_and(is_name)) {
        return None;
    }
    let trimmed = lines[last].trim_end();
    lines[last] = if trimmed.ends_with(',') { trimmed.to_owned() } else { format!("{trimmed},") };
    let indent = lines[last].chars().take_while(|c| c.is_whitespace()).collect::<String>();
    lines.insert(close, format!("{indent}{entry}"));
    let last_import = lines.iter().rposition(|line| line.starts_with("import "))?;
    lines.insert(last_import + 1, import.to_owned());
    Some(lines.join("\n") + "\n")
}

fn is_blank_or_comment(line: &str) -> bool {
    line.is_empty() || line.starts_with('#')
}

fn module_of_last(line: &str) -> Option<&str> {
    line.strip_suffix(',').unwrap_or(line).strip_suffix(".migration")
}

fn is_name(name: &str) -> bool {
    !name.is_empty() && name.chars().all(|c| c.is_ascii_alphanumeric() || c == '_')
}

#[cfg(test)]
mod tests {
    use super::{MIGRATIONS, Registration, make};
    use crate::test_support::TempDir;

    const STAMP: &str = "2026_12_09_101500";

    const TWO_MIGRATIONS: &str = "import pf.Migration
import M0001_01_01_000000_create_users_table
import M0001_01_01_000001_create_cache_table

Migrations := [].{
\tall : List(Migration)
\tall = [
\t\tM0001_01_01_000000_create_users_table.migration,
\t\tM0001_01_01_000001_create_cache_table.migration,
\t]
}
";

    fn read(dir: &TempDir, path: &str) -> String {
        std::fs::read_to_string(dir.path().join(path)).unwrap()
    }

    fn app(name: &str, migrations: &str) -> TempDir {
        let dir = TempDir::new(name);
        std::fs::create_dir_all(dir.path().join("database/migrations")).unwrap();
        std::fs::write(dir.path().join(MIGRATIONS), migrations).unwrap();
        dir
    }

    fn by_hand() -> Option<Registration> {
        Some(Registration {
            import: "import M2026_12_09_101500_create_posts_table".to_owned(),
            entry: "M2026_12_09_101500_create_posts_table.migration,".to_owned(),
        })
    }

    #[test]
    fn add_slug_to_posts_table_writes_a_migration_that_changes_posts() {
        let dir = TempDir::new("make-alter");
        let made = make(dir.path(), STAMP, "add_slug_to_posts_table", None, None).unwrap();
        assert_eq!(
            read(&dir, &made.path),
            "import pf.Migration
import pf.Schema

M2026_12_09_101500_add_slug_to_posts_table := [].{
\tmigration : Migration
\tmigration = Migration.new(\"2026_12_09_101500_add_slug_to_posts_table\", [
\t\tSchema.table(\"posts\", []),
\t])
}
"
        );
    }

    #[test]
    fn the_table_is_guessed_from_the_name_as_laravel_rust_does() {
        let dir = TempDir::new("make-guess");
        let schema = |name: &str| {
            let made = make(dir.path(), STAMP, name, None, None).unwrap();
            let contents = read(&dir, &made.path);
            contents.lines().find(|line| line.contains("Schema.")).unwrap_or_default().trim().to_owned()
        };
        assert_eq!(schema("create_posts"), "Schema.create(\"posts\", [");
        assert_eq!(schema("remove_slug_from_posts_table"), "Schema.table(\"posts\", []),");
        assert_eq!(schema("index_slug_in_posts"), "Schema.table(\"posts\", []),");
        assert_eq!(schema("move_tags_in_posts_to_articles_table"), "Schema.table(\"articles\", []),");
    }

    #[test]
    fn a_name_with_no_table_writes_an_empty_migration() {
        let dir = TempDir::new("make-blank");
        let made = make(dir.path(), STAMP, "backfill_slugs", None, None).unwrap();
        assert_eq!(
            read(&dir, &made.path),
            "import pf.Migration

M2026_12_09_101500_backfill_slugs := [].{
\tmigration : Migration
\tmigration = Migration.new(\"2026_12_09_101500_backfill_slugs\", [])
}
"
        );
    }

    #[test]
    fn create_and_table_options_name_the_table() {
        let dir = TempDir::new("make-options");
        let created = make(dir.path(), STAMP, "posts_v2", Some("posts"), None).unwrap();
        assert!(read(&dir, &created.path).contains("\t\tSchema.create(\"posts\", [\n"));
        let changed = make(dir.path(), "2026_12_09_101501", "create_posts_table", None, Some("articles")).unwrap();
        assert!(read(&dir, &changed.path).contains("\t\tSchema.table(\"articles\", []),\n"));
    }

    #[test]
    fn a_name_or_table_with_other_characters_writes_nothing() {
        let dir = TempDir::new("make-invalid");
        let name = make(dir.path(), STAMP, "create-posts", None, None).err().unwrap();
        assert_eq!(name, "migration name `create-posts` can only have letters, digits, and underscores");
        let table = make(dir.path(), STAMP, "create_posts", Some("po\"sts"), None).err().unwrap();
        assert_eq!(table, "table name `po\"sts` can only have letters, digits, and underscores");
        assert!(!dir.path().join("database").exists());
    }

    #[test]
    fn an_existing_migration_file_is_not_overwritten() {
        let dir = app("make-exists", TWO_MIGRATIONS);
        let made = make(dir.path(), STAMP, "create_posts_table", None, None).unwrap();
        std::fs::write(dir.path().join(&made.path), "kept").unwrap();
        let error = make(dir.path(), STAMP, "create_posts_table", None, None).err().unwrap();
        assert!(error.starts_with("failed to write `database/migrations/M2026_12_09_101500_create_posts_table.roc`"), "{error}");
        assert_eq!(read(&dir, &made.path), "kept");
        assert_eq!(read(&dir, MIGRATIONS).matches("create_posts_table.migration").count(), 1);
    }

    #[test]
    fn with_no_migrations_list_the_file_is_written_and_the_lines_are_returned() {
        let dir = TempDir::new("make-no-list");
        let made = make(dir.path(), STAMP, "create_posts_table", None, None).unwrap();
        assert!(dir.path().join(&made.path).exists());
        assert_eq!(made.by_hand, by_hand());
    }

    #[test]
    fn an_all_list_with_an_inline_migration_is_left_alone() {
        let source = "import pf.Migration
import pf.Schema
import M0001_01_01_000000_create_users_table

Migrations := [].{
\tall : List(Migration)
\tall = [
\t\tM0001_01_01_000000_create_users_table.migration,
\t\tMigration.new(\"drop_old\", [
\t\t\tSchema.drop(\"old\"),
\t\t]),
\t]
}
";
        let dir = app("make-inline", source);
        let made = make(dir.path(), STAMP, "create_posts_table", None, None).unwrap();
        assert_eq!(made.by_hand, by_hand());
        assert_eq!(read(&dir, MIGRATIONS), source);
    }

    #[test]
    fn a_last_entry_with_no_comma_gets_one() {
        let dir = app("make-comma", &TWO_MIGRATIONS.replace("cache_table.migration,", "cache_table.migration  "));
        let made = make(dir.path(), STAMP, "create_posts_table", None, None).unwrap();
        assert_eq!(made.by_hand, None);
        let list = read(&dir, MIGRATIONS);
        assert!(
            list.contains(
                "\t\tM0001_01_01_000001_create_cache_table.migration,\n\t\tM2026_12_09_101500_create_posts_table.migration,\n\t]"
            ),
            "{list}"
        );
    }

    #[test]
    fn the_new_migration_is_imported_and_added_at_the_end_of_all() {
        let dir = app("make-register", TWO_MIGRATIONS);
        let made = make(dir.path(), STAMP, "create_posts_table", None, None).unwrap();
        assert_eq!(made.by_hand, None);
        assert_eq!(
            read(&dir, MIGRATIONS),
            "import pf.Migration
import M0001_01_01_000000_create_users_table
import M0001_01_01_000001_create_cache_table
import M2026_12_09_101500_create_posts_table

Migrations := [].{
\tall : List(Migration)
\tall = [
\t\tM0001_01_01_000000_create_users_table.migration,
\t\tM0001_01_01_000001_create_cache_table.migration,
\t\tM2026_12_09_101500_create_posts_table.migration,
\t]
}
"
        );
    }

    #[test]
    fn create_posts_table_writes_a_migration_that_creates_posts() {
        let dir = TempDir::new("make-create");
        let made = make(dir.path(), STAMP, "create_posts_table", None, None).unwrap();
        assert_eq!(made.path, "database/migrations/M2026_12_09_101500_create_posts_table.roc");
        assert_eq!(
            read(&dir, &made.path),
            "import pf.Migration
import pf.Schema
import pf.Table

M2026_12_09_101500_create_posts_table := [].{
\tmigration : Migration
\tmigration = Migration.new(\"2026_12_09_101500_create_posts_table\", [
\t\tSchema.create(\"posts\", [
\t\t\tTable.id(),
\t\t\tTable.timestamps(),
\t\t]),
\t])
}
"
        );
    }
}
