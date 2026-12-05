app [application] { pf: platform "../../../platform/main.roc" }

import pf.Application
import pf.Cache
import pf.Migration
import pf.Queue

application : Application
application = Application.{
	migrations: [
		Migration.new("0001_cache", Cache.tables),
		Migration.new("", Queue.tables),
		Migration.new("0001_cache", Queue.tables),
	],
}
