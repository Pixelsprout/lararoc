import HostLog

## The fields are a plain record. The host maps each call to `tracing`.
Log := [].{
	debug! : Str, f => {} where [f.Json.Encodable([])]
	debug! = |message, fields| HostLog.write!(0, message, Json.to_str(fields))

	info! : Str, f => {} where [f.Json.Encodable([])]
	info! = |message, fields| HostLog.write!(1, message, Json.to_str(fields))

	warn! : Str, f => {} where [f.Json.Encodable([])]
	warn! = |message, fields| HostLog.write!(2, message, Json.to_str(fields))

	error! : Str, f => {} where [f.Json.Encodable([])]
	error! = |message, fields| HostLog.write!(3, message, Json.to_str(fields))
}
