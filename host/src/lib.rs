//! The Rust host of the Roc platform. It wraps `laravel-rust`.

mod auth;
mod bridge;
mod channels;
mod context;
mod database;
mod events;
mod failure;
mod fake_values;
mod laravel_app;
#[allow(warnings, clippy::all)]
mod roc_platform_abi;
mod seeder;
mod testing;
