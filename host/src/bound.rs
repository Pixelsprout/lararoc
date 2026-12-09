//! Route model binding for `Request.model!`. Each Laravel context keeps the rows that its
//! bindings found, so a request finds each bound model once, as `laravel-rust` does.

use std::collections::HashMap;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};

use crate::database::{self, Cell, Column};

/// The parameter name, the table, and the columns. Two model types for one parameter differ in
/// the table or the columns, so they never share a row.
type Key = (String, String, Vec<Column>);

#[derive(Default)]
struct Found(Mutex<HashMap<Key, Option<Vec<Cell>>>>);

impl Found {
    fn lock(&self) -> MutexGuard<'_, HashMap<Key, Option<Vec<Cell>>>> {
        self.0.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

/// `once` gives each Laravel context its own store, so no row crosses from one request to the next.
async fn found() -> Arc<Found> {
    laravel::once(|| async { Arc::new(Found::default()) }).await
}

/// The row with the id, as the route parameter `parameter` names it, for a model of this table and columns.
pub async fn find(parameter: String, table: String, id: i64, columns: Vec<Column>) -> laravel::Result<Option<Vec<Cell>>> {
    let found = found().await;
    let key = (parameter, table, columns);
    if let Some(row) = found.lock().get(&key) {
        return Ok(row.clone());
    }
    let row = database::first(key.1.clone(), vec![("id".into(), Cell::BigInteger(id))], key.2.clone()).await?;
    found.lock().insert(key, row.clone());
    Ok(row)
}

/// A rollback calls this, because a binding in the transaction may have found a row that it wrote.
pub async fn forget_all() {
    found().await.lock().clear();
}

/// Every write to a table calls this, so a later binding reads the row as the write left it.
pub async fn forget(table: &str) {
    found().await.lock().retain(|(_, found_in, _), _| found_in != table);
}

#[cfg(test)]
mod tests {
    use std::sync::Arc;
    use std::sync::atomic::{AtomicUsize, Ordering::Relaxed};

    use super::*;
    use crate::database::Kind;
    use crate::test_support::with_notes;

    /// Counts each query that runs after the call.
    fn queries() -> Arc<AtomicUsize> {
        let count = Arc::new(AtomicUsize::new(0));
        let counted = Arc::clone(&count);
        laravel::db::manager().listen(move |_| {
            counted.fetch_add(1, Relaxed);
        });
        count
    }

    fn title_columns() -> Vec<Column> {
        vec![("id".into(), Kind::BigInteger), ("title".into(), Kind::Text)]
    }

    fn title(row: Option<Vec<Cell>>) -> String {
        match row.as_deref() {
            Some([Cell::BigInteger(_), Cell::Text(title)]) => title.clone(),
            other => panic!("a row of cells {other:?}"),
        }
    }

    #[test]
    fn the_second_find_of_a_parameter_runs_no_query() {
        with_notes("bound-once", async || {
            let count = queries();
            assert_eq!(title(find("note".into(), "notes".into(), 2, title_columns()).await?), "b");
            assert_eq!(title(find("note".into(), "notes".into(), 2, title_columns()).await?), "b");
            assert_eq!(count.load(Relaxed), 1);
            Ok(())
        });
    }

    #[test]
    fn two_column_sets_for_one_parameter_do_not_share_a_row() {
        with_notes("bound-columns", async || {
            assert_eq!(title(find("note".into(), "notes".into(), 2, title_columns()).await?), "b");
            let votes = vec![("id".into(), Kind::BigInteger), ("votes".into(), Kind::BigInteger)];
            let row = find("note".into(), "notes".into(), 2, votes).await?;
            assert!(matches!(row.as_deref(), Some([Cell::BigInteger(2), Cell::BigInteger(2)])), "the row {row:?}");
            Ok(())
        });
    }

    #[test]
    fn a_write_to_the_table_forgets_its_rows() {
        with_notes("bound-write", async || {
            assert_eq!(title(find("note".into(), "notes".into(), 2, title_columns()).await?), "b");
            database::update_row("notes".into(), 2, vec![("title".into(), Cell::Text("bb".into()))], title_columns()).await?;
            assert_eq!(title(find("note".into(), "notes".into(), 2, title_columns()).await?), "bb");
            Ok(())
        });
    }
}
