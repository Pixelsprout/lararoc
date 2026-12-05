## A scheduled run of an app or framework command. `schedule:run` starts the executable again
## for each due command. The host applies each method with the same name of the framework task.
Schedule := { command : Str, frequencies : List(Frequency) }.{
	Frequency : { name : Str, args : List(Str) }

	command : Str -> Schedule
	command = |name| { command: name, frequencies: [] }

	describe : Schedule -> { command : Str, frequencies : List(Frequency) }
	describe = |item| { command: item.command, frequencies: item.frequencies }

	every_second : Schedule -> Schedule
	every_second = |item| add(item, "every_second", [])

	every_two_seconds : Schedule -> Schedule
	every_two_seconds = |item| add(item, "every_two_seconds", [])

	every_five_seconds : Schedule -> Schedule
	every_five_seconds = |item| add(item, "every_five_seconds", [])

	every_ten_seconds : Schedule -> Schedule
	every_ten_seconds = |item| add(item, "every_ten_seconds", [])

	every_fifteen_seconds : Schedule -> Schedule
	every_fifteen_seconds = |item| add(item, "every_fifteen_seconds", [])

	every_twenty_seconds : Schedule -> Schedule
	every_twenty_seconds = |item| add(item, "every_twenty_seconds", [])

	every_thirty_seconds : Schedule -> Schedule
	every_thirty_seconds = |item| add(item, "every_thirty_seconds", [])

	every_minute : Schedule -> Schedule
	every_minute = |item| add(item, "every_minute", [])

	every_two_minutes : Schedule -> Schedule
	every_two_minutes = |item| add(item, "every_two_minutes", [])

	every_three_minutes : Schedule -> Schedule
	every_three_minutes = |item| add(item, "every_three_minutes", [])

	every_four_minutes : Schedule -> Schedule
	every_four_minutes = |item| add(item, "every_four_minutes", [])

	every_five_minutes : Schedule -> Schedule
	every_five_minutes = |item| add(item, "every_five_minutes", [])

	every_ten_minutes : Schedule -> Schedule
	every_ten_minutes = |item| add(item, "every_ten_minutes", [])

	every_fifteen_minutes : Schedule -> Schedule
	every_fifteen_minutes = |item| add(item, "every_fifteen_minutes", [])

	every_thirty_minutes : Schedule -> Schedule
	every_thirty_minutes = |item| add(item, "every_thirty_minutes", [])

	hourly : Schedule -> Schedule
	hourly = |item| add(item, "hourly", [])

	every_two_hours : Schedule -> Schedule
	every_two_hours = |item| add(item, "every_two_hours", [])

	every_three_hours : Schedule -> Schedule
	every_three_hours = |item| add(item, "every_three_hours", [])

	every_four_hours : Schedule -> Schedule
	every_four_hours = |item| add(item, "every_four_hours", [])

	every_six_hours : Schedule -> Schedule
	every_six_hours = |item| add(item, "every_six_hours", [])

	daily : Schedule -> Schedule
	daily = |item| add(item, "daily", [])

	weekdays : Schedule -> Schedule
	weekdays = |item| add(item, "weekdays", [])

	weekends : Schedule -> Schedule
	weekends = |item| add(item, "weekends", [])

	mondays : Schedule -> Schedule
	mondays = |item| add(item, "mondays", [])

	tuesdays : Schedule -> Schedule
	tuesdays = |item| add(item, "tuesdays", [])

	wednesdays : Schedule -> Schedule
	wednesdays = |item| add(item, "wednesdays", [])

	thursdays : Schedule -> Schedule
	thursdays = |item| add(item, "thursdays", [])

	fridays : Schedule -> Schedule
	fridays = |item| add(item, "fridays", [])

	saturdays : Schedule -> Schedule
	saturdays = |item| add(item, "saturdays", [])

	sundays : Schedule -> Schedule
	sundays = |item| add(item, "sundays", [])

	weekly : Schedule -> Schedule
	weekly = |item| add(item, "weekly", [])

	monthly : Schedule -> Schedule
	monthly = |item| add(item, "monthly", [])

	quarterly : Schedule -> Schedule
	quarterly = |item| add(item, "quarterly", [])

	yearly : Schedule -> Schedule
	yearly = |item| add(item, "yearly", [])

	## The minute past each hour, 0 to 59.
	hourly_at : Schedule, U8 -> Schedule
	hourly_at = |item, minute| add(item, "hourly_at", [minute.to_str()])

	## A time such as "13:00".
	daily_at : Schedule, Str -> Schedule
	daily_at = |item, time| add(item, "daily_at", [time])

	## A time such as "13:00", which replaces the hour and minute of an earlier method.
	at : Schedule, Str -> Schedule
	at = |item, time| add(item, "at", [time])

	twice_daily : Schedule, U8, U8 -> Schedule
	twice_daily = |item, first, second| add(item, "twice_daily", [first.to_str(), second.to_str()])

	twice_daily_at : Schedule, U8, U8, U8 -> Schedule
	twice_daily_at = |item, first, second, minute| add(item, "twice_daily_at", [first.to_str(), second.to_str(), minute.to_str()])

	monthly_on : Schedule, U8, Str -> Schedule
	monthly_on = |item, day, time| add(item, "monthly_on", [day.to_str(), time])

	## Five fields, such as "* * * * *". An invalid expression stops the start.
	cron : Schedule, Str -> Schedule
	cron = |item, expression| add(item, "cron", [expression])
}

add : Schedule, Str, List(Str) -> Schedule
add = |item, name, args| { ..item, frequencies: item.frequencies.append({ name, args }) }

expect Schedule.describe(Schedule.command("inspire").hourly()) == { command: "inspire", frequencies: [{ name: "hourly", args: [] }] }
expect Schedule.describe(Schedule.command("x").daily_at("13:00").twice_daily(1, 13)) == { command: "x", frequencies: [{ name: "daily_at", args: ["13:00"] }, { name: "twice_daily", args: ["1", "13"] }] }
