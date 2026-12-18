use std::mem::ManuallyDrop;

use super::database::{cell_to_roc, columns_from_roc, row_to_roc};
use super::{list_to_roc, roc_host, roc_str, take_str, try_to_roc};
use crate::roc_platform_abi::{
    self as abi, AnonStruct5e2097072e24e0ff as RocField, HostDbFirstArg2, HostRequestModelResult,
    HostRequestModelResultPayload, HostRequestModelResultTag, HostRequestValidateResult, HostRequestValidateResultPayload,
    HostRequestValidateResultTag, RocList, RocStr,
};
use crate::{bound, context, validation};

#[unsafe(no_mangle)]
pub extern "C" fn roc_request_model(
    parameter: RocStr,
    table: RocStr,
    id: i64,
    columns: RocList<HostDbFirstArg2>,
) -> HostRequestModelResult {
    let (parameter, table) = (take_str(parameter), take_str(table));
    let rust_columns = columns_from_roc(&columns);
    unsafe { abi::decref_list_of_anon_struct6ff20c899bbc9eab(columns, roc_host()) };
    try_to_roc!(
        context::block_on(bound::find(parameter, table, id, rust_columns)),
        HostRequestModelResult,
        HostRequestModelResultPayload,
        HostRequestModelResultTag,
        |row| {
            let rows: Vec<_> = row.into_iter().map(row_to_roc).collect();
            ManuallyDrop::new(list_to_roc(&rows))
        }
    )
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_request_validate(rule_set: RocStr) -> HostRequestValidateResult {
    let rule_set = take_str(rule_set);
    let result = match context::input() {
        Some(input) => context::block_on(validation::validate(&rule_set, &input)),
        None => Err(laravel::Error::msg("validate! needs a request: call it in a route handler or a middleware")),
    };
    try_to_roc!(result, HostRequestValidateResult, HostRequestValidateResultPayload, HostRequestValidateResultTag, |validated| {
        let fields: Vec<RocField> =
            validated.into_iter().map(|(name, cell)| RocField { name: roc_str(&name), value: cell_to_roc(cell) }).collect();
        ManuallyDrop::new(list_to_roc(&fields))
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_request_bytes() -> abi::HostRequestBytesResult {
    use abi::{HostRequestBytesResult, HostRequestBytesResultPayload, HostRequestBytesResultTag};
    try_to_roc!(
        context::request_bytes(),
        HostRequestBytesResult,
        HostRequestBytesResultPayload,
        HostRequestBytesResultTag,
        |bytes| ManuallyDrop::new(unsafe { abi::RocListWith::from_slice(&bytes, roc_host()) })
    )
}
