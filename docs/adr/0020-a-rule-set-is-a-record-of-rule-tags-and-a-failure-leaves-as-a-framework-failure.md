# A rule set is a record of rule tags, and a failure leaves as a framework failure

The notes app validates a note form, the register form, and the login form. The platform adds `request.validate!(rules)`. The rule set is a record keyed by field name, and each field holds a list of tags from the closed union `Rule`: `{ title: [Required, String, Max(255)], body: [Nullable, String] }`. The host maps each tag to one `laravel-rust` constructor and runs `Rules::validate` on the request input, after `TrimStrings` and `ConvertEmptyStringsToNull`. A failure returns the `laravel-rust` `InvalidInput` as `Framework(failure)`, so the framework renders the redirect back with errors and old input, or the 422 JSON. A pass decodes the validated input into the record that the app annotates. We chose a record of tags because it reads like the Laravel rules array. We chose `Framework(failure)` because the framework renderer then gives every Laravel response with no Roc code and no new `Error` tag.

## Considered options

- **A list of builders, `[Rule.field("title", [..])]`.** It can name a dotted path. Rejected: it reads less like Laravel, and a nested record can carry the same paths.
- **A new `Error` tag `Invalid(Errors)` that an app can match.** Rejected: it breaks each exhaustive match (ADR 0002), and the host must rebuild the `InvalidInput` from it.
- **Rules implied by the record type**, as the hidden `laravel-rust` `__implied_by_type` does. `Str` would imply `Required, String`. Rejected: the rules are then hidden from a Laravel reader.
- **The Rust names `MaxLength` and `MaxValue`.** Rejected: fidelity rule 3 keeps the Laravel name `max`. The host picks the length or the value meaning from the other rules of the field, as Laravel does.
- **All of the about 80 `laravel-rust` rules now.** Rejected: no app proves them. An app does not match on `Rule`, so a new tag breaks nothing.
- **The raw body input.** Rejected: `""` then passes `Required`, and an empty `body` stores `""` and not `null`.

## Consequences

- The first `Rule` union is `Required`, `Nullable`, `String`, `Email`, `Max(U64)`, `Min(U64)`, `Confirmed`, and `Unique(Str, Str)`. `Nullable` is a tag, and the host maps it to `Rules::nullable(field)`.
- `Unique(table, column)` runs `unique_in` on the default connection. The host takes the value kind from the JSON value. `ignore` does not exist yet.
- The decode reads only the fields that have rules, as Laravel `validated()` does. A record field with no rule fails as `Framework(failure)` with a message that names the field. Roc cannot compare the names of two records at compile time.
- The app cannot read the errors or the old input. The `errors` prop holds the first message of each field. Custom messages, labels, and named error bags do not exist yet.
- `Request.input` reads the same transformed input. A field that became `null` reads as `Err(NotFound)`.
- ADR 0025 later renames this call to `request.validate_with!(rules)`. `request.validate!()` then reads the rules from an input type.
- ADR 0028 adds the app rule, a pure function in the rule set that Roc runs.
- The record shape allows nested fields later: a nested record of rules encodes as a nested object, and the host flattens it to dotted paths. The host must first keep nested JSON input. A rule for each item of a list, such as Laravel `items.*.name`, needs its own design.
