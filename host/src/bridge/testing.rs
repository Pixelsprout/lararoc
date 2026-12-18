use super::{Reply, reply, roc_host, take_str};
use crate::roc_platform_abi::{
    self as abi, HostTestAssertion, HostTestAssertionTag as Tag, HostTestDatabaseAssertion, HostTestDatabaseAssertionTag as DatabaseTag, RocStr,
};
use crate::testing::{Assertion, DatabaseAssertion};

pub fn run_test(index: u64) -> Reply {
    let response = unsafe { abi::roc_run_test_owned(index) };
    reply(&response)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_get(path: RocStr) -> u64 {
    crate::testing::get(take_str(path))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_assert(id: u64, assertion: HostTestAssertion) {
    crate::testing::assert(id, decode(assertion));
}

fn decode(assertion: HostTestAssertion) -> Assertion {
    let text = |value: &RocStr| value.as_str().to_owned();
    let decoded = unsafe {
        match assertion.tag {
            Tag::Bytes => Assertion::Bytes(assertion.borrow_payload_bytes_unchecked().as_slice().to_vec()),
            Tag::Ok => Assertion::Ok,
            Tag::Json => Assertion::Json(text(assertion.borrow_payload_json_unchecked())),
            Tag::InertiaPage => Assertion::InertiaPage,
            Tag::InertiaComponent => Assertion::InertiaComponent(text(assertion.borrow_payload_inertia_component_unchecked())),
            Tag::InertiaHasCount => {
                let check = assertion.borrow_payload_inertia_has_count_unchecked();
                Assertion::InertiaHasCount { path: text(&check.path), count: check.count }
            }
            Tag::InertiaEquals => {
                let check = assertion.borrow_payload_inertia_equals_unchecked();
                Assertion::InertiaEquals { path: text(&check.path), value: text(&check.value) }
            }
            Tag::InertiaFlash => {
                let check = assertion.borrow_payload_inertia_flash_unchecked();
                Assertion::InertiaFlash { path: text(&check.path), value: text(&check.value) }
            }
            Tag::Status => Assertion::Status(*assertion.borrow_payload_status_unchecked()),
            Tag::See => Assertion::See(text(assertion.borrow_payload_see_unchecked())),
            Tag::DontSee => Assertion::DontSee(text(assertion.borrow_payload_dont_see_unchecked())),
            Tag::Header => {
                let header = assertion.borrow_payload_header_unchecked();
                Assertion::Header { name: text(&header.name), value: text(&header.value) }
            }
            Tag::RedirectTo => Assertion::RedirectTo(text(assertion.borrow_payload_redirect_to_unchecked())),
            Tag::Invalid => Assertion::Invalid(assertion.borrow_payload_invalid_unchecked().as_slice().iter().map(text).collect()),
            Tag::SessionHasInput => {
                let input = assertion.borrow_payload_session_has_input_unchecked();
                Assertion::SessionHasInput { key: text(&input.key), value: text(&input.value) }
            }
            Tag::SessionMissingInput => Assertion::SessionMissingInput(text(assertion.borrow_payload_session_missing_input_unchecked())),
            Tag::Authenticated => Assertion::Authenticated,
            Tag::Guest => Assertion::Guest,
        }
    };
    unsafe { assertion.decref(roc_host()) };
    decoded
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_send(call: RocStr, data: abi::RocListWith<u8, false>) -> u64 {
    let text = take_str(call);
    let mut call: crate::testing::Call = serde_json::from_str(&text).unwrap_or_else(|error| panic!("the platform sent a test request the host cannot read: {error}"));
    call.bytes = data.as_slice().to_vec();
    unsafe { data.decref(roc_host()) };
    crate::testing::send(call)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_assert_database(table: RocStr, assertion: HostTestDatabaseAssertion) {
    let table = take_str(table);
    let decoded = unsafe {
        match assertion.tag {
            DatabaseTag::Has => DatabaseAssertion::Has(assertion.borrow_payload_has_unchecked().as_str().to_owned()),
            DatabaseTag::Missing => DatabaseAssertion::Missing(assertion.borrow_payload_missing_unchecked().as_str().to_owned()),
            DatabaseTag::Count => DatabaseAssertion::Count(*assertion.borrow_payload_count_unchecked()),
        }
    };
    unsafe { assertion.decref(roc_host()) };
    crate::testing::assert_database(table, decoded);
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_expects_database_query_count(count: u64) {
    crate::testing::expect_query_count(count);
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_travel(seconds: u64) {
    crate::testing::travel(seconds);
}
