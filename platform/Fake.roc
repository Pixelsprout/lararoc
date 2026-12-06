import HostFake

## Fake values for a factory definition. The host draws each value.
Fake := [].{
	name! : () => Str
	name! = || HostFake.name!({})

	email! : () => Str
	email! = || HostFake.email!({})

	## The host does not return the same address two times in one process.
	unique_email! : () => Str
	unique_email! = || HostFake.unique_email!({})

	## Lorem words that end with a full stop: 4 to 10 words, as the framework `Faker::sentence`.
	sentence! : () => Str
	sentence! = || HostFake.sentence!({})

	## Lorem sentences on separate lines: 3 to 6 sentences, as the framework `Faker::paragraph`.
	paragraph! : () => Str
	paragraph! = || HostFake.paragraph!({})
}
