//! The Rust host of the Roc platform. It wraps `laravel-rust`.
// A host test has no C `main`, so most of the bridge is unreachable there.
#![cfg_attr(test, allow(dead_code))]

// Roc allocates through the Rust global allocator. musl's malloc has one lock, and Roc threads on
// a CPU-limited container contend for it until throughput falls below the arrival rate.
#[global_allocator]
static ALLOCATOR: mimalloc::MiMalloc = mimalloc::MiMalloc;

mod args;
mod auth;
mod bound;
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
#[cfg(test)]
mod test_support;
mod testing;
mod validation;
