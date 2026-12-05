//! The framework sections of the Roc app, replayed on the framework config at start.

use laravel::config::cors::{Allowed, Cors, OriginPattern};
use laravel::config::database::ConnectionConfig;
use laravel::config::{Config, Env};
use laravel::time::ToSpan;
use serde::Deserialize;

#[derive(Deserialize)]
pub struct Sections {
    cors: CorsSection,
    database: Vec<DatabaseStep>,
}

#[derive(Deserialize)]
struct CorsSection {
    paths: Vec<String>,
    methods: AllowedSection,
    origins: AllowedSection,
    origin_patterns: Vec<String>,
    headers: AllowedSection,
    exposed_headers: Vec<String>,
    max_age: MaxAge,
    credentials: bool,
}

#[derive(Deserialize)]
struct AllowedSection {
    any: bool,
    only: Vec<String>,
}

#[derive(Deserialize)]
struct MaxAge {
    set: bool,
    seconds: i64,
}

#[derive(Deserialize)]
struct DatabaseStep {
    step: String,
    name: String,
    url: String,
}

fn allowed<T>(section: AllowedSection) -> Allowed<T>
where
    for<'a> &'a str: TryInto<T>,
    for<'a> <&'a str as TryInto<T>>::Error: std::fmt::Debug,
{
    if section.any { Allowed::Any } else { Allowed::only(section.only.iter().map(String::as_str)) }
}

/// The `with_config` callback. It runs after the framework built its own sections from the Env.
pub fn replay(config: &mut Config, env: &Env) {
    let sections = crate::bridge::config::sections(env);
    let cors = sections.cors;
    config.cors = Cors {
        paths: cors.paths,
        methods: allowed(cors.methods),
        origins: allowed(cors.origins),
        origin_patterns: cors.origin_patterns.iter().map(|pattern| OriginPattern::new(pattern)).collect(),
        headers: allowed(cors.headers),
        exposed_headers: cors.exposed_headers.iter().map(|name| name.parse().expect("an invalid exposed header name")).collect(),
        max_age: cors.max_age.set.then(|| cors.max_age.seconds.seconds().into()),
        credentials: cors.credentials,
    };
    for step in sections.database {
        match step.step.as_str() {
            "from_env" => config.database = laravel::config::database::Database::from_env(env),
            "add_connection" => {
                config.database.add_connection(step.name, ConnectionConfig::new(step.url));
            }
            "apply_env" => {
                config.database.apply_env(env);
            }
            other => panic!("the platform sent an unknown database step `{other}`"),
        }
    }
}
