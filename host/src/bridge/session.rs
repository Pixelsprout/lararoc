use super::{roc_str, take_str};
use crate::context;
use crate::roc_platform_abi::RocStr;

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

/// kind: 0 put, 1 flash, 2 forget. Returns the failure message, or an empty string.
#[unsafe(no_mangle)]
pub extern "C" fn roc_session_write(kind: u8, key: RocStr, value: RocStr) -> RocStr {
    let (key, value) = (take_str(key), take_str(value));
    let Some(session) = context::session() else {
        return roc_str(NO_SESSION);
    };
    let parsed = || serde_json::from_str::<serde_json::Value>(&value);
    let failure = match kind {
        0 | 1 => match parsed() {
            Ok(value) if kind == 0 => {
                session.put(&key, value);
                String::new()
            }
            Ok(value) => {
                session.flash(&key, value);
                String::new()
            }
            Err(error) => format!("the session value of {key} is not JSON: {error}"),
        },
        2 => {
            session.forget(&key);
            String::new()
        }
        _ => format!("the platform sent an unknown session write {kind}"),
    };
    roc_str(&failure)
}
