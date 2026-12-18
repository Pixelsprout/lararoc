import HostRequest
import Input
import Laravel
import Model
import Row
import Rule

## An immutable snapshot of the request that the host builds before the call.
## The host sends header names in lower case.
Request := {
	method : Str,
	path : Str,
	headers : List(Field),
	params : List(Field),
	input : List(Field),
}.{
	Field : { name : Str, value : Str }

	## Read the current body before next.run!. Laravel streams multipart uploads separately (415).
	bytes! : Request => Try(List(U8), Laravel.Error)
	bytes! = |_request| HostRequest.bytes!({}).map_err(|handle| Framework(Laravel.Failure.from_host(handle)))

	method : Request -> Str
	method = |request| request.method

	path : Request -> Str
	path = |request| request.path

	## Header names match in any case.
	header : Request, Str -> Try(Str, [NotFound])
	header = |request, name| find(request.headers, name.with_ascii_lowercased())

	## The token of an `Authorization: Bearer <token>` header, as Laravel `bearerToken` reads it.
	## The scheme matches in any case.
	bearer_token : Request -> Try(Str, [NotFound])
	bearer_token = |request| {
		parts = request.header("Authorization")?.split_first(" ")?
		token = parts.after.trim_start()
		if parts.before.caseless_ascii_equals("bearer") and !token.is_empty() Ok(token) else Err(NotFound)
	}

	## A parameter of the matched route.
	route : Request, Str -> Try(Str, [NotFound])
	route = |request, name| find(request.params, name)

	## A value of a form or JSON object body, else of the query string, as Laravel `input` reads it
	## after `TrimStrings` and `ConvertEmptyStringsToNull`. A value that became empty is `Err(NotFound)`.
	input : Request, Str -> Try(Str, [NotFound])
	input = |request, name| find(request.input, name)

	## Route model binding: the model whose `id` is the route parameter `name`. The request finds
	## each model once: a second call for the same parameter and model type runs no query, until a
	## write to the model's table.
	model! : Request, Str => Try(a, Laravel.Error)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	model! = |request, name| match request.route(name) {
		Ok(text) => match I64.from_str(text) {
			Ok(id) => match Model.bound!(name, id)? {
				Ok(model) => Ok(model)
				Err(NotFound) => Err(Abort(404))
			}
			Err(_) => Err(Abort(404))
		}
		Err(NotFound) => Err(message("can't find a model: the route has no `${name}` parameter"))
	}

	## Validates the input with the rules of the annotated input type, and reads the validated
	## fields into it. The type's `authorize!` runs first, so a deny never shows validation errors.
	validate! : Request => Try(form, Laravel.Error)
		where [
			form.rules : () -> rules,
			form.authorize! : Request => Try({}, Laravel.Error),
			rules.encoder_for : Rule.Format -> Rule.Encoder(rules),
			form.parser_for : Input.Format -> Input.Parser(form),
		]
	validate! = |request| {
		Form : form
		Form.authorize!(request)?
		request.validate_with!(Form.rules())
	}

	## Validates the input with a record of rule lists, such as `{ title: [Required, Max(255)] }`,
	## and reads the validated fields into the annotated record. A failure is the framework's
	## `InvalidInput`, which renders as a redirect back with errors and old input, or a 422 JSON.
	validate_with! : Request, rules => Try(form, Laravel.Error)
		where [
			rules.encoder_for : Rule.Format -> Rule.Encoder(rules),
			form.parser_for : Input.Format -> Input.Parser(form),
		]
	validate_with! = |request, rules| {
		Form : form
		rule_set = Rule.encode(rules, |name| request.input(name)).map_err(|text| message("can't validate: ${text}"))?
		fields = HostRequest.validate!(rule_set.text).map_err(|handle| Framework(Laravel.Failure.from_host(handle)))?
		Input.read(Form.parser_for(Input.Format.Fields), rule_set.fields, fields).map_err(|error| message(Input.describe(error)))
	}
}

message : Str -> Laravel.Error
message = |text| Framework(Laravel.Failure.from_message(text))

find : List(Request.Field), Str -> Try(Str, [NotFound])
find = |fields, name| match fields.find_first(|field| field.name == name) {
	Ok(field) => Ok(field.value)
	Err(_) => Err(NotFound)
}

sample : Request
sample = {
	method: "GET",
	path: "/users/5",
	headers: [{ name: "x-proof", value: "yes" }],
	params: [{ name: "id", value: "5" }],
	input: [{ name: "page", value: "2" }],
}

expect sample.header("X-Proof") == Ok("yes")
expect sample.header("x-other") == Err(NotFound)
expect sample.route("id") == Ok("5")
expect sample.route("page") == Err(NotFound)
expect sample.input("page") == Ok("2")
