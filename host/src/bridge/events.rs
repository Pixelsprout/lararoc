use std::mem::ManuallyDrop;

use super::{Reply, reply, roc_str, take_str};
use crate::{context, failure};
use crate::roc_platform_abi::{self as abi, HostEventDispatched, HostEventDispatchedPayload, HostEventDispatchedTag as Tag, RocStr};

pub fn listen(index: u64, payload: String) -> Reply {
    let response = unsafe { abi::roc_listen_owned(index, roc_str(&payload)) };
    reply(&response)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_event_dispatch(name: RocStr, payload: RocStr) -> HostEventDispatched {
    let event = crate::events::RocEvent { name: take_str(name), payload: take_str(payload) };
    context::take_listener_abort();
    let result = context::block_on(laravel::event::dispatch(event));
    match result {
        Ok(()) => HostEventDispatched { payload: HostEventDispatchedPayload { done: [] }, tag: Tag::Done },
        Err(error) => match context::take_listener_abort() {
            // The listener's `Abort(422)` stays `Abort(422)`.
            Some(status) => HostEventDispatched { payload: HostEventDispatchedPayload { abort: ManuallyDrop::new(status) }, tag: Tag::Abort },
            None => HostEventDispatched {
                payload: HostEventDispatchedPayload { failure: ManuallyDrop::new(failure::keep(error)) },
                tag: Tag::Failure,
            },
        },
    }
}
