# Database: Seeding

- [Introduction](#introduction)
- [Writing Seeders](#writing-seeders)
    - [Using Model Factories](#using-model-factories)
    - [Calling Additional Seeders](#calling-additional-seeders)
- [Running Seeders](#running-seeders)
- [The Seeding Transaction](#the-seeding-transaction)

<a name="introduction"></a>
## Introduction

The seeder is the one function in the application that fills the database with rows. Laravel has a tree of seeder classes under `DatabaseSeeder`. A lararoc application has one seeder function, and the `Application` names it in its `seeder` field.

<a name="writing-seeders"></a>
## Writing Seeders

The seeder is a function with this type:

```roc
run! : {} => Try({}, Laravel.Error)
```

A new application keeps its seeder in `database/seeders/DatabaseSeeder.roc`. This seeder is from the notes app, which also has a `Note` model:

```roc
import pf.Laravel
import ../../models/Note as Note
import ../../models/User as User

DatabaseSeeder := [].{
	## One user, test@example.com with the password "password", who owns 30 notes.
	run! : {} => Try({}, Laravel.Error)
	run! = |{}| {
		user = User.factory().state(|fields| { ..fields, name: "Test User", email: "test@example.com" }).create!()?
		_ = Note.factory_for(user).count(30).create!()?
		Ok({})
	}
}
```

`main.roc` gives the function to the `seeder` field:

```roc
import database/seeders/DatabaseSeeder

application : Application
application = Application.{
	seeder: DatabaseSeeder.run!,
	# ...
}
```

If the `Application` has no `seeder` field, the seeder writes no row and returns `Ok({})`.

<a name="using-model-factories"></a>
### Using Model Factories

A seeder usually makes its rows with [factories](factories.md). It can also call a model verb, such as `create!`, directly:

```roc
_ = Note.create!({ user_id: user.id, title: "Welcome", body: Null })?
```

<a name="calling-additional-seeders"></a>
### Calling Additional Seeders

A second seeder is a plain Roc function that `run!` calls:

```roc
run! = |{}| {
	users!({})?
	notes!({})?
	Ok({})
}
```

There is no `$this->call()` registry. `db:seed` knows one seeder, named `database`, so `db:seed database` runs the same seeder as `db:seed`. Any other name fails.

<a name="running-seeders"></a>
## Running Seeders

Three commands run the seeder:

```shell
roc main.roc db:seed
roc main.roc migrate --seed
roc main.roc migrate:fresh --seed
```

`migrate --seed` and `migrate:fresh --seed` run the seeder after the [migrations](migrations.md#running-migrations).

<a name="the-seeding-transaction"></a>
## The Seeding Transaction

The seeder runs inside one transaction. Each write of the seeder joins it.

If `run!` returns `Ok({})`, the framework commits the rows. If `run!` returns an `Err`, the framework rolls back every row that the seeder wrote, and the command exits with code 1:

```roc
run! = |{}| {
	_users = User.factory().count(2).create!()?
	Err(Abort(500))
}
```

This seeder writes two users and then returns an `Err`, so the database keeps no user.
