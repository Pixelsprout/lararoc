use std::process::ExitCode;

use laravel::Application;
use laravel::foundation::ApplicationBuilder;

use crate::bridge::{self, describe::AppDescription};
use crate::roc_platform_abi::Group;

pub fn run() -> ExitCode {
    bridge::init();
    let description = bridge::describe::describe();
    let guard_columns: Vec<(String, String)> =
        description.guard.columns.iter().map(|column| (column.name.clone(), column.kind.clone())).collect();
    if description.guard.enabled && let Err(message) = crate::auth::install(description.guard.table.clone(), &guard_columns) {
        eprintln!("{message}");
        return ExitCode::FAILURE;
    }
    let mut args = crate::args::all();
    let lossy: Vec<String> = args.iter().map(|arg| arg.to_string_lossy().into_owned()).collect();
    if let Err(message) = crate::migrations::refuse_prune(&lossy) {
        eprintln!("{message}");
        return ExitCode::FAILURE;
    }
    if lossy.get(1).map(String::as_str) == Some("test") {
        return crate::testing::run(description);
    }
    let program = if args.is_empty() { "app".into() } else { args.remove(0) };
    configure(description).run_with(program, args)
}

/// The one application of the Roc description. The command `test` builds one for each test.
pub fn configure(description: AppDescription) -> ApplicationBuilder {
    let AppDescription { web, api, guard, listeners, migrations, channels, health, middleware, commands, schedule, tests: _ } = description;

    let builder = crate::routing::install(Application::configure().with_config(crate::config::replay), web, api);
    let builder = crate::migrations::install(builder, migrations);
    crate::commands::install(builder, commands, schedule)
        .with_seeders(|seeders, _| {
            seeders.discover(crate::seeder::CRATE);
        })
        .with_auth(move |auth, _| {
            if guard.enabled {
                auth.session::<crate::auth::RocUsers>();
            }
            crate::routing::mark_pages(auth);
        })
        .with_services(|services| {
            services.instance(crate::auth::RocTokens);
        })
        .with_events(move |events, _| crate::events::register(events, listeners))
        .with_middleware(move |config, _| crate::middleware::register(config, middleware))
        .with_routing(move |routing, _| {
            routing
                .web(|route| crate::routing::register(Group::Web, route))
                .api(|route| crate::routing::register(Group::Api, route))
                .channels(move |channel| crate::channels::register(channel, channels));
            if !health.is_empty() {
                routing.health(&health);
            }
        })
}
