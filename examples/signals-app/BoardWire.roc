import cbor.Cbor

BoardWire := [].{
	Card : { title : Str, column : Str, place : U64, flags : U64 }
	Board : { cards : List(BoardWire.Card) }
	Summary : { total : U64, done : U64, flags : U64 }

	initial : BoardWire.Board
	initial = {
		cards: [
			{ title: "Draft onboarding copy", column: "backlog", place: 0, flags: 0 },
			{ title: "Design login screen", column: "backlog", place: 1, flags: 0 },
			{ title: "Ship search filters", column: "progress", place: 0, flags: 0 },
			{ title: "Audit billing events", column: "review", place: 0, flags: 0 },
			{ title: "Rotate API keys", column: "done", place: 0, flags: 0 },
		],
	}

	encode_board : BoardWire.Board -> List(U8)
	encode_board = |value| Cbor.encode(value)

	decode_board : List(U8) -> Try(BoardWire.Board, [InvalidCbor(U64), MissingRequiredField(Str)])
	decode_board = |bytes| Cbor.parse(bytes)

	encode_summary : BoardWire.Summary -> List(U8)
	encode_summary = |value| Cbor.encode(value)

	decode_summary : List(U8) -> Try(BoardWire.Summary, [InvalidCbor(U64), MissingRequiredField(Str)])
	decode_summary = |bytes| Cbor.parse(bytes)
}

expect {
	large : BoardWire.Summary
	large = { total: 9007199254740993, done: 0, flags: 0 }
	BoardWire.decode_summary(BoardWire.encode_summary(large)) == Ok(large)
}
