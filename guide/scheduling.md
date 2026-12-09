# Task Scheduling

- [Introduction](#introduction)
- [Defining Schedules](#defining-schedules)
    - [Schedule Frequency Options](#schedule-frequency-options)
    - [Combining Frequencies](#combining-frequencies)
    - [Unknown Commands](#unknown-commands)
- [Running the Scheduler](#running-the-scheduler)
    - [Listing Scheduled Commands](#listing-scheduled-commands)

<a name="introduction"></a>
## Introduction

The schedule is the list in `main.roc` that says which commands run automatically, and how often. Each item names one [command](console.md), either an app command or a framework command, and one or more frequencies. The [host](installation.md#meet-lararoc) gives each item to the framework scheduler, so the frequency methods follow the framework's names and rules.

On the server, one cron entry [runs the scheduler](#running-the-scheduler) every minute, and the scheduler runs each command that is due.

<a name="defining-schedules"></a>
## Defining Schedules

List each item in the `schedule` field of the Application. `Schedule.command` accepts the command name, and a frequency method follows it:

```roc
import pf.Schedule

application : Application
application = Application.{
	# ...
	commands: [Inspire.command],
	schedule: [Schedule.command("inspire").hourly()],
}
```

The schedule is pure data: it holds the command name, not the command value, so a schedule item can name a framework command too. The scheduler commands, such as `schedule:run`, are the exception: if a schedule item names one, the host refuses to run any command.

<a name="schedule-frequency-options"></a>
### Schedule Frequency Options

These methods accept no arguments:

| Method | Description |
| --- | --- |
| `.every_second()` | Run the command every second. |
| `.every_two_seconds()` | Run the command every two seconds. |
| `.every_five_seconds()` | Run the command every five seconds. |
| `.every_ten_seconds()` | Run the command every ten seconds. |
| `.every_fifteen_seconds()` | Run the command every fifteen seconds. |
| `.every_twenty_seconds()` | Run the command every twenty seconds. |
| `.every_thirty_seconds()` | Run the command every thirty seconds. |
| `.every_minute()` | Run the command every minute. |
| `.every_two_minutes()` | Run the command every two minutes. |
| `.every_three_minutes()` | Run the command every three minutes. |
| `.every_four_minutes()` | Run the command every four minutes. |
| `.every_five_minutes()` | Run the command every five minutes. |
| `.every_ten_minutes()` | Run the command every ten minutes. |
| `.every_fifteen_minutes()` | Run the command every fifteen minutes. |
| `.every_thirty_minutes()` | Run the command every thirty minutes. |
| `.hourly()` | Run the command every hour. |
| `.every_two_hours()` | Run the command every two hours. |
| `.every_three_hours()` | Run the command every three hours. |
| `.every_four_hours()` | Run the command every four hours. |
| `.every_six_hours()` | Run the command every six hours. |
| `.daily()` | Run the command every day at midnight. |
| `.weekly()` | Run the command every week. |
| `.monthly()` | Run the command every month. |
| `.quarterly()` | Run the command every quarter. |
| `.yearly()` | Run the command every year. |
| `.weekdays()` | Limit the command to weekdays. |
| `.weekends()` | Limit the command to weekends. |
| `.mondays()` to `.sundays()` | Limit the command to one day of the week, such as `.fridays()`. |

These methods accept arguments:

| Method | Description |
| --- | --- |
| `.hourly_at(17)` | Run the command every hour at 17 minutes past the hour. The minute is a `U8` from 0 to 59. |
| `.daily_at("13:00")` | Run the command every day at 13:00. |
| `.at("13:00")` | Set the hour and the minute of an earlier method. |
| `.twice_daily(1, 13)` | Run the command every day at 1:00 and 13:00. |
| `.twice_daily_at(1, 13, 15)` | Run the command every day at 1:15 and 13:15. |
| `.monthly_on(4, "15:00")` | Run the command on the 4th of every month at 15:00. |
| `.cron("* * * * *")` | Run the command on a cron expression with five fields. |

All times are UTC, because the framework doesn't use an application timezone.

If a cron expression or an `HH:MM` time is invalid, the application stops as soon as you run a command.

`weekly_on`, `days`, `quarterly_on`, `yearly_on`, `twice_monthly`, `last_day_of_month`, and `days_of_month` aren't supported yet, so use `.cron` for those schedules.

<a name="combining-frequencies"></a>
### Combining Frequencies

Chain methods to combine them. The host applies them in the order of the chain:

```roc
schedule: [
	Schedule.command("reports:send").weekdays().daily_at("08:00"),
	Schedule.command("reports:prune").mondays().at("02:30"),
]
```

`.at` changes only the hour and the minute, so `reports:prune` still runs only on Mondays, at 02:30.

<a name="unknown-commands"></a>
### Unknown Commands

The host checks the schedule before it runs any command. If a schedule item names a command that does not exist, the host stops with an error, so a misspelled name shows up the next time you run a command instead of when the schedule is due.

<a name="running-the-scheduler"></a>
## Running the Scheduler

`schedule:run` runs each command that is due now, and it runs each one in a new process: it starts the application executable again with the command name. That process reads the same `Application`, so it finds the same commands.

On a server, build the executable and add one cron entry that runs `schedule:run` every minute:

```shell
roc build main.roc --output=app
```

```shell
* * * * * cd /path-to-your-project && ./app schedule:run >> /dev/null 2>&1
```

To try the schedule on your own computer, run `schedule:run` by hand:

```shell
roc main.roc schedule:run
```

<a name="listing-scheduled-commands"></a>
### Listing Scheduled Commands

`schedule:list` shows each scheduled command with its cron expression:

```shell
roc main.roc schedule:list
```
