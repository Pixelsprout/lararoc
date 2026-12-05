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
}
