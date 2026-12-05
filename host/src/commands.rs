//! Roc commands: each one takes a slot of the command pool, whose `clap` definition reads the name
//! and the description from the table. The schedule replays the Roc schedule items.

use std::sync::OnceLock;

use laravel::console::{Command, Commands, Console, clap};
use laravel::foundation::ApplicationBuilder;
use laravel::schedule::{Schedule, Task};
use serde::Deserialize;

use crate::bridge::{self, Reply};
use crate::context::{self, Context};

// Keep equal to `Command.limit` in `platform/Command.roc`.
pub const POOL_SIZE: usize = 256;

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct CommandDescription {
    pub name: String,
    pub description: String,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct ScheduleDescription {
    pub command: String,
    pub frequencies: Vec<FrequencyDescription>,
}

#[derive(Clone, Default, Deserialize)]
#[serde(default)]
pub struct FrequencyDescription {
    pub name: String,
    pub args: Vec<String>,
}

// `clap` needs `&'static str` names. The command `test` configures one application per test from
// the same description, so the first one fills the table.
static TABLE: OnceLock<Vec<CommandDescription>> = OnceLock::new();

/// The command `test` is not a framework command, but the host takes it before the framework runs.
const HOST_COMMANDS: [&str; 1] = ["test"];

pub fn install(builder: ApplicationBuilder, list: Vec<CommandDescription>, schedule: Vec<ScheduleDescription>) -> ApplicationBuilder {
    let table = TABLE.get_or_init(|| list);
    assert!(table.len() <= POOL_SIZE, "{} commands, and the pool has {POOL_SIZE} slots", table.len());
    builder
        .with_commands(move |commands, _| {
            if let Err(message) = check_names(&framework_names(commands), table) {
                eprintln!("{message}");
                std::process::exit(1);
            }
            for add in &POOL[..table.len()] {
                add(commands);
            }
        })
        .with_schedule(move |tasks, _| replay(tasks, schedule))
}

/// `Commands` has no public list of its names. Its `Debug` form is the list of names.
fn framework_names(commands: &Commands) -> Vec<String> {
    let mut names: Vec<String> = serde_json::from_str(&format!("{commands:?}")).unwrap_or_default();
    names.extend(HOST_COMMANDS.iter().map(|name| (*name).to_owned()));
    names
}

/// The framework lets a later command replace one with the same name, so the host refuses it.
fn check_names(taken: &[String], table: &[CommandDescription]) -> Result<(), String> {
    let problems: Vec<String> = table
        .iter()
        .filter(|command| taken.contains(&command.name))
        .map(|command| format!("\n- the command \"{}\" has the name of a framework command", command.name))
        .collect();
    match problems.len() {
        0 => Ok(()),
        1 => Err(format!("The Application has 1 problem.{}", problems.concat())),
        count => Err(format!("The Application has {count} problems.{}", problems.concat())),
    }
}

struct RocCommand<const SLOT: usize>;

impl<const SLOT: usize> clap::CommandFactory for RocCommand<SLOT> {
    fn command() -> clap::Command {
        let description = &TABLE.get().expect("the host fills the table before configure")[SLOT];
        let command = clap::Command::new(description.name.as_str());
        if description.description.is_empty() { command } else { command.about(description.description.as_str()) }
    }

    fn command_for_update() -> clap::Command {
        Self::command()
    }
}

impl<const SLOT: usize> clap::FromArgMatches for RocCommand<SLOT> {
    fn from_arg_matches(_matches: &clap::ArgMatches) -> Result<Self, clap::Error> {
        Ok(Self)
    }

    fn update_from_arg_matches(&mut self, _matches: &clap::ArgMatches) -> Result<(), clap::Error> {
        Ok(())
    }
}

impl<const SLOT: usize> clap::Parser for RocCommand<SLOT> {}

impl<const SLOT: usize> Command for RocCommand<SLOT> {
    async fn handle(self, console: &mut Console) -> laravel::Result<u8> {
        run(SLOT, console)
    }
}

// Roc runs inline on the command's task, so the console effects can borrow `console`.
fn run(slot: usize, console: &mut Console) -> laravel::Result<u8> {
    let context = Context::capture();
    let reply = tokio::task::block_in_place(|| {
        bridge::console::with_console(console, || context::with(context, || bridge::console::command(slot as u64)))
    });
    match reply {
        Reply::Done => Ok(0),
        // An HTTP status is no exit code, and `abort(1)` is not a valid status.
        Reply::Abort(status) => Err(laravel::Error::msg(format!("the command stopped with Abort({status})"))),
        other => Err(other.into_error()),
    }
}

macro_rules! block {
    ($slots:ident, $high:literal, $($low:literal)*) => {
        $( $slots.push(|commands: &mut Commands| { commands.add::<RocCommand<{ $high * 32 + $low }>>(); }); )*
    };
}

macro_rules! pool {
    ($($high:literal)*) => {
        fn pool() -> Vec<fn(&mut Commands)> {
            let mut slots: Vec<fn(&mut Commands)> = Vec::with_capacity(POOL_SIZE);
            $( block!(slots, $high, 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31); )*
            slots
        }
    };
}

pool!(0 1 2 3 4 5 6 7);

static POOL: std::sync::LazyLock<Vec<fn(&mut Commands)>> = std::sync::LazyLock::new(pool);

fn replay(tasks: &mut Schedule, schedule: Vec<ScheduleDescription>) {
    for item in schedule {
        let task = tasks.command(item.command);
        for frequency in &item.frequencies {
            apply(task, frequency);
        }
    }
}

fn apply(task: &mut Task, frequency: &FrequencyDescription) {
    let text = |index: usize| frequency.args.get(index).map_or("", String::as_str);
    let number = |index: usize| text(index).parse::<u8>().expect("the platform writes a U8 as its digits");
    match frequency.name.as_str() {
        "every_second" => task.every_second(),
        "every_two_seconds" => task.every_two_seconds(),
        "every_five_seconds" => task.every_five_seconds(),
        "every_ten_seconds" => task.every_ten_seconds(),
        "every_fifteen_seconds" => task.every_fifteen_seconds(),
        "every_twenty_seconds" => task.every_twenty_seconds(),
        "every_thirty_seconds" => task.every_thirty_seconds(),
        "every_minute" => task.every_minute(),
        "every_two_minutes" => task.every_two_minutes(),
        "every_three_minutes" => task.every_three_minutes(),
        "every_four_minutes" => task.every_four_minutes(),
        "every_five_minutes" => task.every_five_minutes(),
        "every_ten_minutes" => task.every_ten_minutes(),
        "every_fifteen_minutes" => task.every_fifteen_minutes(),
        "every_thirty_minutes" => task.every_thirty_minutes(),
        "hourly" => task.hourly(),
        "every_two_hours" => task.every_two_hours(),
        "every_three_hours" => task.every_three_hours(),
        "every_four_hours" => task.every_four_hours(),
        "every_six_hours" => task.every_six_hours(),
        "daily" => task.daily(),
        "weekdays" => task.weekdays(),
        "weekends" => task.weekends(),
        "mondays" => task.mondays(),
        "tuesdays" => task.tuesdays(),
        "wednesdays" => task.wednesdays(),
        "thursdays" => task.thursdays(),
        "fridays" => task.fridays(),
        "saturdays" => task.saturdays(),
        "sundays" => task.sundays(),
        "weekly" => task.weekly(),
        "monthly" => task.monthly(),
        "quarterly" => task.quarterly(),
        "yearly" => task.yearly(),
        "hourly_at" => task.hourly_at(number(0)),
        "daily_at" => task.daily_at(text(0)),
        "at" => task.at(text(0)),
        "twice_daily" => task.twice_daily(number(0), number(1)),
        "twice_daily_at" => task.twice_daily_at(number(0), number(1), number(2)),
        "monthly_on" => task.monthly_on(number(0), text(1)),
        "cron" => task.cron(text(0)),
        other => unreachable!("Schedule.roc has no method {other}"),
    };
}
