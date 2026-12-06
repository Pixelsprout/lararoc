use std::mem::ManuallyDrop;

use super::database::cell_to_roc;
use super::{roc_host, roc_str, take_str};
use crate::roc_platform_abi::{
    AnonStruct5e2097072e24e0ff as RocField, HostRequestValidateResult, HostRequestValidateResultPayload,
    HostRequestValidateResultTag, RocList, RocStr,
};
use crate::{context, failure, validation};

#[unsafe(no_mangle)]
pub extern "C" fn roc_request_validate(rule_set: RocStr) -> HostRequestValidateResult {
    let rule_set = take_str(rule_set);
    let result = match context::input() {
        Some(input) => context::block_on(validation::validate(&rule_set, &input)),
        None => Err(laravel::Error::msg("validate! needs a request: call it in a route handler or a middleware")),
    };
    match result {
        Ok(validated) => {
            let fields: Vec<RocField> =
                validated.into_iter().map(|(name, cell)| RocField { name: roc_str(&name), value: cell_to_roc(cell) }).collect();
            // Each field moves into the list, so the shallow copy of `from_slice` makes no second owner.
            let list = unsafe { RocList::from_slice(&fields, roc_host()) };
            HostRequestValidateResult {
                payload: HostRequestValidateResultPayload { ok: ManuallyDrop::new(list) },
                tag: HostRequestValidateResultTag::Ok,
            }
        }
        Err(error) => HostRequestValidateResult {
            payload: HostRequestValidateResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostRequestValidateResultTag::Err,
        },
    }
}
