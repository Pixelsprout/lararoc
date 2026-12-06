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

fn builder(chain: Chain) -> laravel::Result<db::Builder> {
    let mut query = db::table(chain.table);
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
    Ok(query)
}

pub async fn query(chain: Chain, columns: Vec<Column>, verb: Verb) -> laravel::Result<Found> {
    let names: Vec<String> = columns.iter().map(|(name, _)| name.clone()).collect();
    let query = builder(chain)?.select(names);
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

/// The pairs as values, with each stamp that the model has and the pairs do not set at `laravel::now()`.
/// `db::table` fills no timestamps, so the model states them by field name.
fn stamped(pairs: Vec<Pair>, columns: &[Column], stamps: &[&str]) -> laravel::Result<Values> {
    let mut values = Values::new();
    let mut written = Vec::new();
    for (column, cell) in pairs {
        values = set(values, &column, cell)?;
        written.push(column);
    }
    let now = laravel::now();
    for stamp in stamps {
        let in_model = columns.iter().any(|(name, _)| name == stamp);
        if in_model && !written.iter().any(|name| name == stamp) {
            values = values.set(*stamp, &now);
        }
    }
    Ok(values)
}

/// Updates the rows of the chain and returns their count. The builder refuses a chain with an
/// order, a limit, or an offset.
pub async fn update(chain: Chain, pairs: Vec<Pair>, columns: Vec<Column>) -> laravel::Result<u64> {
    let values = stamped(pairs, &columns, &["updated_at"])?;
    builder(chain)?.update(values).await
}

pub async fn delete(chain: Chain) -> laravel::Result<u64> {
    builder(chain)?.delete().await
}

/// Updates the row with the id and reads it back. A row that is gone is an error.
pub async fn update_row(table: String, id: i64, pairs: Vec<Pair>, columns: Vec<Column>) -> laravel::Result<Vec<Cell>> {
    let by_id = |table: String| Chain {
        table,
        conditions: vec![("id".into(), Operator::Eq(Cell::BigInteger(id)))],
        orders: Vec::new(),
        limit: None,
        offset: 0,
    };
    if update(by_id(table.clone()), pairs, columns.clone()).await? == 0 {
        return Err(laravel::abort_with(500, format!("the row {id} of the table {table} is gone")));
    }
    query(by_id(table.clone()), columns, Verb::First)
        .await?
        .rows
        .into_iter()
        .next()
        .ok_or_else(|| laravel::abort_with(500, format!("the row {id} of the table {table} is gone")))
}

pub async fn create(table: String, pairs: Vec<Pair>, columns: Vec<Column>) -> laravel::Result<Vec<Cell>> {
    let values = stamped(pairs, &columns, &["created_at", "updated_at"])?;
    let id = db::table(table.clone()).insert_get_id(values, "id").await?;
    first(table, vec![("id".into(), Cell::BigInteger(id))], columns)
        .await?
        .ok_or_else(|| laravel::abort_with(500, "the new row is absent"))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The time of the application clock in `with_notes`.
    const NOW_SECONDS: i64 = 1_900_000_000;

    /// Runs `body` in an application on a new sqlite file with four notes:
    /// a (1 vote), b (2 votes, no body), c (3 votes), d (4 votes, no body). No note has an `updated_at`.
    fn with_notes(name: &str, body: impl AsyncFnOnce() -> laravel::Result<()>) {
        let dir = std::env::temp_dir().join(format!("roc-host-query-{}-{name}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        let url = format!("sqlite://{}?mode=rwc", dir.join("database.sqlite").display());
        let application = laravel::Application::configure()
            .for_testing(&dir)
            .with_envs([("DB_CONNECTION", "sqlite"), ("DATABASE_URL", url.as_str())])
            .create();
        application.travel_to(Timestamp::from_second(NOW_SECONDS).unwrap());
        let runtime = tokio::runtime::Builder::new_multi_thread().enable_all().build().unwrap();
        runtime
            .block_on(application.scope(async || {
                db::query!("CREATE TABLE notes (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, votes INTEGER NOT NULL, body TEXT, updated_at DATETIME)")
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

    fn note_columns() -> Vec<Column> {
        ["id", "title", "votes", "updated_at"].map(|name| (name.to_owned(), if name == "title" { Kind::Text } else if name == "updated_at" { Kind::Timestamp } else { Kind::BigInteger })).into()
    }

    fn by_id(id: i64) -> Chain {
        chain(vec![("id", Operator::Eq(Cell::BigInteger(id)))], vec![], None, 0)
    }

    /// The title, votes, and `updated_at` seconds of every note, in id order.
    async fn notes() -> laravel::Result<Vec<(String, i64, Option<i64>)>> {
        let found = query(chain(vec![], vec![("id", false)], None, 0), note_columns(), Verb::Get).await?;
        Ok(found.rows.into_iter().map(|row| match row.as_slice() {
            [_, Cell::Text(title), Cell::BigInteger(votes), Cell::Null] => (title.clone(), *votes, None),
            [_, Cell::Text(title), Cell::BigInteger(votes), Cell::Timestamp(at)] => (title.clone(), *votes, Some((at / 1_000_000_000) as i64)),
            other => panic!("a row of cells {other:?}"),
        }).collect())
    }

    fn text(value: &str) -> Cell {
        Cell::Text(value.to_owned())
    }

    #[test]
    fn a_row_update_changes_only_that_row_and_returns_it() {
        with_notes("update-row", async || {
            let pairs = vec![("title".to_owned(), text("bb")), ("votes".to_owned(), Cell::BigInteger(20))];
            let row = update_row("notes".into(), 2, pairs, note_columns()).await?;
            assert!(matches!(row.as_slice(),
                [Cell::BigInteger(2), Cell::Text(title), Cell::BigInteger(20), Cell::Timestamp(at)]
                    if title == "bb" && *at == i128::from(NOW_SECONDS) * 1_000_000_000), "the row {row:?}");
            assert_eq!(notes().await?, [
                ("a".to_owned(), 1, None),
                ("bb".to_owned(), 20, Some(NOW_SECONDS)),
                ("c".to_owned(), 3, None),
                ("d".to_owned(), 4, None),
            ]);
            Ok(())
        });
    }

    #[test]
    fn a_row_update_keeps_an_updated_at_that_the_fields_set() {
        with_notes("update-row-stamp", async || {
            let pairs = vec![("updated_at".to_owned(), Cell::Timestamp(5_000_000_000))];
            update_row("notes".into(), 1, pairs, note_columns()).await?;
            assert_eq!(notes().await?[0], ("a".to_owned(), 1, Some(5)));
            Ok(())
        });
    }

    #[test]
    fn a_row_that_is_gone_fails_the_update_and_not_the_delete() {
        with_notes("gone", async || {
            assert_eq!(delete(by_id(3)).await?, 1);
            assert_eq!(delete(by_id(3)).await?, 0);
            let pairs = vec![("title".to_owned(), text("cc"))];
            assert!(update_row("notes".into(), 3, pairs, note_columns()).await.is_err());
            assert_eq!(notes().await?.len(), 3);
            Ok(())
        });
    }

    #[test]
    fn a_chain_update_and_delete_return_the_row_counts() {
        with_notes("chain-writes", async || {
            let at_least_two = || vec![("votes", Operator::Ge(Cell::BigInteger(2)))];
            let pairs = vec![("title".to_owned(), text("many"))];
            assert_eq!(update(chain(at_least_two(), vec![], None, 0), pairs, note_columns()).await?, 3);
            assert_eq!(notes().await?, [
                ("a".to_owned(), 1, None),
                ("many".to_owned(), 2, Some(NOW_SECONDS)),
                ("many".to_owned(), 3, Some(NOW_SECONDS)),
                ("many".to_owned(), 4, Some(NOW_SECONDS)),
            ]);
            assert_eq!(delete(chain(vec![("body", Operator::IsNull)], vec![], None, 0)).await?, 2);
            assert_eq!(titles(chain(vec![], vec![("id", false)], None, 0)).await?, ["a", "many"]);
            Ok(())
        });
    }

    #[test]
    fn a_chain_update_without_updated_at_in_the_model_sets_only_the_fields() {
        with_notes("chain-no-stamp", async || {
            let columns = vec![("title".to_owned(), Kind::Text)];
            let pairs = vec![("votes".to_owned(), Cell::BigInteger(0))];
            assert_eq!(update(by_id(1), pairs, columns).await?, 1);
            assert_eq!(notes().await?[0], ("a".to_owned(), 0, None));
            Ok(())
        });
    }
}
