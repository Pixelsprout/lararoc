use super::{roc_host, roc_str, take_str};
use crate::roc_platform_abi::{HostSessionWrite, HostSessionWriteTag, RocStr};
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

/// A change to one session key. `Put` and `Flash` hold JSON text.
enum Write {
    Put(String),
    Flash(String),
    Forget,
}

fn decode(change: HostSessionWrite) -> Write {
    let decoded = unsafe {
        match change.tag {
            HostSessionWriteTag::Put => Write::Put(change.borrow_payload_put_unchecked().as_str().to_owned()),
            HostSessionWriteTag::Flash => Write::Flash(change.borrow_payload_flash_unchecked().as_str().to_owned()),
            HostSessionWriteTag::Forget => Write::Forget,
        }
    };
    unsafe { change.decref(roc_host()) };
    decoded
}

/// Returns 0, or the handle of the framework error.
#[unsafe(no_mangle)]
pub extern "C" fn roc_session_write(key: RocStr, change: HostSessionWrite) -> u64 {
    let (key, change) = (take_str(key), decode(change));
    match write(&key, change) {
        Ok(()) => failure::NONE,
        Err(message) => failure::keep(laravel::Error::msg(message)),
    }
}

fn write(key: &str, change: Write) -> Result<(), String> {
    let session = context::session().ok_or(NO_SESSION)?;
    let parsed = |value: &str| serde_json::from_str::<serde_json::Value>(value).map_err(|error| format!("the session value of {key} is not JSON: {error}"));
    match change {
        Write::Put(value) => session.put(key, parsed(&value)?),
        Write::Flash(value) => session.flash(key, parsed(&value)?),
        Write::Forget => session.forget(key),
    }
    Ok(())
}
