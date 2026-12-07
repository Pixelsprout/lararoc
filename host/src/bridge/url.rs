use std::mem::ManuallyDrop;

use super::{roc_str, take_str, try_to_roc};
use crate::context;
use crate::roc_platform_abi::{HostUrlRouteResult, HostUrlRouteResultPayload, HostUrlRouteResultTag, RocStr};

#[unsafe(no_mangle)]
pub extern "C" fn roc_url_route(name: RocStr, params: RocStr) -> HostUrlRouteResult {
    let (name, params) = (take_str(name), take_str(params));
    try_to_roc!(
        context::block_on(async { crate::routing::url(&name, &params) }),
        HostUrlRouteResult,
        HostUrlRouteResultPayload,
        HostUrlRouteResultTag,
        |url| ManuallyDrop::new(roc_str(&url))
    )
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_url_to(path: RocStr) -> RocStr {
    let path = take_str(path);
    let url = context::block_on(async { Ok(laravel::url::to(&path)) }).unwrap_or(path);
    roc_str(&url)
}
