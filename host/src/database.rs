//! The model verbs on the framework's query builder. Plain Rust values only; no Roc type.

use laravel::db::{self, AnyRow, Expr, IntoExpr, Values, col};
use laravel::time::Timestamp;

#[derive(Clone, Copy, Debug)]
pub enum Kind {
    BigInteger,
    Text,
    Boolean,
    Double,
    Timestamp,
}

#[derive(Clone, Debug)]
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

#[derive(Debug)]
pub enum Operator {
    Eq(Cell),
    Ne(Cell),
    Lt(Cell),
    Le(Cell),
    Gt(Cell),
    Ge(Cell),
    In(Vec<Cell>),
    NotIn(Vec<Cell>),
    Between(Cell, Cell),
    Like(String),
    IsNull,
    IsNotNull,
}

/// A model query chain. `limit` is `None` for no limit; an offset of 0 skips no row.
#[derive(Debug)]
pub struct Chain {
    pub table: String,
    pub conditions: Vec<(String, Operator)>,
    /// The column and true for a descending order.
    pub orders: Vec<(String, bool)>,
    pub limit: Option<u64>,
    pub offset: u64,
}

#[derive(Clone, Copy, Debug)]
pub enum Verb {
    Get,
    First,
    Count,
    Exists,
}

/// `Get` and `First` fill `rows`. `Count` and `Exists` fill `count`; for `Exists` it is 1 or 0.
#[derive(Debug, Default)]
pub struct Found {
    pub rows: Vec<Vec<Cell>>,
    pub count: u64,
}

