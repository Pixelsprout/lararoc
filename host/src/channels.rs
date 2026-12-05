//! Private channels whose authorize function is Roc.

use laravel::broadcast::Channels;
use laravel::http::Request;

use crate::bridge::{self, Snapshot};
use crate::context;

pub fn register(channels: &mut Channels, names: Vec<String>) {
    for (index, name) in names.into_iter().enumerate() {
        let index = index as u64;
        channels.private(&name, move |request: Request| async move {
            let snapshot = Snapshot { method: request.method().to_string(), path: request.path().to_string() };
            let reply = context::enter(move || bridge::channels::authorize(index, snapshot)).await?;
            if reply.kind == 0 { Ok(reply.status == 200) } else { Err(reply.into_error()) }
        });
    }
}
