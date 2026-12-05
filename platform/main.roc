platform ""
	requires {
		application : Application
	}
	exposes [
		Application,
		Auth,
		Cache,
		Channel,
		Config,
		DB,
		Event,
		Factory,
		FactoryMany,
		Fake,
		Hash,
		Inertia,
		Laravel,
		Log,
		Migration,
		Model,
		Nullable,
		PasswordHash,
		Queue,
		Redirect,
		RememberToken,
		Request,
		Response,
		Route,
		Schema,
		Table,
		Test,
		TestResponse,
		Timestamp,
		Url,
	]
	packages {}
	provides {
		"roc_authorize": authorize_for_host!,
		"roc_config": config_for_host!,
		"roc_describe": describe_for_host,
		"roc_handle": handle_for_host!,
		"roc_listen": listen_for_host!,
		"roc_run_test": run_test_for_host!,
		"roc_seed": seed_for_host!,
	}
	hosted {
		"roc_config_app": HostConfig.app!,
		"roc_config_env": HostConfig.env!,
		"roc_db_begin": HostDb.begin!,
		"roc_db_commit": HostDb.commit!,
		"roc_db_create": HostDb.create!,
		"roc_db_first": HostDb.first!,
		"roc_db_rollback": HostDb.rollback!,
		"roc_event_dispatch": HostEvent.dispatch!,
		"roc_fake_email": HostFake.email!,
		"roc_fake_name": HostFake.name!,
		"roc_fake_unique_email": HostFake.unique_email!,
		"roc_hash_make": HostHash.make!,
		"roc_laravel_version": HostLaravel.version!,
		"roc_log": HostLog.write!,
		"roc_test_assert": HostTest.assert!,
		"roc_test_get": HostTest.get!,
		"roc_time_now": HostTime.now!,
		"roc_url_route": HostUrl.route!,
		"roc_url_to": HostUrl.to!,
	}
	targets: {
		inputs_dir: "targets/",
		arm64mac: { inputs: ["libhost.a", app] },
	}

import Application
import Auth
import Cache
import Channel
import Check
import Config
import DB
import Describe
import Event
import Factory
import FactoryMany
import Fake
import Hash
import HostConfig
import HostDb
import HostEvent
import HostFake
import HostHash
import HostLaravel
import HostLog
import HostTest
import HostTime
import HostUrl
import Inertia
import Laravel
import Log
import Migration
import Model
import Nullable
import PasswordHash
import Queue
import Redirect
import RememberToken
import Reply
import Request
import Response
import Route
import Schema
import Table
import Test
import TestResponse
import Timestamp
import Url

# `roc check` evaluates this constant, so a broken rule fails the check of the app. The host
# calls `roc_describe` first, so a built app stops at start with the same message.
application_check : Str
application_check = match Check.message(application) {
	Ok({}) => Describe.describe(application)
	Err(message) => crash message
}

describe_for_host : {} -> Str
describe_for_host = |{}| application_check

## group: 0 web, 1 api
handle_for_host! : U8, U64, Request => Reply
handle_for_host! = |group, index, request| {
	routes = if group == 0 {
		application.routing.web
	} else {
		application.routing.api
	}
	Route.run_for_host!(routes, index, request)
}

run_test_for_host! : U64 => Reply
run_test_for_host! = |index| Test.run_for_host!(application.tests, index)

seed_for_host! : {} => Reply
seed_for_host! = |{}| Reply.from_try((application.seeder)({}))

listen_for_host! : U64, Str => Reply
listen_for_host! = |index, payload| Event.run_for_host!(application.events, index, payload)

authorize_for_host! : U64, Request => Reply
authorize_for_host! = |index, request| Channel.run_for_host!(application.routing.channels, index, request)

config_for_host! : {} => Str
config_for_host! = |{}| Config.sections_for_host!(application.config.cors, application.config.database)
