//! One framework event type for every Roc event. The framework keys a listener by Rust type, so
//! each Roc listener is a framework listener that skips other names.

use laravel::event::{Dispatcher, Event};

use crate::bridge;
use crate::context;

pub struct RocEvent {
    pub name: String,
    pub payload: String,
}

pub fn register(events: &mut Dispatcher, names: Vec<String>) {
    for (index, name) in names.into_iter().enumerate() {
        let index = index as u64;
        let listener = move |event: Event<RocEvent>| {
            let name = name.clone();
            async move {
                if event.name != name {
                    return Ok(());
                }
                let payload = event.payload.clone();
                let reply = context::enter(move || bridge::events::listen(index, payload)).await?;
                if reply.kind == 0 {
                    return Ok(());
                }
                let error = laravel::abort_with(reply.status, reply.a.clone());
                context::keep_listener_error(reply);
                Err(error)
            }
        };
        // A plain `listen` waits for the commit of an open transaction.
        events.listen_at_dispatch(listener);
    }
}
