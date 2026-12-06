//! Fake values from the `fake` crate, the crate that the framework `Faker` uses. The
//! framework `Faker` has no public constructor. The command `test` seeds the generator from the
//! test name, so each run of a test gives the same values.

use std::collections::HashSet;
use std::sync::{Mutex, PoisonError};

use fake::Fake;
use fake::faker::internet::en::SafeEmail;
use fake::faker::lorem::en::{Paragraph, Sentence};
use fake::faker::name::en::Name;
use rand::SeedableRng;
use rand::rngs::StdRng;

struct Generator {
    given: HashSet<String>,
    seeded: Option<StdRng>,
}

static GENERATOR: Mutex<Option<Generator>> = Mutex::new(None);

fn with<T>(call: impl FnOnce(&mut Generator) -> T) -> T {
    let mut generator = GENERATOR.lock().unwrap_or_else(PoisonError::into_inner);
    call(generator.get_or_insert_with(|| Generator { given: HashSet::new(), seeded: None }))
}

/// FNV-1a, so the seed does not change with the Rust version.
fn seed_of(name: &str) -> u64 {
    name.bytes().fold(0xcbf2_9ce4_8422_2325, |hash, byte| (hash ^ u64::from(byte)).wrapping_mul(0x0100_0000_01b3))
}

/// Starts a test: a generator seeded from the name, and no unique value given yet.
pub fn seed(name: &str) {
    with(|generator| {
        generator.given.clear();
        generator.seeded = Some(StdRng::seed_from_u64(seed_of(name)));
    });
}

pub fn unseed() {
    with(|generator| {
        generator.given.clear();
        generator.seeded = None;
    });
}

fn draw(generator: &mut Generator, faker: impl Fn(&mut StdRng) -> String, unseeded: impl Fn() -> String) -> String {
    let value = match &mut generator.seeded {
        Some(rng) => faker(rng),
        None => unseeded(),
    };
    crate::testing::trace("Fake", &value);
    value
}

pub fn name() -> String {
    with(|generator| draw(generator, |rng| Name().fake_with_rng(rng), || Name().fake()))
}

pub fn email() -> String {
    with(|generator| draw(generator, |rng| SafeEmail().fake_with_rng(rng), || SafeEmail().fake()))
}

/// The ranges of the framework `Faker::sentence` and `Faker::paragraph`.
pub fn sentence() -> String {
    with(|generator| draw(generator, |rng| Sentence(4..11).fake_with_rng(rng), || Sentence(4..11).fake()))
}

pub fn paragraph() -> String {
    with(|generator| draw(generator, |rng| Paragraph(3..7).fake_with_rng(rng), || Paragraph(3..7).fake()))
}

pub fn unique_email() -> String {
    with(|generator| {
        for _ in 0..10 {
            let address = draw(generator, |rng| SafeEmail().fake_with_rng(rng), || SafeEmail().fake());
            if generator.given.insert(address.clone()) {
                return address;
            }
        }
        let address = format!("{}.{}", generator.given.len(), SafeEmail().fake::<String>());
        generator.given.insert(address.clone());
        address
    })
}
