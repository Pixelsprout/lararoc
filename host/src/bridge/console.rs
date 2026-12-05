use std::cell::Cell;
use std::mem::ManuallyDrop;

use ::laravel::console::Console;
use ::laravel::foundation::Inspiring;

use super::{Reply, reply, roc_str, take_str};
use crate::context;
use crate::failure;
use crate::roc_platform_abi::{self as abi, HostConsoleQuoteResult, HostConsoleQuoteResultPayload, HostConsoleQuoteResultTag, RocStr};

thread_local! {
    static CONSOLE: Cell<*mut Console> = const { Cell::new(std::ptr::null_mut()) };
}

/// Lends the console of the running command to the effects of `call`, on this thread only.
pub fn with_console<T>(console: &mut Console, call: impl FnOnce() -> T) -> T {
    let outer = CONSOLE.with(|slot| slot.replace(console));
    let result = call();
    CONSOLE.with(|slot| slot.set(outer));
    result
}

pub fn command(index: u64) -> Reply {
    let response = unsafe { abi::roc_command_owned(index) };
    reply(&response)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_console_write(level: u8, text: RocStr) -> bool {
    let text = take_str(text);
    let pointer = CONSOLE.with(Cell::get);
    // SAFETY: `with_console` holds the `&mut Console` for as long as the pointer is set, and the
    // Roc call that reaches this effect runs inside it on the same thread.
    let Some(console) = (unsafe { pointer.as_mut() }) else {
        return false;
    };
    match level {
        0 => console.line(text),
        1 => console.info(text),
        2 => console.warn(text),
        _ => console.error(text),
    }
    true
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_console_quote() -> HostConsoleQuoteResult {
    let quote = context::block_on(async {
        let inspiring = ::laravel::container::resolve::<Inspiring>().await?;
        Ok(inspiring.quote().to_owned())
    });
    match quote {
        Ok(text) => HostConsoleQuoteResult {
            payload: HostConsoleQuoteResultPayload { ok: ManuallyDrop::new(roc_str(&text)) },
            tag: HostConsoleQuoteResultTag::Ok,
        },
        Err(error) => HostConsoleQuoteResult {
            payload: HostConsoleQuoteResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostConsoleQuoteResultTag::Err,
        },
    }
}
