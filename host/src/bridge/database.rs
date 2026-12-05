use std::mem::ManuallyDrop;

use super::{roc_host, roc_str};
use crate::context;
use crate::database::{self, Cell, Column, Kind, Pair};
use crate::roc_platform_abi::{
    self as abi, BigIntegerOrBooleanOrDoubleOrNullOrTextOrTimestamp as RocCell,
    BigIntegerOrBooleanOrDoubleOrNullOrTextOrTimestampPayload as RocCellPayload,
    BigIntegerOrBooleanOrDoubleOrNullOrTextOrTimestampTag as RocCellTag,
    BigIntegerOrBooleanOrDoubleOrTextOrTimestamp as RocKind, HostDbBeginResult, HostDbBeginResultPayload,
    HostDbBeginResultTag, HostDbCreateResult, HostDbCreateResultPayload, HostDbCreateResultTag, HostDbFirstArg1,
    HostDbFirstArg2, HostDbFirstResult, HostDbFirstResultPayload, HostDbFirstResultTag, RocList, RocStr,
};

fn cell_from_roc(cell: &RocCell) -> Cell {
    unsafe {
        match cell.tag {
            RocCellTag::Null => Cell::Null,
            RocCellTag::BigInteger => Cell::BigInteger(*cell.borrow_payload_big_integer_unchecked()),
            RocCellTag::Text => Cell::Text(cell.borrow_payload_text_unchecked().as_str().to_owned()),
            RocCellTag::Boolean => Cell::Boolean(*cell.borrow_payload_boolean_unchecked()),
            RocCellTag::Double => Cell::Double(*cell.borrow_payload_double_unchecked()),
            RocCellTag::Timestamp => {
                let at = cell.borrow_payload_timestamp_unchecked();
                Cell::Timestamp(i128::from(at.seconds) * 1_000_000_000 + i128::from(at.nanos))
            }
        }
    }
}

fn cell_to_roc(cell: Cell) -> RocCell {
    let (tag, payload) = match cell {
        Cell::Null => (RocCellTag::Null, RocCellPayload { null: [] }),
        Cell::BigInteger(value) => (RocCellTag::BigInteger, RocCellPayload { big_integer: ManuallyDrop::new(value) }),
        Cell::Text(value) => (RocCellTag::Text, RocCellPayload { text: ManuallyDrop::new(roc_str(&value)) }),
        Cell::Boolean(value) => (RocCellTag::Boolean, RocCellPayload { boolean: ManuallyDrop::new(value) }),
        Cell::Double(value) => (RocCellTag::Double, RocCellPayload { double: ManuallyDrop::new(value) }),
        Cell::Timestamp(value) => {
            let at = abi::HostDbFirstOkTimestamp {
                seconds: value.div_euclid(1_000_000_000) as i64,
                nanos: value.rem_euclid(1_000_000_000) as u32,
            };
            (RocCellTag::Timestamp, RocCellPayload { timestamp: ManuallyDrop::new(at) })
        }
    };
    RocCell { payload, tag }
}

// Each cell moves into the list, so the shallow copy of `from_slice` makes no second owner.
fn row_to_roc(cells: Vec<Cell>) -> RocList<RocCell> {
    let cells: Vec<RocCell> = cells.into_iter().map(cell_to_roc).collect();
    unsafe { RocList::from_slice(&cells, roc_host()) }
}

/// Copies the arguments of a query effect into Rust values and releases the Roc values.
fn query_arguments(
    table: RocStr,
    pairs: RocList<HostDbFirstArg1>,
    columns: RocList<HostDbFirstArg2>,
) -> (String, Vec<Pair>, Vec<Column>) {
    let name = table.as_str().to_owned();
    let rust_pairs = pairs.as_slice().iter().map(|pair| (pair.column.as_str().to_owned(), cell_from_roc(&pair.cell))).collect();
    let rust_columns = columns
        .as_slice()
        .iter()
        .map(|column| {
            let kind = match column.kind {
                RocKind::BigInteger => Kind::BigInteger,
                RocKind::Text => Kind::Text,
                RocKind::Boolean => Kind::Boolean,
                RocKind::Double => Kind::Double,
                RocKind::Timestamp => Kind::Timestamp,
            };
            (column.name.as_str().to_owned(), kind)
        })
        .collect();
    unsafe {
        table.decref(roc_host());
        abi::decref_list_of_anon_struct7ab8752fd5873470(pairs, roc_host());
        abi::decref_list_of_anon_struct6ff20c899bbc9eab(columns, roc_host());
    }
    (name, rust_pairs, rust_columns)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_first(
    table: RocStr,
    pairs: RocList<HostDbFirstArg1>,
    columns: RocList<HostDbFirstArg2>,
) -> HostDbFirstResult {
    let (table, pairs, columns) = query_arguments(table, pairs, columns);
    match context::block_on(database::first(table, pairs, columns)) {
        Ok(row) => {
            let rows: Vec<RocList<RocCell>> = row.into_iter().map(row_to_roc).collect();
            let list = unsafe { RocList::from_slice(&rows, roc_host()) };
            HostDbFirstResult { payload: HostDbFirstResultPayload { ok: ManuallyDrop::new(list) }, tag: HostDbFirstResultTag::Ok }
        }
        Err(error) => HostDbFirstResult {
            payload: HostDbFirstResultPayload { err: ManuallyDrop::new(roc_str(&database::message(&error))) },
            tag: HostDbFirstResultTag::Err,
        },
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_create(
    table: RocStr,
    pairs: RocList<HostDbFirstArg1>,
    columns: RocList<HostDbFirstArg2>,
) -> HostDbCreateResult {
    let (table, pairs, columns) = query_arguments(table, pairs, columns);
    match context::block_on(database::create(table, pairs, columns)) {
        Ok(row) => HostDbCreateResult {
            payload: HostDbCreateResultPayload { ok: ManuallyDrop::new(row_to_roc(row)) },
            tag: HostDbCreateResultTag::Ok,
        },
        Err(error) => HostDbCreateResult {
            payload: HostDbCreateResultPayload { err: ManuallyDrop::new(roc_str(&database::message(&error))) },
            tag: HostDbCreateResultTag::Err,
        },
    }
}

fn unit_result(result: Result<(), String>) -> HostDbBeginResult {
    match result {
        Ok(()) => HostDbBeginResult { payload: HostDbBeginResultPayload { ok: [] }, tag: HostDbBeginResultTag::Ok },
        Err(message) => HostDbBeginResult {
            payload: HostDbBeginResultPayload { err: ManuallyDrop::new(roc_str(&message)) },
            tag: HostDbBeginResultTag::Err,
        },
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_begin() -> HostDbBeginResult {
    unit_result(context::begin())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_commit() -> HostDbBeginResult {
    unit_result(context::finish(true))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_rollback() -> HostDbBeginResult {
    unit_result(context::finish(false))
}
