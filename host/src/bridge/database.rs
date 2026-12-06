use std::mem::ManuallyDrop;

use super::{roc_host, roc_str};
use crate::{context, failure};
use crate::database::{self, Cell, Chain, Column, Kind, Operator, Pair, Verb};
use crate::roc_platform_abi::{
    self as abi, BigIntegerOrBooleanOrDoubleOrNullOrTextOrTimestamp as RocCell,
    BigIntegerOrBooleanOrDoubleOrNullOrTextOrTimestampPayload as RocCellPayload,
    BigIntegerOrBooleanOrDoubleOrNullOrTextOrTimestampTag as RocCellTag,
    BigIntegerOrBooleanOrDoubleOrTextOrTimestamp as RocKind, HostDbBeginResult, HostDbBeginResultPayload,
    HostDbBeginResultTag, HostDbCreateResult, HostDbCreateResultPayload, HostDbCreateResultTag, HostDbFirstArg1,
    HostDbFirstArg2, HostDbFirstResult, HostDbFirstResultPayload, HostDbFirstResultTag, RocList, RocStr,
    AllOrLimitTag, AscOrDesc, BetweenOrEqOrGeOrGtOrInListOrIsNotNullOrIsNullOrLeOrLikeOrLtOrNeOrNotInList as RocOperator,
    BetweenOrEqOrGeOrGtOrInListOrIsNotNullOrIsNullOrLeOrLikeOrLtOrNeOrNotInListTag as RocOperatorTag,
    CountOrExistsOrFirstOrGet as RocVerb, HostDbDeleteArgs, HostDbDeleteResult, HostDbDeleteResultPayload,
    HostDbDeleteResultTag, HostDbQueryArg0, HostDbQueryOk, HostDbQueryResult, HostDbQueryResultPayload, HostDbQueryResultTag,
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

pub(super) fn cell_to_roc(cell: Cell) -> RocCell {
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
pub(super) fn row_to_roc(cells: Vec<Cell>) -> RocList<RocCell> {
    let cells: Vec<RocCell> = cells.into_iter().map(cell_to_roc).collect();
    unsafe { RocList::from_slice(&cells, roc_host()) }
}

fn cells_from_roc(cells: &RocList<RocCell>) -> Vec<Cell> {
    cells.as_slice().iter().map(cell_from_roc).collect()
}

fn operator_from_roc(operator: &RocOperator) -> Operator {
    unsafe {
        match operator.tag {
            RocOperatorTag::Eq => Operator::Eq(cell_from_roc(operator.borrow_payload_eq_unchecked())),
            RocOperatorTag::Ne => Operator::Ne(cell_from_roc(operator.borrow_payload_ne_unchecked())),
            RocOperatorTag::Lt => Operator::Lt(cell_from_roc(operator.borrow_payload_lt_unchecked())),
            RocOperatorTag::Le => Operator::Le(cell_from_roc(operator.borrow_payload_le_unchecked())),
            RocOperatorTag::Gt => Operator::Gt(cell_from_roc(operator.borrow_payload_gt_unchecked())),
            RocOperatorTag::Ge => Operator::Ge(cell_from_roc(operator.borrow_payload_ge_unchecked())),
            RocOperatorTag::InList => Operator::In(cells_from_roc(operator.borrow_payload_in_list_unchecked())),
            RocOperatorTag::NotInList => Operator::NotIn(cells_from_roc(operator.borrow_payload_not_in_list_unchecked())),
            RocOperatorTag::Between => {
                let bounds = operator.borrow_payload_between_unchecked();
                Operator::Between(cell_from_roc(&bounds._0), cell_from_roc(&bounds._1))
            }
            RocOperatorTag::Like => Operator::Like(operator.borrow_payload_like_unchecked().as_str().to_owned()),
            RocOperatorTag::IsNull => Operator::IsNull,
            RocOperatorTag::IsNotNull => Operator::IsNotNull,
        }
    }
}

/// Copies the chain into Rust values and releases the Roc value.
fn chain_from_roc(chain: HostDbQueryArg0) -> Chain {
    let copied = Chain {
        table: chain.table.as_str().to_owned(),
        conditions: chain
            .conditions
            .as_slice()
            .iter()
            .map(|condition| (condition.column.as_str().to_owned(), operator_from_roc(&condition.operator)))
            .collect(),
        orders: chain
            .orders
            .as_slice()
            .iter()
            .map(|order| (order.column.as_str().to_owned(), matches!(order.direction, AscOrDesc::Desc)))
            .collect(),
        limit: match chain.limit.tag {
            AllOrLimitTag::All => None,
            AllOrLimitTag::Limit => Some(unsafe { *chain.limit.borrow_payload_limit_unchecked() }),
        },
        offset: chain.offset,
    };
    unsafe { chain.decref(roc_host()) };
    copied
}

pub(super) fn columns_from_roc(columns: &RocList<HostDbFirstArg2>) -> Vec<Column> {
    columns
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
        .collect()
}

/// Copies the arguments of a query effect into Rust values and releases the Roc values.
fn query_arguments(
    table: RocStr,
    pairs: RocList<HostDbFirstArg1>,
    columns: RocList<HostDbFirstArg2>,
) -> (String, Vec<Pair>, Vec<Column>) {
    let name = table.as_str().to_owned();
    let rust_columns = columns_from_roc(&columns);
    unsafe {
        table.decref(roc_host());
        abi::decref_list_of_anon_struct6ff20c899bbc9eab(columns, roc_host());
    }
    (name, pairs_from_roc(pairs), rust_columns)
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
            payload: HostDbFirstResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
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
            payload: HostDbCreateResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostDbCreateResultTag::Err,
        },
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_query(chain: HostDbQueryArg0, columns: RocList<HostDbFirstArg2>, verb: RocVerb) -> HostDbQueryResult {
    let chain = chain_from_roc(chain);
    let rust_columns = columns_from_roc(&columns);
    unsafe { abi::decref_list_of_anon_struct6ff20c899bbc9eab(columns, roc_host()) };
    let verb = match verb {
        RocVerb::Get => Verb::Get,
        RocVerb::First => Verb::First,
        RocVerb::Count => Verb::Count,
        RocVerb::Exists => Verb::Exists,
    };
    match context::block_on(database::query(chain, rust_columns, verb)) {
        Ok(found) => {
            let rows: Vec<RocList<RocCell>> = found.rows.into_iter().map(row_to_roc).collect();
            let ok = HostDbQueryOk { count: found.count, rows: unsafe { RocList::from_slice(&rows, roc_host()) } };
            HostDbQueryResult { payload: HostDbQueryResultPayload { ok: ManuallyDrop::new(ok) }, tag: HostDbQueryResultTag::Ok }
        }
        Err(error) => HostDbQueryResult {
            payload: HostDbQueryResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostDbQueryResultTag::Err,
        },
    }
}

fn pairs_from_roc(pairs: RocList<HostDbFirstArg1>) -> Vec<Pair> {
    let copied = pairs.as_slice().iter().map(|pair| (pair.column.as_str().to_owned(), cell_from_roc(&pair.cell))).collect();
    unsafe { abi::decref_list_of_anon_struct7ab8752fd5873470(pairs, roc_host()) };
    copied
}

fn count_result(result: laravel::Result<u64>) -> HostDbDeleteResult {
    match result {
        Ok(count) => HostDbDeleteResult { payload: HostDbDeleteResultPayload { ok: ManuallyDrop::new(count) }, tag: HostDbDeleteResultTag::Ok },
        Err(error) => HostDbDeleteResult {
            payload: HostDbDeleteResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostDbDeleteResultTag::Err,
        },
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_update(
    chain: HostDbQueryArg0,
    pairs: RocList<HostDbFirstArg1>,
    columns: RocList<HostDbFirstArg2>,
) -> HostDbDeleteResult {
    let chain = chain_from_roc(chain);
    let pairs = pairs_from_roc(pairs);
    let rust_columns = columns_from_roc(&columns);
    unsafe { abi::decref_list_of_anon_struct6ff20c899bbc9eab(columns, roc_host()) };
    count_result(context::block_on(database::update(chain, pairs, rust_columns)))
}

/// The glue gives a hosted function with one record argument its own struct, with the fields of the chain.
#[unsafe(no_mangle)]
pub extern "C" fn roc_db_delete(chain: HostDbDeleteArgs) -> HostDbDeleteResult {
    let chain = chain_from_roc(HostDbQueryArg0 {
        limit: chain.limit,
        offset: chain.offset,
        conditions: chain.conditions,
        orders: chain.orders,
        table: chain.table,
    });
    count_result(context::block_on(database::delete(chain)))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_update_row(
    table: RocStr,
    id: i64,
    pairs: RocList<HostDbFirstArg1>,
    columns: RocList<HostDbFirstArg2>,
) -> HostDbCreateResult {
    let (table, pairs, columns) = query_arguments(table, pairs, columns);
    match context::block_on(database::update_row(table, id, pairs, columns)) {
        Ok(row) => HostDbCreateResult {
            payload: HostDbCreateResultPayload { ok: ManuallyDrop::new(row_to_roc(row)) },
            tag: HostDbCreateResultTag::Ok,
        },
        Err(error) => HostDbCreateResult {
            payload: HostDbCreateResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostDbCreateResultTag::Err,
        },
    }
}

fn unit_result(result: laravel::Result<()>) -> HostDbBeginResult {
    match result {
        Ok(()) => HostDbBeginResult { payload: HostDbBeginResultPayload { ok: [] }, tag: HostDbBeginResultTag::Ok },
        Err(error) => HostDbBeginResult {
            payload: HostDbBeginResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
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
