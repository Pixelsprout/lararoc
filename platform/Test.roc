import HostTest
import Laravel
import Problems
import Reply
import TestResponse

## A feature test: a name and a body that the host command `test` runs.
Test := { name : Str, env : List({ name : Str, value : Str }), run! : {} => Try({}, Laravel.Error) }.{
	new : Str, ({} => Try({}, Laravel.Error)) -> Test
	new = |text, body!| Test.{ name: text, env: [], run!: body! }

	## Sets an environment variable of the application of this test, over `.env.testing`.
	with_env : Test, Str, Str -> Test
	with_env = |test, key, text| { ..test, env: test.env.append({ name: key, value: text }) }

	env : Test -> List({ name : Str, value : Str })
	env = |test| test.env

	name : Test -> Str
	name = |test| test.name

	run! : Test => Try({}, Laravel.Error)
	run! = |test| (test.run!)({})

	## Sends a GET request through the application of the test, with no socket.
	get! : Str => TestResponse
	get! = |path| TestResponse.from_host(HostTest.get!(path))

	## A GET request with headers, a body, or the cookies of an earlier response. `send!` sends it.
	request : Str -> Call
	request = |path| Call.{ path, method: "GET", headers: [], cookies_from: [], body: NoBody, from: [], follow_redirects: Bool.False, acting_as: [] }

	post : Str -> Call
	post = |path| Test.request(path).method("POST")

	put : Str -> Call
	put = |path| Test.request(path).method("PUT")

	delete : Str -> Call
	delete = |path| Test.request(path).method("DELETE")

	## A request that `send!` sends. The last `body`, `bytes`, `form`, or `json` call sets the body.
	Call := {
		path : Str,
		method : Str,
		headers : List({ name : Str, value : Str }),
		cookies_from : List(U64),
		body : [NoBody, Bytes(List(U8)), Raw(Str), Form(Str), Json(Str)],
		from : List(Str),
		follow_redirects : Bool,
		acting_as : List(I64),
	}.{
		## Such as `POST`. The default is `GET`.
		method : Call, Str -> Call
		method = |call, text| { ..call, method: text }

		header : Call, Str, Str -> Call
		header = |call, key, value| { ..call, headers: call.headers.append({ name: key, value }) }

		## Sends the token in an `Authorization: Bearer` header, as Laravel `withToken` does.
		with_token : Call, Str -> Call
		with_token = |call, token| call.header("Authorization", "Bearer ${token}")

		## Set the media type with `header`. The bytes travel separately from the JSON request metadata.
		bytes : Call, List(U8) -> Call
		bytes = |call, data| { ..call, body: Bytes(data) }

		## Sends the text as the body. Set its `content-type` with `header`.
		body : Call, Str -> Call
		body = |call, text| { ..call, body: Raw(text) }

		## Sends the record as `application/x-www-form-urlencoded`. A nested value fails the request.
		form : Call, a -> Call where [a.Json.Encodable([])]
		form = |call, record| { ..call, body: Form(Json.to_str(record)) }

		## Sends the record as JSON, and sets `Accept: application/json`.
		json : Call, a -> Call where [a.Json.Encodable([])]
		json = |call, record| { ..call, body: Json(Json.to_str(record)) }

		## Sends the request from the page, in the `Referer` header. A redirect back returns there.
		from : Call, Str -> Call
		from = |call, page| { ..call, from: [page] }

		## Follows each redirect, and returns the response of the last request.
		follow_redirects : Call -> Call
		follow_redirects = |call| { ..call, follow_redirects: Bool.True }

		## Carries the session cookie of `response`, so the request continues its session.
		with_cookies_from : Call, TestResponse -> Call
		with_cookies_from = |call, response| { ..call, cookies_from: [response.id()] }

		## Sends the request as the user, as laravel-rust `acting_as` does. The host loads the
		## user row by its id, so the session holds no login. An id with no row fails the request.
		acting_as : Call, { id : I64, ..others } -> Call
		acting_as = |call, user| { ..call, acting_as: [user.id] }

		send! : Call => TestResponse
		send! = |call| {
			(body_kind, body_text, data) = match call.body {
				NoBody => ("", "", [])
				Bytes(buffer) => ("bytes", "", buffer)
				Raw(text) => ("raw", text, [])
				Form(text) => ("form", text, [])
				Json(text) => ("json", text, [])
			}
			TestResponse.from_host(HostTest.send!(Json.to_str({
				path: call.path,
				method: call.method,
				headers: call.headers,
				cookies_from: call.cookies_from,
				body_kind,
				body: body_text,
				from: call.from,
				follow_redirects: call.follow_redirects,
				acting_as: call.acting_as,
			}), data))
		}
	}

	## Records a failure when no row of the table has these column values. `Null` matches SQL NULL.
	assert_database_has! : Str, columns => {} where [columns.Json.Encodable([])]
	assert_database_has! = |table, columns| HostTest.assert_database!(table, Has(Json.to_str(columns)))

	## Records a failure when a row of the table has these column values.
	assert_database_missing! : Str, columns => {} where [columns.Json.Encodable([])]
	assert_database_missing! = |table, columns| HostTest.assert_database!(table, Missing(Json.to_str(columns)))

	assert_database_count! : Str, U64 => {}
	assert_database_count! = |table, count| HostTest.assert_database!(table, Count(count))

	## Counts each database query from this call to the end of the test, and records a failure
	## when the count differs, as Laravel `expectsDatabaseQueryCount` does.
	expects_database_query_count! : U64 => {}
	expects_database_query_count! = |count| HostTest.expects_database_query_count!(count)

	## Moves the clock of the application forward and stops it there until the test ends.
	## `Timestamp.now!` and the timestamps of a create read this clock.
	travel! : [Seconds(U64), Minutes(U64), Hours(U64), Days(U64)] => {}
	travel! = |amount| HostTest.travel!(match amount {
		Seconds(n) => n
		Minutes(n) => n * 60
		Hours(n) => n * 3600
		Days(n) => n * 86400
	})

	run_for_host! : List(Test), U64 => Reply
	run_for_host! = |tests, index| match tests.get(index) {
		Ok(test) => Reply.from_try(test.run!())
		Err(_) => Reply.no_item("test")
	}

	## The test rules of the Application check.
	problems : List(Test) -> List(Str)
	problems = |tests| Problems.names(Problems.labelled(tests.map(|test| test.name), "test"))
}

pass! : {} => Try({}, Laravel.Error)
pass! = |{}| Ok({})

expect Test.problems([Test.new("a", pass!), Test.new("b", pass!)]) == []
expect Test.problems([Test.new("a", pass!), Test.new("", pass!)]) == ["test 2 has an empty name"]
expect Test.problems([Test.new("a", pass!), Test.new("a", pass!)]) == ["test 1 and test 2 both have the name \"a\""]
