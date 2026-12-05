import pf.DB
import pf.Event
import pf.Laravel
import pf.Test
import ../events/Ordered as Ordered
import ../events/Refused as Refused
import ../models/User as User

Events := [].{
	dispatch_runs_the_listeners_in_order : Test
	dispatch_runs_the_listeners_in_order = Test.new("dispatch runs the listeners in order", |{}| {
		Event.dispatch!(Ordered.{ label: "a" })?
		expect_email!(1, "first-a@example.com")?
		expect_email!(2, "second-a@example.com")
	})

	an_err_stops_the_later_listeners_and_is_the_result : Test
	an_err_stops_the_later_listeners_and_is_the_result = Test.new("an err stops the later listeners and is the result", |{}| {
		match Event.dispatch!(Refused.{ reason: "no-stock" }) {
			Err(Abort(422)) => expect_no_row!(1)
			_ => fail("the dispatch did not return Abort(422)")
		}
	})

	a_listener_joins_the_transaction_of_its_dispatcher : Test
	a_listener_joins_the_transaction_of_its_dispatcher = Test.new("a listener joins the transaction of its dispatcher", |{}| {
		result = DB.transaction!(|| {
			Event.dispatch!(Ordered.{ label: "tx" })?
			expect_email!(1, "first-tx@example.com")?
			Err(Abort(409))
		})
		match result {
			Err(Abort(409)) => expect_no_row!(1)
			_ => fail("the transaction did not return Abort(409)")
		}
	})

	expect_email! : I64, Str => Try({}, Laravel.Error)
	expect_email! = |id, email| match User.find!(id)? {
		Ok(user) if user.email == email => Ok({})
		Ok(user) => fail("row ${id.to_str()} has ${user.email}, not ${email}")
		Err(NotFound) => fail("row ${id.to_str()} is absent")
	}

	expect_no_row! : I64 => Try({}, Laravel.Error)
	expect_no_row! = |id| match User.find!(id)? {
		Err(NotFound) => Ok({})
		Ok(user) => fail("row ${id.to_str()} has ${user.email}")
	}

	fail : Str -> Try({}, Laravel.Error)
	fail = |message| Err(Framework(Laravel.Failure.from_message(message)))
}
