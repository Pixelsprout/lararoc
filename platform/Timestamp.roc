import HostTime
import Row

## A point in time, as the host sends it.
Timestamp := { at : Row.Instant }.{
	now! : () => Timestamp
	now! = || Timestamp.{ at: HostTime.now!({}) }

	unix_seconds : Timestamp -> I64
	unix_seconds = |timestamp| timestamp.at.seconds

	nanos : Timestamp -> U32
	nanos = |timestamp| timestamp.at.nanos

	from_parts : I64, U32 -> Timestamp
	from_parts = |s, n| Timestamp.{ at: { seconds: s, nanos: n } }

	## The UTC text that `jiff` writes: no fraction for a whole second, else the fraction with no
	## trailing zero. Years 0 to 9999 only.
	to_rfc3339 : Timestamp -> Str
	to_rfc3339 = |timestamp| {
		seconds = timestamp.at.seconds
		days = seconds.div_floor_by(86400)
		of_day = seconds.mod_by(86400)
		# Howard Hinnant, civil_from_days.
		z = days + 719468
		era = z.div_floor_by(146097)
		doe = z - era * 146097
		yoe = (doe - doe.div_trunc_by(1460) + doe.div_trunc_by(36524) - doe.div_trunc_by(146096)).div_trunc_by(365)
		doy = doe - (365 * yoe + yoe.div_trunc_by(4) - yoe.div_trunc_by(100))
		mp = (5 * doy + 2).div_trunc_by(153)
		day = doy - (153 * mp + 2).div_trunc_by(5) + 1
		month = if mp < 10 {
			mp + 3
		} else {
			mp - 9
		}
		year = yoe + era * 400 + (
			if month <= 2 {
				1
			} else {
				0
			}
		)
		date = "${pad(year, 4)}-${pad(month, 2)}-${pad(day, 2)}"
		time = "${pad(of_day.div_trunc_by(3600), 2)}:${pad(of_day.mod_by(3600).div_trunc_by(60), 2)}:${pad(of_day.mod_by(60), 2)}"
		"${date}T${time}${fraction(timestamp.at.nanos)}Z"
	}

	pad : I64, U64 -> Str
	pad = |value, width| {
		text = value.to_str()
		length = text.count_utf8_bytes()
		if length >= width {
			text
		} else {
			"0".repeat(width - length).concat(text)
		}
	}

	fraction : U32 -> Str
	fraction = |n| {
		if n == 0 {
			""
		} else {
			var $digits = pad(n.to_i64(), 9)
			while $digits.ends_with("0") {
				$digits = $digits.drop_suffix("0")
			}
			".${$digits}"
		}
	}

	parser_for : fmt -> (state -> Try({ value : Timestamp, rest : state }, err))
		where [fmt.parse_timestamp : fmt, state -> Try({ value : Row.Instant, rest : state }, err)]
	parser_for = |fmt| {
		Fmt : fmt
		|state| {
			parsed = Fmt.parse_timestamp(fmt, state)?
			Ok({ value: Timestamp.{ at: parsed.value }, rest: parsed.rest })
		}
	}

	encoder_for : fmt -> (Timestamp, state -> Try(state, err))
		where [fmt.encode_timestamp : Row.Instant, state -> Try(state, err)]
	encoder_for = |_fmt| {
		Fmt : fmt
		|self, state| Fmt.encode_timestamp(self.at, state)
	}
}

expect Timestamp.from_parts(0, 0).to_rfc3339() == "1970-01-01T00:00:00Z"
expect Timestamp.from_parts(1796437962, 123456000).to_rfc3339() == "2026-12-05T02:32:42.123456Z"
expect Timestamp.from_parts(951782400, 1).to_rfc3339() == "2000-02-29T00:00:00.000000001Z"
expect Timestamp.from_parts(-1, 500000000).to_rfc3339() == "1969-12-31T23:59:59.5Z"
