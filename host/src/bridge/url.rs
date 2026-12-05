use std::mem::ManuallyDrop;

use super::{roc_str, take_str};
use crate::{context, failure};
use crate::roc_platform_abi::{HostUrlRouteResult, HostUrlRouteResultPayload, HostUrlRouteResultTag, RocStr};

#[unsafe(no_mangle)]
pub extern "C" fn roc_url_route(name: RocStr, params: RocStr) -> HostUrlRouteResult {
    let (name, params) = (take_str(name), take_str(params));
    match context::block_on(async { crate::routing::url(&name, &params) }) {
        Ok(url) => HostUrlRouteResult {
            payload: HostUrlRouteResultPayload { ok: ManuallyDrop::new(roc_str(&url)) },
            tag: HostUrlRouteResultTag::Ok,
        },
        Err(error) => HostUrlRouteResult {
            payload: HostUrlRouteResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostUrlRouteResultTag::Err,
        },
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_url_to(path: RocStr) -> RocStr {
    let path = take_str(path);
    let url = context::block_on(async { Ok(laravel::url::to(&path)) }).unwrap_or(path);
    roc_str(&url)
}
