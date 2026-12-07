use std::mem::ManuallyDrop;

use super::database::cell_to_roc;
use super::{list_to_roc, roc_str, take_str, try_to_roc};
use crate::roc_platform_abi::{
    AnonStruct5e2097072e24e0ff as RocField, HostRequestValidateResult, HostRequestValidateResultPayload,
    HostRequestValidateResultTag, RocStr,
};
use crate::{context, validation};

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
