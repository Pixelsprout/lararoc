use super::{roc_str, take_str};
use crate::roc_platform_abi::RocStr;
use crate::{context, failure};

const NO_SESSION: &str = "there's no session: only routes in the `web` group have one, started by StartSession";

#[unsafe(no_mangle)]
pub extern "C" fn roc_session_get(key: RocStr) -> RocStr {
    let key = take_str(key);
    let value = context::session().and_then(|session| session.get::<serde_json::Value>(&key));
    roc_str(&value.map(|value| value.to_string()).unwrap_or_default())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_session_has(key: RocStr) -> bool {
    let key = take_str(key);
    context::session().is_some_and(|session| session.has(&key))
}

/// kind: 0 put, 1 flash, 2 forget. Returns 0, or the handle of the framework error.
#[unsafe(no_mangle)]
pub extern "C" fn roc_session_write(kind: u8, key: RocStr, value: RocStr) -> u64 {
    let (key, value) = (take_str(key), take_str(value));
    match write(kind, &key, &value) {
        Ok(()) => failure::NONE,
        Err(message) => failure::keep(laravel::Error::msg(message)),
    }
}

fn write(kind: u8, key: &str, value: &str) -> Result<(), String> {
    let session = context::session().ok_or(NO_SESSION)?;
    let parsed = || serde_json::from_str::<serde_json::Value>(value).map_err(|error| format!("the session value of {key} is not JSON: {error}"));
    match kind {
        0 => session.put(key, parsed()?),
        1 => session.flash(key, parsed()?),
        2 => session.forget(key),
        _ => return Err(format!("the platform sent an unknown session write {kind}")),
    }
    Ok(())
}
