import Laravel

## The result of `Factory.count`. It is a separate module because a nested type
## cannot repeat the name `create!`.
FactoryMany(model) := { one! : () => Try(model, Laravel.Error), n : U64 }.{
	create! : FactoryMany(model) => Try(List(model), Laravel.Error)
	create! = |many| {
		var $models = []
		var $made = 0
		while $made < many.n {
			$models = $models.append((many.one!)()?)
			$made = $made + 1
		}
		Ok($models)
	}
}
