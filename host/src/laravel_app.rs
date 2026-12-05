use std::process::ExitCode;

use laravel::Application;
use laravel::foundation::ApplicationBuilder;
use laravel::http::{IntoResponse, Json, Request, Response};
use laravel::inertia;
use laravel::routing::Router;

use crate::bridge::describe::{AppDescription, RouteDescription};
use crate::bridge::{self, Reply};
use crate::context::{self, Context};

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
    let AppDescription { web, api, guard, listeners, migrations, channels, middleware, tests: _ } = description;

    crate::migrations::install(Application::configure().with_config(crate::config::replay), migrations)
        .with_seeders(|seeders, _| {
            seeders.discover(crate::seeder::CRATE);
        })
        .with_auth(move |auth, _| {
            if guard.enabled {
                auth.session::<crate::auth::RocUsers>();
            }
        })
        .with_events(move |events, _| crate::events::register(events, listeners))
        .with_middleware(move |config, _| crate::middleware::register(config, middleware))
        .with_routing(move |routing, _| {
            routing
                .web(move |route| register(0, web, route))
                .api(move |route| register(1, api, route))
                .channels(move |channel| crate::channels::register(channel, channels));
        })
}

fn register(group: u8, routes: Vec<RouteDescription>, router: &mut Router) {
    for (index, description) in routes.into_iter().enumerate() {
        let index = index as u64;
        let handler = move |request: Request| async move {
            let snapshot = crate::middleware::snapshot(&request);
            let context = Context::capture().with_session(&request);
            let (reply, _) = context::enter_with(context, move || {
                crate::testing::trace("handler", &snapshot.path);
                bridge::routing::handle(group, index, snapshot)
            })
            .await?;
            respond(reply)
        };
        match description.method.as_str() {
            "GET" => router.get(&description.uri, handler),
            _ => router.fallback(handler),
        };
    }
}

pub fn respond(reply: Reply) -> laravel::Result<Response> {
    match reply.kind {
        0 => {
            let body: serde_json::Value = serde_json::from_str(&reply.a).map_err(|_| laravel::abort(500))?;
            Ok(Json(body).with_status(reply.status))
        }
        1 => {
            let props: serde_json::Value = serde_json::from_str(&reply.b).map_err(|_| laravel::abort(500))?;
            Ok(inertia::render(reply.a, props).into_response())
        }
        4 => Err(laravel::abort(reply.status)),
        // The message is in the body until `Laravel.Failure` is a host handle.
        _ => Ok(Json(serde_json::json!({ "framework_failure": reply.a })).with_status(500).into_response()),
    }
}
