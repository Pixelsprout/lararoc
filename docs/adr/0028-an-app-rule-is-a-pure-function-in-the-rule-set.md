---
status: proposed
---

# An app rule is a pure function in the rule set, and Roc runs it

The notes app needs a rule that no `Rule` tag states, such as "a title must not be all capitals". An app rule is a pure function in the rule set, as a Laravel closure rule: `{ title: [Required, String, Max(255), Rule.check(not_shouting)] }`. The function gets the value of its field as text and returns `Err` with the message, such as `Err("The :attribute must not be all capitals.")`. Roc runs each app rule in `validate!`, before it calls the host. The host gets only a failed app rule, in its place in the field's rules, and a `laravel-rust` custom rule rejects the field with the message. We chose the rule set because input types that share `rules` then share their app rules, and the handler calls nothing more. We chose to run the function in Roc because a Roc function cannot cross to the host. We chose to send the failure in its place because the framework then gives every message of a field in one response, in Laravel's order, and fills `:attribute`.

## Considered options

- **A `check` method on the input type that the handler calls after `validate!`, with `Laravel.invalid`.** The prototype tried it first. Rejected: the handler can forget the call. `UpdateNote` shares `rules = StoreNote.rules` but cannot share a `check` that takes `StoreNote`. A failed built-in rule also stops the check, so the user gets a second round of errors after a fix.
- **An `after` method on the input type that `validate!` calls**, as Laravel `FormRequest::after()`. It can compare two fields. Rejected for now: Roc has no optional methods (ADR 0025), so every input type must write it. No app needs a rule that compares two fields yet.
- **A tag that an app writes, `Check(not_shouting)`.** Rejected: it does not compile. The rule set encoder reads a plain tag by its name and payloads, and a function payload has no encoding. `Rule.check` returns a `Rule`, so a list with one app rule is a `List(Rule)`, and its plain tags still need no annotation.
- **Roc runs the app rules and merges its errors after the host fails.** Rejected: the messages of a field are then out of order, and `:attribute` stays in the text.
- **A new `Error` tag for the failure.** Rejected for the reasons of ADR 0020.

## Consequences

- An app rule reads the transformed input, after `TrimStrings` and `ConvertEmptyStringsToNull`. It does not run on a missing or empty field, as a Laravel closure rule. A number arrives as text.
- An app rule sees one field. `rules` takes no request, so it cannot compare two fields. A rule that compares fields needs its own design, such as the `after` method above.
- An app rule is pure, so it cannot query the database. `Unique` stays a built-in rule.
- The app writes the whole message. `:attribute` becomes the field name, as in a built-in message. Labels and translations do not exist yet (ADR 0020).
- `Laravel.invalid(field, message)` fails validation of one field from a handler, as Laravel `ValidationException::withMessages`. A handler uses it for a problem that it finds after its own effects. It returns `Framework(failure)`, so it adds no `Error` tag.
- The function name is open. `Rule.check` reads well, but `laravel-rust` names the same idea `Rule::custom`, and fidelity rule 3 prefers the framework's name.
