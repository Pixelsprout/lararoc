use super::{Reply, reply, roc_str, take_str};
use crate::{context, failure};
use crate::roc_platform_abi::{self as abi, RocStr};

pub fn listen(index: u64, payload: String) -> Reply {
    let response = unsafe { abi::roc_listen_owned(index, roc_str(&payload)) };
    reply(&response)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_event_dispatch(name: RocStr, payload: RocStr) -> abi::AnonStruct2c9ee602c2fb9679 {
    let event = crate::events::RocEvent { name: take_str(name), payload: take_str(payload) };
    context::take_listener_abort();
    let result = context::block_on(laravel::event::dispatch(event));
    let (kind, status, failure) = match result {
        Ok(()) => (0, 200, failure::NONE),
        Err(error) => match context::take_listener_abort() {
            // The listener's `Abort(422)` stays `Abort(422)`.
            Some(status) => (4, status, failure::NONE),
            None => (5, 500, failure::keep(error)),
        },
    };
    abi::AnonStruct2c9ee602c2fb9679 { failure, status, kind }
}
