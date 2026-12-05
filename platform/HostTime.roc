import Row

## Hosted effects. An app imports the subsystem modules, not this one.
HostTime := [].{
	now! : {} => Row.Instant
}
