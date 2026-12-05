use std::process::ExitCode;

use laravel::Application;
use laravel::foundation::ApplicationBuilder;
use laravel::inertia;
use laravel::http::Request;

use crate::bridge::{self, describe::AppDescription};

pub fn run() -> ExitCode {
    bridge::init();
    let description = bridge::describe::describe();
    if description.guard.enabled
        && let Err(message) = crate::auth::install(description.guard.table.clone(), &description.guard.columns)
    {
        eprintln!("{message}");
        return ExitCode::FAILURE;
    }
    if let Err(message) = crate::migrations::refuse_prune(&std::env::args().collect::<Vec<_>>()) {
        eprintln!("{message}");
        return ExitCode::FAILURE;
    }
    if std::env::args().nth(1).as_deref() == Some("test") {
        return crate::testing::run(description);
    }
    configure(description).run()
}

/// The one application of the Roc description. The command `test` builds one for each test.
pub fn configure(description: AppDescription) -> ApplicationBuilder {
    let AppDescription { web, api, guard, listeners, migrations, channels, tests: _ } = description;

    let builder = crate::routing::install(Application::configure().with_config(crate::config::replay), web, api);
    crate::migrations::install(builder, migrations)
        .with_seeders(|seeders, _| {
            seeders.discover(crate::seeder::CRATE);
        })
        .with_auth(move |auth, _| {
            if guard.enabled {
                auth.session::<crate::auth::RocUsers>();
            }
        })
        .with_events(move |events, _| crate::events::register(events, listeners))
        .with_middleware(|config, _| {
            config.web(|web| {
                web.append(inertia::middleware(HostInertia));
            });
        })
        .with_routing(move |routing, _| {
            routing
                .web(|route| crate::routing::register(0, route))
                .api(|route| crate::routing::register(1, route))
                .channels(move |channel| crate::channels::register(channel, channels));
        })
}

/// The Inertia middleware with no shared props, until the app gives its own `share!`.
struct HostInertia;

impl inertia::Middleware for HostInertia {
    async fn share(&self, _request: &Request) -> laravel::Result<inertia::Props> {
        Ok(inertia::Props::new())
    }
}
