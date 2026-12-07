use super::{list_to_roc, roc_str};
use crate::context;
use crate::pagination::{self, Page};
use crate::roc_platform_abi::{HostDbPage, HostDbPageLinks};

#[unsafe(no_mangle)]
pub extern "C" fn roc_db_current_page() -> u64 {
    context::block_on(async { Ok(pagination::current_page()) }).unwrap_or(1)
}

/// A null number is 0 and a null URL is "", as `HostDb.Page` states.
#[unsafe(no_mangle)]
pub extern "C" fn roc_db_page(total: u64, per_page: u64, current_page: u64, count: u64) -> HostDbPage {
    let page = || pagination::page(total, per_page, current_page, count);
    // The paginator builds its URLs from the request in the Laravel context, when there is one.
    page_to_roc(context::block_on(async { Ok(page()) }).unwrap_or_else(|_| page()))
}

fn url_to_roc(url: Option<String>) -> crate::roc_platform_abi::RocStr {
    roc_str(url.as_deref().unwrap_or(""))
}

fn page_to_roc(page: Page) -> HostDbPage {
    let links: Vec<HostDbPageLinks> = page
        .links
        .into_iter()
        .map(|link| HostDbPageLinks {
            page: link.page.unwrap_or(0),
            label: roc_str(&link.label),
            url: url_to_roc(link.url),
            active: link.active,
        })
        .collect();
    HostDbPage {
        current_page: page.current_page,
        from: page.from.unwrap_or(0),
        last_page: page.last_page,
        per_page: page.per_page,
        to: page.to.unwrap_or(0),
        total: page.total,
        first_page_url: roc_str(&page.first_page_url),
        last_page_url: roc_str(&page.last_page_url),
        links: list_to_roc(&links),
        next_page_url: url_to_roc(page.next_page_url),
        path: roc_str(&page.path),
        prev_page_url: url_to_roc(page.prev_page_url),
    }
}
