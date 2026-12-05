use std::sync::RwLock;

use laravel::config::Env;

use super::{roc_host, roc_str};
use crate::context;
use crate::roc_platform_abi::{self as abi, HostConfigApp, HostConfigEnv, RocList};

/// The Env of the last application that ran its config. The command `test` builds one
/// application at a time, so each test replaces it.
static ENV: RwLock<Vec<(String, String)>> = RwLock::new(Vec::new());

/// `Env` has no public list of its keys. Its `Debug` form lists the names without the values.
fn keys(env: &Env) -> Vec<String> {
    let text = format!("{env:?}");
    match (text.find('['), text.rfind(']')) {
        (Some(start), Some(end)) if start < end => serde_json::from_str(&text[start..=end]).unwrap_or_default(),
        _ => Vec::new(),
    }
}

/// Keeps the Env for `Config.get!`, then runs the framework sections of the app.
pub fn sections(env: &Env) -> crate::config::Sections {
    let pairs = keys(env).into_iter().filter_map(|key| Some((key.clone(), env.get::<String>(&key)?))).collect();
    *ENV.write().unwrap_or_else(|error| error.into_inner()) = pairs;
    let text = unsafe { abi::roc_config_owned() };
    serde_json::from_str(text.as_str()).unwrap_or_else(|error| panic!("the platform wrote config sections the host cannot read: {error}"))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_config_env() -> RocList<HostConfigEnv> {
    let pairs: Vec<HostConfigEnv> = ENV
        .read()
        .unwrap_or_else(|error| error.into_inner())
        .iter()
        .map(|(key, value)| HostConfigEnv { key: roc_str(key), value: roc_str(value) })
        .collect();
    unsafe { RocList::from_slice(&pairs, roc_host()) }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_config_app() -> HostConfigApp {
    let app = context::block_on(async { Ok(laravel::config().app.clone()) })
        .unwrap_or_else(|error| panic!("Config.app! ran outside a dispatch function: {error}"));
    HostConfigApp { env: roc_str(app.env.as_str()), name: roc_str(&app.name), url: roc_str(&app.url), debug: app.debug }
}
