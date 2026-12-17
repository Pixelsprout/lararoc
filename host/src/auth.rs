//! The host-written user type and provider behind `auth: Auth.session(User.auth)`, and the guard
//! effects of `platform/Auth.roc`. The table and the columns come from Roc at start. The guard
//! keeps the whole row, so `Auth.user!` decodes the model with no second query.

use std::sync::{Arc, OnceLock};

use laravel::auth::{Access, Auth, Authenticatable, Authenticated, RequestGuard, UserProvider};
use laravel::axum::extract::FromRequestParts;
use laravel::axum::http::request::Parts;
use laravel::container::Container;
use laravel::db::{self, Row, Values, col};
use laravel::hash::{Password, PasswordHash};
use laravel::http::Request;

use crate::bridge::{self, Reply};
use crate::context::{self, Context};
use crate::database::{self, Cell, Column, Kind};

/// The columns that the guard itself reads. Every other column belongs to the app's model.
pub const COLUMNS: [&str; 4] = ["id", "email", "password", "remember_token"];

struct Guard {
    table: String,
    columns: Vec<Column>,
}

static GUARD: OnceLock<Guard> = OnceLock::new();

/// The start check: the Roc model must have every convention column, and each kind must be known.
pub fn install(table: String, columns: &[(String, String)]) -> Result<(), String> {
    let missing: Vec<&str> = COLUMNS.into_iter().filter(|name| !columns.iter().any(|(c, _)| c == name)).collect();
    if !missing.is_empty() {
        return Err(format!(
            "the session guard needs the columns {} on the model of table `{table}`; it has no {}",
            COLUMNS.join(", "),
            missing.join(", ")
        ));
    }
    let columns = columns
        .iter()
        .map(|(name, kind)| Ok((name.clone(), kind_of(kind).ok_or_else(|| format!("the guard column {name} has the unknown kind {kind}"))?)))
        .collect::<Result<Vec<Column>, String>>()?;
    GUARD.set(Guard { table, columns }).map_err(|_| "the guard is installed twice".to_string())
}

fn kind_of(name: &str) -> Option<Kind> {
    Some(match name {
        "BigInteger" => Kind::BigInteger,
        "Text" => Kind::Text,
        "Boolean" => Kind::Boolean,
        "Double" => Kind::Double,
        "Timestamp" => Kind::Timestamp,
        _ => return None,
    })
}

fn guard() -> laravel::Result<&'static Guard> {
    GUARD.get().ok_or_else(|| laravel::Error::msg("the app has no session guard: set `auth: Auth.session(User.auth)`"))
}

#[derive(Clone, Debug)]
pub struct RocUser {
    pub id: i64,
    password: PasswordHash,
    remember_token: Option<String>,
    row: Arc<Vec<Cell>>,
}

impl RocUser {
    fn cell(&self, name: &str) -> Option<Cell> {
        let at = GUARD.get()?.columns.iter().position(|(column, _)| column == name)?;
        self.row.get(at).cloned()
    }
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

/// The guard user with this id, for `acting_as` in a feature test and for `Auth.login!`.
pub async fn find(id: i64) -> laravel::Result<Option<RocUser>> {
    RocUsers { table: guard()?.table.clone() }.find(&id).await
}

pub struct RocUsers {
    table: String,
}

impl RocUsers {
    fn read(row: &Row) -> laravel::Result<RocUser> {
        let columns = GUARD.get().map(|guard| guard.columns.as_slice()).unwrap_or_default();
        Ok(RocUser {
            id: row.try_get("id")?,
            password: PasswordHash::from(row.try_get::<String>("password")?),
            remember_token: row.try_get("remember_token")?,
            row: Arc::new(database::read(row, columns)?),
        })
    }

    fn query(&self) -> db::Builder<()> {
        let columns: Vec<String> = match GUARD.get() {
            Some(guard) => guard.columns.iter().map(|(name, _)| name.clone()).collect(),
            None => COLUMNS.iter().map(|name| (*name).to_owned()).collect(),
        };
        db::table(self.table.clone()).select(columns)
    }

