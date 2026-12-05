app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Test
import pf.TestResponse

## A test that asserts on a response that the host never gave. The command `test` must fail it.
application : Application
application = Application.{
	tests: [
		Test.new("an assertion on an unknown response", |{}| {
			_ = TestResponse.from_host(999).assert_ok!()
			Ok({})
		}),
	],
}
