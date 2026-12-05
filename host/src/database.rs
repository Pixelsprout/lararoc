//! The model verbs on the framework's query builder. Plain Rust values only; no Roc type.

use laravel::db::{self, AnyRow, Values, col};
use laravel::time::Timestamp;

#[derive(Clone, Copy, Debug)]
pub enum Kind {
    BigInteger,
    Text,
    Boolean,
    Double,
    Timestamp,
}

#[derive(Debug)]
pub enum Cell {
    Null,
    BigInteger(i64),
    Text(String),
    Boolean(bool),
    Double(f64),
    /// Nanoseconds since the Unix epoch.
    Timestamp(i128),
}

pub type Column = (String, Kind);
pub type Pair = (String, Cell);

/// A unique violation gets a marker, so the test can see that the host knows the cause.
pub fn message(error: &laravel::Error) -> String {
    if db::is_unique_violation(error) { format!("unique violation: {error}") } else { error.to_string() }
}

fn read(row: &AnyRow, columns: &[Column]) -> laravel::Result<Vec<Cell>> {
    columns
        .iter()
        .map(|(name, kind)| {
            let name = name.as_str();
            Ok(match kind {
                Kind::BigInteger => row.try_get::<Option<i64>>(name)?.map(Cell::BigInteger),
                Kind::Text => row.try_get::<Option<String>>(name)?.map(Cell::Text),
                Kind::Boolean => row.try_get::<Option<bool>>(name)?.map(Cell::Boolean),
                Kind::Double => row.try_get::<Option<f64>>(name)?.map(Cell::Double),
                Kind::Timestamp => {
                    row.try_get::<Option<Timestamp>>(name)?.map(|at| Cell::Timestamp(at.as_nanosecond()))
                }
            }
            .unwrap_or(Cell::Null))
        })
        .collect()
}

fn set(values: Values, column: &str, cell: Cell) -> laravel::Result<Values> {
    Ok(match cell {
        Cell::Null => values.set(column, None::<db::Expr>),
        Cell::BigInteger(value) => values.set(column, value),
        Cell::Text(value) => values.set(column, value),
        Cell::Boolean(value) => values.set(column, value),
        Cell::Double(value) => values.set(column, value),
        Cell::Timestamp(nanos) => values.set(
            column,
            Timestamp::from_nanosecond(nanos).map_err(|error| laravel::abort_with(500, error.to_string()))?,
        ),
    })
}

pub async fn first(table: String, filter: Vec<Pair>, columns: Vec<Column>) -> laravel::Result<Option<Vec<Cell>>> {
    let names: Vec<String> = columns.iter().map(|(name, _)| name.clone()).collect();
    let mut query = db::table(table).select(names);
    for (column, cell) in filter {
        query = match cell {
            Cell::Null => query.filter(col(&column).is_null()),
            Cell::BigInteger(value) => query.filter(col(&column).eq(value)),
            Cell::Text(value) => query.filter(col(&column).eq(value)),
            Cell::Boolean(value) => query.filter(col(&column).eq(value)),
            Cell::Double(value) => query.filter(col(&column).eq(value)),
            Cell::Timestamp(nanos) => query.filter(col(&column).eq(
                Timestamp::from_nanosecond(nanos).map_err(|error| laravel::abort_with(500, error.to_string()))?,
            )),
        };
    }
    match query.into_query().select_one().await? {
        Some(row) => Ok(Some(read(&row, &columns)?)),
        None => Ok(None),
    }
}

pub async fn create(table: String, pairs: Vec<Pair>, columns: Vec<Column>) -> laravel::Result<Vec<Cell>> {
    let mut values = Values::new();
    let mut written = Vec::new();
    for (column, cell) in pairs {
        values = set(values, &column, cell)?;
        written.push(column);
    }
    // `db::table` fills no timestamps. The model states them by field name.
    let now = laravel::now();
    for stamp in ["created_at", "updated_at"] {
        let in_model = columns.iter().any(|(name, _)| name == stamp);
        if in_model && !written.iter().any(|name| name == stamp) {
            values = values.set(stamp, &now);
        }
    }
    let id = db::table(table.clone()).insert_get_id(values, "id").await?;
    first(table, vec![("id".into(), Cell::BigInteger(id))], columns)
        .await?
        .ok_or_else(|| laravel::abort_with(500, "the new row is absent"))
}
