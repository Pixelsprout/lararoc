//! Route model binding for `Request.model!`. Each Laravel context keeps the rows that its
//! bindings found, so a request finds each bound model once, as `laravel-rust` does.

use std::collections::HashMap;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};

use crate::database::{self, Cell, Column};

/// Two model types for one parameter differ in the table or the columns, so they never share a row.
#[derive(PartialEq, Eq, Hash)]
struct Key {
    parameter: String,
    table: String,
    columns: Vec<Column>,
}

#[derive(Default)]
struct Store(Mutex<HashMap<Key, Option<Vec<Cell>>>>);

impl Store {
    fn lock(&self) -> MutexGuard<'_, HashMap<Key, Option<Vec<Cell>>>> {
        self.0.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

/// `once` gives each Laravel context its own store, so no row crosses from one request to the next.
async fn store() -> Arc<Store> {
    laravel::once(|| async { Arc::new(Store::default()) }).await
}

/// The row with the id, as the route parameter `parameter` names it, for a model of this table and columns.
pub async fn find(parameter: String, table: String, id: i64, columns: Vec<Column>) -> laravel::Result<Option<Vec<Cell>>> {
    let store = store().await;
    let key = Key { parameter, table, columns };
    if let Some(row) = store.lock().get(&key) {
        return Ok(row.clone());
    }
    let row = database::first(key.table.clone(), vec![("id".into(), Cell::BigInteger(id))], key.columns.clone()).await?;
    store.lock().insert(key, row.clone());
    Ok(row)
}

/// Runs a write to the table, then forgets the rows of that table, also when the write fails.
/// Every write of the host goes through here, so a later binding reads the row as the write left it.
pub async fn write<T>(table: &str, write: impl Future<Output = laravel::Result<T>>) -> laravel::Result<T> {
    let written = write.await;
    store().await.lock().retain(|key, _| key.table != table);
    written
}

/// A binding in a transaction may have found a row that the transaction wrote, so a rollback or a
/// failed commit forgets every row.
pub async fn forget_all() {
    store().await.lock().clear();
}

#[cfg(test)]
mod tests {
    use std::sync::atomic::Ordering::Relaxed;

    use super::*;
    use crate::database::Kind;
    use crate::test_support::with_notes;

    fn title_columns() -> Vec<Column> {
        vec![("id".into(), Kind::BigInteger), ("title".into(), Kind::Text)]
    }

    /// The title of note 2, bound as the parameter `note`.
    async fn bound_title() -> laravel::Result<String> {
        match find("note".into(), "notes".into(), 2, title_columns()).await?.as_deref() {
            Some([Cell::BigInteger(_), Cell::Text(title)]) => Ok(title.clone()),
            other => panic!("a row of cells {other:?}"),
        }
    }

    #[test]
    fn the_second_find_of_a_parameter_runs_no_query() {
        with_notes("bound-once", async || {
            let count = crate::testing::count_queries();
            assert_eq!(bound_title().await?, "b");
            assert_eq!(bound_title().await?, "b");
            assert_eq!(count.load(Relaxed), 1);
            Ok(())
        });
    }

    #[test]
    fn two_column_sets_for_one_parameter_do_not_share_a_row() {
        with_notes("bound-columns", async || {
            assert_eq!(bound_title().await?, "b");
            let votes = vec![("id".into(), Kind::BigInteger), ("votes".into(), Kind::BigInteger)];
            let row = find("note".into(), "notes".into(), 2, votes).await?;
            assert!(matches!(row.as_deref(), Some([Cell::BigInteger(2), Cell::BigInteger(2)])), "the row {row:?}");
            Ok(())
        });
    }

    #[test]
    fn a_write_to_the_table_forgets_its_rows() {
        with_notes("bound-write", async || {
            assert_eq!(bound_title().await?, "b");
            database::update_row("notes".into(), 2, vec![("title".into(), Cell::Text("bb".into()))], title_columns()).await?;
            assert_eq!(bound_title().await?, "bb");
            Ok(())
        });
    }
}
