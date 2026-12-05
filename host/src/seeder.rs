//! The one seeder that the host gives to the framework. The seeder registry reads only
//! `inventory` records, so the host submits a fixed record whose body enters Roc.

use std::pin::Pin;

use laravel::db::__Seeder;

use crate::bridge;
use crate::context::{self, Context};

pub const CRATE: &str = "roc_host";

fn path() -> &'static str {
    "roc_host::seeder::database"
}

// Roc runs inline on the seeding task. The framework lets only the task that opened the
// transaction join it, so a `spawn_blocking` thread would write outside the transaction.
fn run() -> Pin<Box<dyn Future<Output = laravel::Result<()>> + Send>> {
    Box::pin(async {
        laravel::db::__seed("database", async {
            let context = Context::capture();
            let reply = tokio::task::block_in_place(|| context::with(context, bridge::seeder::seed));
            match reply.kind {
                0 => Ok(()),
                4 => Err(laravel::abort(reply.status)),
                _ => Err(laravel::abort_with(500, reply.a)),
            }
        })
        .await
    })
}

inventory::submit! {
    __Seeder { crate_name: CRATE, name: "database", path, default: true, run }
}
