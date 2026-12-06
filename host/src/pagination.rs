//! The values of a page of items, from the framework's `Paginator`. Plain Rust values only; no Roc type.

use laravel::pagination::Paginator;
use serde::{Deserialize, Serialize};

#[derive(Debug, PartialEq, Deserialize, Serialize)]
pub struct Link {
    pub url: Option<String>,
    pub label: String,
    /// A gap entry has no `page` key in the framework JSON.
    #[serde(default)]
    pub page: Option<u64>,
    pub active: bool,
}

/// Every value of the framework's paginator JSON except `data`.
#[derive(Debug, PartialEq, Deserialize, Serialize)]
pub struct Page {
    pub current_page: u64,
    pub first_page_url: String,
    pub from: Option<u64>,
    pub last_page: u64,
    pub last_page_url: String,
    pub links: Vec<Link>,
    pub next_page_url: Option<String>,
    pub path: String,
    pub per_page: u64,
    pub prev_page_url: Option<String>,
    pub to: Option<u64>,
    pub total: u64,
}

pub fn current_page() -> u64 {
    laravel::pagination::current_page()
}

/// The values of page `current_page` with `count` items, out of `total` items. The framework
/// paginator gets `count` placeholder items, so its `from`, `to`, and links rules apply unchanged.
pub fn page(total: u64, per_page: u64, current_page: u64, count: u64) -> Page {
    let placeholders = vec![(); usize::try_from(count).unwrap_or(usize::MAX)];
    let json = serde_json::to_value(Paginator::new(placeholders, total, per_page, current_page))
        .expect("a paginator of unit items serializes");
    serde_json::from_value(json).expect("the paginator JSON has every key of Page")
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::{Value, json};

    fn labels(page: &Page) -> Vec<&str> {
        page.links.iter().map(|link| link.label.as_str()).collect()
    }

    #[test]
    fn the_first_and_second_page_of_twenty() {
        let first = page(20, 15, 1, 15);
        assert_eq!((first.current_page, first.total, first.last_page, first.from, first.to), (1, 20, 2, Some(1), Some(15)));
        assert_eq!(first.prev_page_url, None);
        assert_eq!(first.next_page_url.as_deref(), Some("/?page=2"));

        let second = page(20, 15, 2, 5);
        assert_eq!((second.current_page, second.total, second.last_page, second.from, second.to), (2, 20, 2, Some(16), Some(20)));
        assert_eq!(second.prev_page_url.as_deref(), Some("/?page=1"));
        assert_eq!(second.next_page_url, None);
        assert_eq!((second.path.as_str(), second.first_page_url.as_str(), second.last_page_url.as_str()), ("/", "/?page=1", "/?page=2"));
    }

    #[test]
    fn a_page_past_the_last_has_no_from_or_to() {
        let past = page(20, 15, 3, 0);
        assert_eq!((past.current_page, past.last_page, past.from, past.to), (3, 2, None, None));
        assert_eq!(past.prev_page_url.as_deref(), Some("/?page=2"));
    }

    #[test]
    fn a_zero_per_page_becomes_one() {
        let one = page(3, 0, 1, 1);
        assert_eq!((one.per_page, one.last_page), (1, 3));
    }

    #[test]
    fn the_links_window_leaves_gaps_with_a_null_page() {
        let middle = page(200, 10, 10, 10);
        assert_eq!(
            labels(&middle),
            ["&laquo; Previous", "1", "2", "...", "7", "8", "9", "10", "11", "12", "13", "...", "19", "20", "Next &raquo;"]
        );
        let gap = Link { url: None, label: "...".into(), page: None, active: false };
        assert_eq!(middle.links[3], gap);
        assert_eq!(middle.links[11], gap);
        assert_eq!(middle.links[7], Link { url: Some("/?page=10".into()), label: "10".into(), page: Some(10), active: true });
        assert_eq!(middle.links[0].page, Some(9));
        assert_eq!(middle.links[14].page, Some(11));
    }

    /// The framework JSON, and the JSON of the Roc `Paginator(a)`: these values plus `data`.
    /// The Roc type writes `"page": null` on a gap entry, where the framework has no key.
    fn both_json(total: u64, per_page: u64, current_page: u64, items: Vec<Value>) -> (Value, Value) {
        let framework = serde_json::to_value(Paginator::new(items.clone(), total, per_page, current_page)).unwrap();
        let mut roc = serde_json::to_value(page(total, per_page, current_page, items.len() as u64)).unwrap();
        roc["data"] = Value::Array(items);
        for link in roc["links"].as_array_mut().unwrap() {
            if link["label"] == "..." {
                assert_eq!(link.as_object_mut().unwrap().remove("page"), Some(Value::Null));
            }
        }
        (framework, roc)
    }

    #[test]
    fn the_values_match_the_framework_json() {
        let notes = |range: std::ops::RangeInclusive<u64>| range.map(|n| json!({ "title": format!("n{n}") })).collect();
        for (total, per_page, current_page, items) in [
            (20, 15, 1, notes(1..=15)),
            (20, 15, 2, notes(16..=20)),
            (20, 15, 3, vec![]),
            (0, 15, 1, vec![]),
            (200, 10, 10, notes(91..=100)),
            (14, 1, 1, notes(1..=1)),
            (3, 0, 2, notes(2..=2)),
        ] {
            let (framework, roc) = both_json(total, per_page, current_page, items);
            assert_eq!(roc, framework, "total {total}, per_page {per_page}, page {current_page}");
        }
    }
}
