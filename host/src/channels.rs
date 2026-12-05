//! Private channels whose authorize function is Roc.

use laravel::broadcast::Channels;
use laravel::http::Request;

use crate::bridge::{self, Reply};
use crate::context;

pub fn register(channels: &mut Channels, names: Vec<String>) {
    for (index, name) in names.into_iter().enumerate() {
        let index = index as u64;
        channels.private(&name, move |request: Request| async move {
            let snapshot = crate::routing::snapshot(&request);
            let reply = context::enter(move || bridge::channels::authorize(index, snapshot)).await?;
            match reply {
                Reply::Decision(allowed) => Ok(allowed),
                other => Err(other.into_error()),
            }
        });
    }
}
