use super::{Reply, reply, roc_str, take_str};
use crate::context;
use crate::roc_platform_abi::{self as abi, RocStr};

pub fn listen(index: u64, payload: String) -> Reply {
    let response = unsafe { abi::roc_listen_owned(index, roc_str(&payload)) };
    reply(&response)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_event_dispatch(name: RocStr, payload: RocStr) -> abi::AnonStruct7b00fcb4ddba57e6 {
    let event = crate::events::RocEvent { name: take_str(name), payload: take_str(payload) };
    context::take_listener_error();
    let result = context::block_on(laravel::event::dispatch(event));
    let reply = match result {
        Ok(()) => Reply { kind: 0, status: 200, a: String::new(), b: String::new(), headers: String::new() },
        // The listener that failed left its Roc error here, so `Abort(422)` stays `Abort(422)`.
        Err(error) => context::take_listener_error().unwrap_or(Reply { kind: 5, status: 500, a: error.to_string(), b: String::new(), headers: String::new() }),
    };
    abi::AnonStruct7b00fcb4ddba57e6 { a: roc_str(&reply.a), status: reply.status, kind: reply.kind }
}
