platform ""
	requires {
		application : Application
	}
	exposes [
		Application,
		Auth,
		Cache,
		Channel,
		Command,
		Config,
		Console,
		DB,
		Event,
		Factory,
		FactoryMany,
		Fake,
		Hash,
		Inertia,
		Inspiring,
		Laravel,
		Log,
		Middleware,
		Migration,
		Model,
		Next,
		Nullable,
		Paginator,
		PasswordHash,
		Query,
		Queue,
		Redirect,
		RememberToken,
		Request,
		Response,
		RocSignals,
		Route,
		Rule,
		Schedule,
		Schema,
		Session,
		Table,
		Test,
		TestResponse,
		Timestamp,
		Url,
	]
	packages {}
	provides {
		"roc_authorize": authorize_for_host!,
		"roc_command": command_for_host!,
		"roc_config": config_for_host!,
		"roc_describe": describe_for_host,
		"roc_guard": guard_for_host!,
		"roc_handle": handle_for_host!,
		"roc_listen": listen_for_host!,
		"roc_middleware": middleware_for_host!,
		"roc_run_test": run_test_for_host!,
		"roc_seed": seed_for_host!,
		"roc_share": share_for_host!,
	}
	hosted {
		"roc_auth_attempt": HostAuth.attempt!,
		"roc_auth_check": HostAuth.check!,
		"roc_auth_deny": HostAuth.deny!,
		"roc_auth_id": HostAuth.id!,
		"roc_auth_login": HostAuth.login!,
		"roc_auth_logout": HostAuth.logout!,
		"roc_auth_user": HostAuth.user!,
		"roc_config_app": HostConfig.app!,
		"roc_config_env": HostConfig.env!,
		"roc_console_quote": HostConsole.quote!,
		"roc_console_write": HostConsole.write!,
		"roc_db_begin": HostDb.begin!,
		"roc_db_commit": HostDb.commit!,
		"roc_db_create": HostDb.create!,
		"roc_db_current_page": HostDb.current_page!,
		"roc_db_delete": HostDb.delete!,
		"roc_db_first": HostDb.first!,
		"roc_db_page": HostDb.page!,
		"roc_db_query": HostDb.query!,
		"roc_db_rollback": HostDb.rollback!,
		"roc_db_update": HostDb.update!,
		"roc_db_update_row": HostDb.update_row!,
		"roc_event_dispatch": HostEvent.dispatch!,
		"roc_fake_email": HostFake.email!,
		"roc_fake_name": HostFake.name!,
		"roc_fake_paragraph": HostFake.paragraph!,
		"roc_fake_sentence": HostFake.sentence!,
		"roc_fake_unique_email": HostFake.unique_email!,
		"roc_hash_make": HostHash.make!,
		"roc_laravel_version": HostLaravel.version!,
		"roc_log": HostLog.write!,
		"roc_middleware_headers": HostMiddleware.headers!,
		"roc_middleware_next": HostMiddleware.next!,
		"roc_request_bytes": HostRequest.bytes!,
		"roc_request_model": HostRequest.model!,
		"roc_request_validate": HostRequest.validate!,
		"roc_session_get": HostSession.get!,
		"roc_session_has": HostSession.has!,
		"roc_session_write": HostSession.write!,
		"roc_test_assert": HostTest.assert!,
		"roc_test_assert_database": HostTest.assert_database!,
		"roc_test_expects_database_query_count": HostTest.expects_database_query_count!,
		"roc_test_get": HostTest.get!,
		"roc_test_send": HostTest.send!,
		"roc_test_travel": HostTest.travel!,
		"roc_time_now": HostTime.now!,
		"roc_url_route": HostUrl.route!,
		"roc_url_to": HostUrl.to!,
	}
	targets: {
		inputs_dir: "targets/",
		arm64mac: { inputs: ["libhost.a", app] },
		x64musl: { inputs: ["rcrt1.o", "libhost.a", "libunwind.a", app, "libc.a"] },
		arm64musl: { inputs: ["rcrt1.o", "libhost.a", "libunwind.a", app, "libc.a"] },
	}

import Application
import Auth
import Cache
import Channel
import Check
import Command
import Config
import Console
import DB
import Describe
import Event
import Factory
import FactoryMany
import Group
import Fake
import Hash
import HostAuth
import HostConfig
import HostConsole
import HostDb
import HostEvent
import HostFake
import HostHash
import HostLaravel
import HostLog
import HostMiddleware
import HostRequest
import HostSession
import HostTest
import HostTime
import HostUrl
import Inertia
import Inspiring
import Laravel
import Log
import Middleware
import Migration
import Model
import Next
import Nullable
import Paginator
import PasswordHash
import Operand
import Query
import Queue
import Redirect
import RememberToken
import Reply
import Request
import Response
import RocSignals
import Route
import Rule
import Schedule
import Schema
import Session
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

handle_for_host! : Group, U64, Request => Reply
handle_for_host! = |group, index, request| {
	routes = match group {
		Web => application.routing.web
		Api => application.routing.api
		Global => crash "the host sent a route of the global group"
	}
	Route.run_for_host!(routes, index, request)
}

guard_for_host! : Request => Reply
guard_for_host! = |request| Auth.run_token_for_host!(application.auth, request)

run_test_for_host! : U64 => Reply
run_test_for_host! = |index| Test.run_for_host!(application.tests, index)

seed_for_host! : {} => Reply
seed_for_host! = |{}| Reply.from_try((application.seeder)({}))

command_for_host! : U64 => Reply
command_for_host! = |index| Command.run_for_host!(application.commands, index)

listen_for_host! : U64, Str => Reply
listen_for_host! = |index, payload| Event.run_for_host!(application.events, index, payload)

authorize_for_host! : U64, Request => Reply
authorize_for_host! = |index, request| Channel.run_for_host!(application.routing.channels, index, request)

config_for_host! : {} => Str
config_for_host! = |{}| Config.sections_for_host!(application.config.cors, application.config.database)

middleware_for_host! : Group, U64, Request => Reply
middleware_for_host! = |group, index, request| Middleware.run_for_host!(operations(group), index, request)

share_for_host! : Group, U64, Request => Reply
share_for_host! = |group, index, request| Middleware.share_for_host!(operations(group), index, request)

operations : Group -> List(Middleware.Operation)
operations = |group| match group {
	Global => application.middleware.global
	Web => application.middleware.web
	Api => application.middleware.api
}
