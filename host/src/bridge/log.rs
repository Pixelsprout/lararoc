use super::take_str;
use crate::context;
use crate::roc_platform_abi::RocStr;

#[unsafe(no_mangle)]
pub extern "C" fn roc_log(level: u8, message: RocStr, fields: RocStr) {
    let text = take_str(message);
    let fields_text = take_str(fields);
    let fields: serde_json::Value = serde_json::from_str(&fields_text).unwrap_or(serde_json::Value::String(fields_text));
    // Inside the captured context, so the request span and its fields are current.
    let _ = context::block_on(async move {
        match level {
            0 => tracing::debug!(target: "app", fields = %fields, "{text}"),
            1 => tracing::info!(target: "app", fields = %fields, "{text}"),
            2 => tracing::warn!(target: "app", fields = %fields, "{text}"),
            _ => tracing::error!(target: "app", fields = %fields, "{text}"),
        }
        Ok(())
    });
}
