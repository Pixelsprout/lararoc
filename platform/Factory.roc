import FactoryMany
import Laravel

## A factory joins a definition to the create verb of a model.
Factory(model, fields) := {
	definition! : () => Try(fields, Laravel.Error),
	insert! : fields => Try(model, Laravel.Error),
	states : List(fields -> fields),
}.{
	new : (() => Try(fields, Laravel.Error)), (fields => Try(model, Laravel.Error)) -> Factory(model, fields)
	new = |definition!, insert!| Factory.{ definition!, insert!, states: [] }

	state : Factory(model, fields), (fields -> fields) -> Factory(model, fields)
	state = |factory, change| Factory.{
		definition!: factory.definition!,
		insert!: factory.insert!,
		states: factory.states.append(change),
	}

	count : Factory(model, fields), U64 -> FactoryMany(model)
	count = |factory, n| FactoryMany.{ one!: || factory.create!(), n }

	create! : Factory(model, fields) => Try(model, Laravel.Error)
	create! = |factory| {
		var $fields = (factory.definition!)()?
		for change in factory.states {
			$fields = change($fields)
		}
		(factory.insert!)($fields)
	}
}