pub fn read(row: &AnyRow, columns: &[Column]) -> laravel::Result<Vec<Cell>> {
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

/// A NULL cell is a NULL expression, so `eq` compares with `is null`.
fn expr(cell: Cell) -> laravel::Result<Expr> {
    Ok(match cell {
        Cell::Null => None::<Expr>.into_expr(),
        Cell::BigInteger(value) => value.into_expr(),
        Cell::Text(value) => value.into_expr(),
        Cell::Boolean(value) => value.into_expr(),
        Cell::Double(value) => value.into_expr(),
        Cell::Timestamp(nanos) => {
            Timestamp::from_nanosecond(nanos).map_err(|error| laravel::abort_with(500, error.to_string()))?.into_expr()
        }
    })
}

fn exprs(cells: Vec<Cell>) -> laravel::Result<Vec<Expr>> {
    cells.into_iter().map(expr).collect()
}

fn condition(column: &str, operator: Operator) -> laravel::Result<db::Condition> {
    let column = col(column);
    Ok(match operator {
        Operator::Eq(cell) => column.eq(expr(cell)?),
        Operator::Ne(cell) => column.ne(expr(cell)?),
        Operator::Lt(cell) => column.lt(expr(cell)?),
        Operator::Le(cell) => column.le(expr(cell)?),
        Operator::Gt(cell) => column.gt(expr(cell)?),
        Operator::Ge(cell) => column.ge(expr(cell)?),
        Operator::In(cells) => column.is_in(exprs(cells)?),
        Operator::NotIn(cells) => column.is_not_in(exprs(cells)?),
        Operator::Between(low, high) => column.between(expr(low)?, expr(high)?),
        Operator::Like(pattern) => column.like(pattern),
        Operator::IsNull => column.is_null(),
        Operator::IsNotNull => column.is_not_null(),
    })
}

pub async fn first(table: String, filter: Vec<Pair>, columns: Vec<Column>) -> laravel::Result<Option<Vec<Cell>>> {
    let conditions = filter.into_iter().map(|(column, cell)| (column, Operator::Eq(cell))).collect();
    let chain = Chain { table, conditions, orders: Vec::new(), limit: None, offset: 0 };
    Ok(query(chain, columns, Verb::First).await?.rows.into_iter().next())
}

pub async fn query(chain: Chain, columns: Vec<Column>, verb: Verb) -> laravel::Result<Found> {
    let names: Vec<String> = columns.iter().map(|(name, _)| name.clone()).collect();
    let mut query = db::table(chain.table).select(names);
    for (column, operator) in chain.conditions {
        query = query.filter(condition(&column, operator)?);
    }
    for (column, descending) in chain.orders {
        query = query.order_by(if descending { col(&column).desc() } else { col(&column).asc() });
    }
    if let Some(limit) = chain.limit {
        query = query.limit(limit);
    }
    if chain.offset > 0 {
        query = query.offset(chain.offset);
    }
    Ok(match verb {
        Verb::Get => {
            let rows = query.into_query().select().await?;
            Found { rows: rows.iter().map(|row| read(row, &columns)).collect::<laravel::Result<_>>()?, count: 0 }
        }
        Verb::First => match query.limit(1).into_query().select_one().await? {
            Some(row) => Found { rows: vec![read(&row, &columns)?], count: 0 },
            None => Found::default(),
        },
        Verb::Count => Found { rows: Vec::new(), count: query.count().await? },
        Verb::Exists => Found { rows: Vec::new(), count: u64::from(query.exists().await?) },
    })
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

#[cfg(test)]
mod tests {
    use super::*;

    /// Runs `body` in an application on a new sqlite file with four notes:
    /// a (1 vote), b (2 votes, no body), c (3 votes), d (4 votes, no body).
    fn with_notes(name: &str, body: impl AsyncFnOnce() -> laravel::Result<()>) {
        let dir = std::env::temp_dir().join(format!("roc-host-query-{}-{name}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        let url = format!("sqlite://{}?mode=rwc", dir.join("database.sqlite").display());
        let application = laravel::Application::configure()
            .for_testing(&dir)
            .with_envs([("DB_CONNECTION", "sqlite"), ("DATABASE_URL", url.as_str())])
            .create();
        let runtime = tokio::runtime::Builder::new_multi_thread().enable_all().build().unwrap();
        runtime
            .block_on(application.scope(async || {
                db::query!("CREATE TABLE notes (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, votes INTEGER NOT NULL, body TEXT)")
                    .statement()
                    .await?;
                for (title, votes, body) in [("a", 1, Some("x")), ("b", 2, None), ("c", 3, Some("y")), ("d", 4, None)] {
                    let values = Values::new().set("title", title).set("votes", votes as i64).set("body", body);
                    db::table("notes").insert_get_id(values, "id").await?;
                }
                body().await
            }))
            .unwrap();
        let _ = std::fs::remove_dir_all(&dir);
    }

    fn chain(conditions: Vec<(&str, Operator)>, orders: Vec<(&str, bool)>, limit: Option<u64>, offset: u64) -> Chain {
        Chain {
            table: "notes".into(),
            conditions: conditions.into_iter().map(|(column, operator)| (column.to_owned(), operator)).collect(),
            orders: orders.into_iter().map(|(column, descending)| (column.to_owned(), descending)).collect(),
            limit,
            offset,
        }
    }

    async fn titles(chain: Chain) -> laravel::Result<Vec<String>> {
        let found = query(chain, vec![("title".into(), Kind::Text)], Verb::Get).await?;
        Ok(found
            .rows
            .into_iter()
            .map(|row| match row.as_slice() {
                [Cell::Text(title)] => title.clone(),
                other => panic!("a row of cells {other:?}"),
            })
            .collect())
    }

    async fn filtered(column: &str, operator: Operator) -> laravel::Result<Vec<String>> {
        titles(chain(vec![(column, operator)], vec![("id", false)], None, 0)).await
    }

    fn texts(values: &[&str]) -> Vec<Cell> {
        values.iter().map(|value| Cell::Text((*value).to_owned())).collect()
    }

    #[test]
    fn each_operator_filters_the_rows() {
        with_notes("operators", async || {
            assert_eq!(filtered("votes", Operator::Eq(Cell::BigInteger(2))).await?, ["b"]);
            assert_eq!(filtered("votes", Operator::Ne(Cell::BigInteger(2))).await?, ["a", "c", "d"]);
            assert_eq!(filtered("votes", Operator::Lt(Cell::BigInteger(2))).await?, ["a"]);
            assert_eq!(filtered("votes", Operator::Le(Cell::BigInteger(2))).await?, ["a", "b"]);
            assert_eq!(filtered("votes", Operator::Gt(Cell::BigInteger(3))).await?, ["d"]);
            assert_eq!(filtered("votes", Operator::Ge(Cell::BigInteger(3))).await?, ["c", "d"]);
            assert_eq!(filtered("title", Operator::In(texts(&["a", "c"]))).await?, ["a", "c"]);
            assert_eq!(filtered("title", Operator::NotIn(texts(&["a", "c"]))).await?, ["b", "d"]);
            let (low, high) = (Cell::BigInteger(2), Cell::BigInteger(3));
            assert_eq!(filtered("votes", Operator::Between(low, high)).await?, ["b", "c"]);
            assert_eq!(filtered("body", Operator::Like("%y%".into())).await?, ["c"]);
            assert_eq!(filtered("body", Operator::IsNull).await?, ["b", "d"]);
            assert_eq!(filtered("body", Operator::IsNotNull).await?, ["a", "c"]);
            assert_eq!(filtered("body", Operator::Eq(Cell::Null)).await?, ["b", "d"]);
            Ok(())
        });
    }

    #[test]
    fn conditions_join_with_and() {
        with_notes("and", async || {
            let conditions = vec![("votes", Operator::Gt(Cell::BigInteger(1))), ("body", Operator::IsNull)];
            assert_eq!(titles(chain(conditions, vec![("id", false)], None, 0)).await?, ["b", "d"]);
            Ok(())
        });
    }

    #[test]
    fn orders_limit_and_offset_shape_the_rows() {
        with_notes("orders", async || {
            assert_eq!(titles(chain(vec![], vec![("votes", false)], None, 0)).await?, ["a", "b", "c", "d"]);
            assert_eq!(titles(chain(vec![], vec![("votes", true)], None, 0)).await?, ["d", "c", "b", "a"]);
            let body_then_title = vec![("body", true), ("title", false)];
            assert_eq!(titles(chain(vec![], body_then_title, None, 0)).await?, ["c", "a", "b", "d"]);
            assert_eq!(titles(chain(vec![], vec![("votes", true)], Some(2), 1)).await?, ["c", "b"]);
            assert_eq!(titles(chain(vec![], vec![("votes", false)], None, 3)).await?, ["d"]);
            Ok(())
        });
    }

    #[test]
    fn first_count_and_exists() {
        with_notes("verbs", async || {
            let columns = || vec![("title".to_owned(), Kind::Text)];
            let first = query(chain(vec![], vec![("votes", true)], None, 0), columns(), Verb::First).await?;
            assert!(matches!(first.rows.as_slice(), [row] if matches!(row.as_slice(), [Cell::Text(title)] if title == "d")));
            let none = || vec![("votes", Operator::Gt(Cell::BigInteger(9)))];
            assert!(query(chain(none(), vec![], None, 0), columns(), Verb::First).await?.rows.is_empty());

            let at_least_two = || vec![("votes", Operator::Ge(Cell::BigInteger(2)))];
            assert_eq!(query(chain(at_least_two(), vec![], None, 0), vec![], Verb::Count).await?.count, 3);
            assert_eq!(query(chain(at_least_two(), vec![], Some(2), 0), vec![], Verb::Count).await?.count, 2);
            assert_eq!(query(chain(at_least_two(), vec![], None, 0), vec![], Verb::Exists).await?.count, 1);
            assert_eq!(query(chain(none(), vec![], None, 0), vec![], Verb::Exists).await?.count, 0);
            Ok(())
        });
    }

    #[test]
    fn a_missing_column_is_an_error() {
        with_notes("missing", async || {
            let missing = vec![("user_id", Operator::Eq(Cell::BigInteger(1)))];
            assert!(query(chain(missing, vec![], None, 0), vec![], Verb::Count).await.is_err());
            Ok(())
        });
    }
}
