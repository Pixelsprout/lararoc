//! `Request.validate!`. The rule set of `Rule.encode` becomes a `laravel-rust` `Rules`, which runs
//! on the transformed input of the request. Plain Rust values only; no Roc type.

use laravel::validation::{DatabaseRules, Field, Rule, RuleError, Rules, ValidationRule};
use serde::Deserialize;
use serde_json::{Map, Value};

use crate::database::Cell;

#[derive(Deserialize)]
struct FieldRules {
    field: String,
    rules: Vec<String>,
}

/// The fields of the rule set that have a value in the input, in the order of the rule set. A
/// failed rule gives the `InvalidInput`, so the framework renders the redirect back or the 422.
pub async fn validate(rule_set: &str, input: &Map<String, Value>) -> laravel::Result<Vec<(String, Cell)>> {
    let fields: Vec<FieldRules> =
        serde_json::from_str(rule_set).map_err(|error| laravel::Error::msg(format!("the rule set is not JSON: {error}")))?;
    let mut rules = Rules::new();
    for FieldRules { field, rules: texts } in &fields {
        let mut list = Vec::with_capacity(texts.len());
        for text in texts {
            let (name, argument) = text.split_once(':').unwrap_or((text.as_str(), ""));
            match name {
                "required" => list.push(Rule::required()),
                "string" => list.push(Rule::string()),
                "email" => list.push(Rule::email()),
                "confirmed" => list.push(Rule::confirmed()),
                "nullable" => rules = rules.nullable(field.clone()),
                "fail" => list.push(Rule::custom(Failed(argument.to_owned()))),
                // No numeric rule exists yet, so `max` and `min` measure a string.
                "max" => list.push(Rule::max_length(length(text, argument)?)),
                "min" => list.push(Rule::min_length(length(text, argument)?)),
                "unique" => {
                    let (table, column) = argument
                        .split_once(',')
                        .ok_or_else(|| laravel::Error::msg(format!("the rule {text} names no column")))?;
                    // `unique_in` decodes the value as the Rust type, so it follows the JSON value.
                    list.push(match input.get(field) {
                        Some(Value::Number(_)) => Rule::unique_in::<i64>(table, column).into(),
                        _ => Rule::unique_in::<String>(table, column).into(),
                    });
                }
                _ => return Err(laravel::Error::msg(format!("the platform sent an unknown rule {text}"))),
            }
        }
        rules = rules.field(field.clone(), list);
    }
    rules.validate(input).await?;
    let mut validated = Vec::with_capacity(fields.len());
    for FieldRules { field, .. } in fields {
        if let Some(value) = input.get(&field) {
            let cell = cell(&field, value)?;
            validated.push((field, cell));
        }
    }
    Ok(validated)
}

/// An app rule that failed in Roc. `reject` fills `:attribute`, as in a built-in message.
struct Failed(String);

impl ValidationRule for Failed {
    async fn validate(&self, field: &Field<'_>) -> Result<(), RuleError> {
        Err(field.reject(self.0.as_str()))
    }
}

fn length(text: &str, argument: &str) -> laravel::Result<usize> {
    argument.parse().map_err(|_| laravel::Error::msg(format!("the rule {text} has no whole number")))
}

fn cell(field: &str, value: &Value) -> laravel::Result<Cell> {
    Ok(match value {
        Value::Null => Cell::Null,
        Value::Bool(flag) => Cell::Boolean(*flag),
        Value::String(text) => Cell::Text(text.clone()),
        Value::Number(number) => match number.as_i64() {
            Some(integer) => Cell::BigInteger(integer),
            None => Cell::Double(number.as_f64().unwrap_or(f64::NAN)),
        },
        Value::Array(_) | Value::Object(_) => {
            return Err(laravel::Error::msg(format!("validate! can't read the field {field}: it holds a list or an object")));
        }
    })
}

#[cfg(test)]
mod tests {
    use laravel::validation::InvalidInput;
    use serde_json::{Value, json};

    /// The messages of `title` when `validate` fails. Messages need an application scope.
    fn title_errors(rule_set: &str, input: Value) -> Vec<String> {
        let Value::Object(input) = input else { panic!("the input is not an object") };
        let dir = crate::test_support::TempDir::new("validation");
        let application = laravel::Application::configure().for_testing(dir.path()).create();
        let failed = crate::test_support::runtime()
            .block_on(application.scope(async || Ok::<_, laravel::Error>(super::validate(rule_set, &input).await.unwrap_err())))
            .unwrap();
        failed.downcast_ref::<InvalidInput>().expect("an InvalidInput").errors()["title"].clone()
    }

    #[test]
    fn a_failed_app_rule_follows_a_failed_max_and_names_the_field() {
        let rule_set = r#"[{"field":"title","rules":["required","max:3","fail:The :attribute must not be all capitals."]}]"#;
        assert_eq!(
            title_errors(rule_set, json!({ "title": "ABCD" })),
            ["The title field must not be greater than 3 characters.", "The title must not be all capitals."],
        );
    }
}
