//! The setup that host tests share.

use std::path::{Path, PathBuf};

/// A new, empty directory for one test application. It is removed on drop.
pub struct TempDir(PathBuf);

impl TempDir {
    pub fn new(name: &str) -> Self {
        let dir = std::env::temp_dir().join(format!("roc-host-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        Self(dir)
    }

    pub fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

pub fn runtime() -> tokio::runtime::Runtime {
    tokio::runtime::Builder::new_multi_thread().enable_all().build().unwrap()
}

/// The time of the application clock in `with_notes`.
pub const NOW_SECONDS: i64 = 1_900_000_000;

/// Runs `body` in an application on a new sqlite file with four notes.
pub fn with_notes(name: &str, body: impl AsyncFnOnce() -> laravel::Result<()>) {
    use laravel::db::{self, Values};

    let dir = TempDir::new(&format!("query-{name}"));
    let url = format!("sqlite://{}?mode=rwc", dir.path().join("database.sqlite").display());
    let application = laravel::Application::configure()
        .for_testing(dir.path())
        .with_envs([("DB_CONNECTION", "sqlite"), ("DATABASE_URL", url.as_str())])
        .create();
    application.travel_to(laravel::time::Timestamp::from_second(NOW_SECONDS).unwrap());
    runtime()
        .block_on(application.scope(async || {
            db::query!("CREATE TABLE notes (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, votes INTEGER NOT NULL, body TEXT, updated_at DATETIME)")
                .statement()
                .await?;
            for (title, votes, body) in [("a", 1, Some("x")), ("b", 2, None), ("c", 3, Some("y")), ("d", 4, None)] {
                let values = Values::new().set("title", title).set("votes", votes as i64).set("body", body);
                db::table("notes").insert_get_id(values, "id").await?;
            }
            body().await
        }))
        .unwrap();
}
