import HostConsole

## The output of a running command, in the framework's console styles.
Console := [].{
	line! : Str => {}
	line! = |text| write!(0, "Console.line!", text)

	info! : Str => {}
	info! = |text| write!(1, "Console.info!", text)

	warn! : Str => {}
	warn! = |text| write!(2, "Console.warn!", text)

	error! : Str => {}
	error! = |text| write!(3, "Console.error!", text)
}

write! : U8, Str, Str => {}
write! = |level, caller, text| {
	if !HostConsole.write!(level, text) {
		crash "${caller} ran outside a command"
	}
	{}
}
