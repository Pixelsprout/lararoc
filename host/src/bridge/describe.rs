//! The description of the Application, which `platform/Describe.roc` writes as JSON text.
//! A field that an older platform does not write takes its default.

use serde::Deserialize;

use crate::roc_platform_abi as abi;

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct AppDescription {
    pub web: Vec<RouteDescription>,
    pub api: Vec<RouteDescription>,
    pub guard: GuardDescription,
    pub listeners: Vec<String>,
    pub migrations: Vec<crate::migrations::MigrationDescription>,
    pub channels: Vec<String>,
    /// Empty for no health check.
    pub health: String,
    pub commands: Vec<crate::commands::CommandDescription>,
    pub schedule: Vec<crate::commands::ScheduleDescription>,
    pub tests: Vec<TestDescription>,
    pub middleware: GroupsDescription,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct GroupsDescription {
    pub global: Vec<MiddlewareDescription>,
    pub web: Vec<MiddlewareDescription>,
    pub api: Vec<MiddlewareDescription>,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct MiddlewareDescription {
    /// `app` or `inertia`.
    pub kind: String,
    /// Empty when the framework error views render errors.
    pub error_page: String,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct RouteDescription {
    pub method: String,
    pub uri: String,
    /// Empty for a route with no name.
    pub name: String,
    /// The `Middleware.BuiltIn` names that the route excludes.
    pub without: Vec<String>,
    /// The `Middleware.RouteBuiltIn` names that the route adds, in order.
    pub middleware: Vec<String>,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct TestDescription {
    pub name: String,
    pub env: Vec<EnvDescription>,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct EnvDescription {
    pub name: String,
    pub value: String,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct GuardDescription {
    pub enabled: bool,
    pub table: String,
    pub columns: Vec<GuardColumnDescription>,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct GuardColumnDescription {
    pub name: String,
    /// The name of a `Row.Kind` tag.
    pub kind: String,
}

pub fn describe() -> AppDescription {
    let text = unsafe { abi::roc_describe_owned() };
    serde_json::from_str(text.as_str()).unwrap_or_else(|error| panic!("the platform wrote a description the host cannot read: {error}"))
}
