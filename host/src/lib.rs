//! The Rust host of the Roc platform. It wraps `laravel-rust`.
// A host test has no C `main`, so most of the bridge is unreachable there.
#![cfg_attr(test, allow(dead_code))]

mod auth;
mod bridge;
mod channels;
mod commands;
mod config;
mod context;
mod database;
mod events;
mod failure;
mod fake_values;
mod laravel_app;
mod middleware;
mod migrations;
mod pagination;
#[allow(warnings, clippy::all)]
mod roc_platform_abi;
mod routing;
mod seeder;
mod testing;

/// A host test links no Roc app. The seeder registration keeps the call to `roc_seed` alive,
/// so the test binary needs a symbol for it.
#[cfg(test)]
#[unsafe(no_mangle)]
extern "C" fn roc_seed() -> roc_platform_abi::Reply {
    unreachable!("a host test runs no Roc seeder")
}