    async fn one(query: db::Builder<()>) -> laravel::Result<Option<RocUser>> {
        let row = query.into_query().select_one().await?;
        row.as_ref().map(Self::read).transpose()
    }

    async fn set(&self, user: &RocUser, column: &str, value: String) -> laravel::Result<()> {
        let update = db::table(self.table.clone()).filter(col("id").eq(user.id)).update(Values::new().set(column, value));
        crate::bound::write(&self.table, update).await?;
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
        let table = GUARD.get().map(|guard| guard.table.clone()).unwrap_or_default();
        std::future::ready(Ok(Arc::new(Self { table })))
    }
}

/// The request guard behind `AuthenticateToken`. The app's token guard gives the user id, and the
/// host loads the guard row, so `Auth.id!` and `Auth.user!` read it as they read a session login.
pub struct RocTokens;

impl RequestGuard for RocTokens {
    type User = RocUser;

    async fn user(&self, request: &mut Request) -> laravel::Result<Option<RocUser>> {
        let snapshot = crate::routing::snapshot(request);
        // No request parts: an `Auth` effect inside the token guard would run this guard again.
        let context = Context::capture().with_session(request);
        let (reply, _) = context::enter_with(context, move || bridge::auth::guard(snapshot)).await?;
        match reply {
            // A token of a deleted user is a guest, as Laravel's token guard treats it.
            Reply::UserId(id) => find(id).await,
            Reply::Guest => Ok(None),
            other => Err(other.into_error()),
        }
    }
}

fn request_parts(effect: &str) -> laravel::Result<Parts> {
    context::request_parts().ok_or_else(|| laravel::Error::msg(format!("{effect} needs a request: call it in a route handler, a middleware, or share!")))
}

async fn request_auth(effect: &str) -> laravel::Result<Auth<RocUser>> {
    let mut parts = request_parts(effect)?;
    Auth::<RocUser>::from_request_parts(&mut parts, &()).await
}

pub async fn attempt(email: String, password: String) -> laravel::Result<()> {
    request_auth("Auth.attempt!").await?.attempt(&email, &Password::from(password)).await?;
    Ok(())
}

pub async fn login(id: i64) -> laravel::Result<()> {
    let auth = request_auth("Auth.login!").await?;
    let user = find(id).await?.ok_or_else(|| laravel::Error::msg(format!("Auth.login! found no user with the id {id}")))?;
    auth.login(&user).await
}

pub async fn logout() -> laravel::Result<()> {
    request_auth("Auth.logout!").await?.logout().await
}

/// A guest gets the error that `Authenticate` gives one.
pub async fn id() -> laravel::Result<i64> {
    // `laravel::auth` does not re-export `unauthenticated` (only `laravel-rust-http` does), and
    // this extractor returns it for a guest.
    let mut parts = request_parts("Auth.id!")?;
    Ok(Authenticated::<RocUser>::from_request_parts(&mut parts, &()).await?.id)
}

/// `Auth.authorize!` asks this first, so a guest gets the 403 before the guard table check.
pub async fn check() -> laravel::Result<bool> {
    request_auth("Auth.authorize!").await?.check().await
}

/// The cells of the kept row in the order of `columns`, or None for a guest.
pub async fn user(table: &str, columns: &[String]) -> laravel::Result<Option<Vec<Cell>>> {
    let guard = guard()?;
    if table != guard.table {
        return Err(laravel::Error::msg(format!(
            "Auth.user! reads a model of the table {table}, and the guard table is {}",
            guard.table
        )));
    }
    let Some(user) = request_auth("Auth.user!").await?.user().await? else {
        return Ok(None);
    };
    let cells = columns
        .iter()
        .map(|name| user.cell(name).ok_or_else(|| laravel::Error::msg(format!("the guard row has no column {name}"))))
        .collect::<laravel::Result<Vec<Cell>>>()?;
    Ok(Some(cells))
}

/// The error of a policy deny, which the framework renders as a 403 with the message.
pub fn deny() -> laravel::Error {
    match Access::deny("This action is unauthorized.").authorize() {
        Err(error) => error,
        Ok(()) => unreachable!("a deny always fails"),
    }
}
