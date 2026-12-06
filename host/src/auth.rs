//! The host-written user type and provider behind `auth: Auth.session(User.auth)`. The table name
//! comes from Roc at start; the columns are fixed by convention.

use std::sync::{Arc, OnceLock};

use laravel::auth::{Authenticatable, UserProvider};
use laravel::container::Container;
use laravel::db::{self, AnyRow, Values, col};

use laravel::hash::PasswordHash;

pub const COLUMNS: [&str; 4] = ["id", "email", "password", "remember_token"];

static TABLE: OnceLock<String> = OnceLock::new();

/// The start check: the Roc model must have every convention column.
pub fn install(table: String, columns: &[String]) -> Result<(), String> {
    let missing: Vec<&str> = COLUMNS.into_iter().filter(|name| !columns.iter().any(|c| c == name)).collect();
    if !missing.is_empty() {
        return Err(format!(
            "the session guard needs the columns {} on the model of table `{table}`; it has no {}",
            COLUMNS.join(", "),
            missing.join(", ")
        ));
    }
    TABLE.set(table).map_err(|_| "the guard is installed twice".to_string())
}

#[derive(Clone, Debug)]
pub struct RocUser {
    pub id: i64,
    // The spec keeps the field so that a later auth effect can read the user.
    #[allow(dead_code)]
    pub email: String,
    password: PasswordHash,
    remember_token: Option<String>,
}

impl Authenticatable for RocUser {
    type Id = i64;
    const LOGIN_FIELD: &'static str = "email";

    fn auth_id(&self) -> i64 {
        self.id
    }

    fn auth_password(&self) -> Option<&PasswordHash> {
        Some(&self.password)
    }

    fn remember_token(&self) -> Option<&str> {
        self.remember_token.as_deref()
    }
}

/// The guard user with this id, for `acting_as` in a feature test.
pub async fn find(id: i64) -> laravel::Result<Option<RocUser>> {
    let table = TABLE.get().cloned().ok_or_else(|| laravel::Error::msg("the app has no session guard"))?;
    RocUsers { table }.find(&id).await
}

pub struct RocUsers {
    table: String,
}

impl RocUsers {
    fn read(row: &AnyRow) -> laravel::Result<RocUser> {
        Ok(RocUser {
            id: row.try_get("id")?,
            email: row.try_get("email")?,
            password: PasswordHash::from(row.try_get::<String>("password")?),
            remember_token: row.try_get("remember_token")?,
        })
    }

    fn query(&self) -> db::Builder<()> {
        let columns: Vec<String> = COLUMNS.iter().map(|name| (*name).to_owned()).collect();
        db::table(self.table.clone()).select(columns)
    }

    async fn one(query: db::Builder<()>) -> laravel::Result<Option<RocUser>> {
        let row = query.into_query().select_one().await?;
        row.as_ref().map(Self::read).transpose()
    }

    async fn set(&self, user: &RocUser, column: &str, value: String) -> laravel::Result<()> {
        db::table(self.table.clone()).filter(col("id").eq(user.id)).update(Values::new().set(column, value)).await?;
        Ok(())
    }
}

impl UserProvider for RocUsers {
    type User = RocUser;

    async fn find(&self, id: &i64) -> laravel::Result<Option<RocUser>> {
        tracing::debug!(id, "RocUsers::find");
        Self::one(self.query().filter(col("id").eq(*id))).await
    }

    async fn find_for_login(&self, login: &str) -> laravel::Result<Option<RocUser>> {
        tracing::debug!(login, "RocUsers::find_for_login");
        Self::one(self.query().filter(col(RocUser::LOGIN_FIELD).eq(login.to_owned()))).await
    }

    async fn update_password(&self, user: &RocUser, password: &PasswordHash) -> laravel::Result<()> {
        self.set(user, "password", password.as_str().to_owned()).await
    }

    async fn update_remember_token(&self, user: &RocUser, token: &str) -> laravel::Result<()> {
        self.set(user, "remember_token", token.to_owned()).await
    }

    fn __resolve(_: Container) -> impl Future<Output = laravel::Result<Arc<Self>>> + Send {
        let table = TABLE.get().cloned().unwrap_or_default();
        std::future::ready(Ok(Arc::new(Self { table })))
    }
}
