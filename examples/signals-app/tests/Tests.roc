import pf.Config
import pf.Test
import ../BoardWire as BoardWire

Tests := [].{
	all : List(Test)
	all = [
		Test.new(
			"navigation and version negotiation",
			|_| {
				_ = Test.get!("/").assert_ok!().assert_see!("bridge.mjs")
				_ = Test.get!("/board").assert_status!(409)
				_ = Test.request("/board").header("X-Roc-Signals", "old").send!().assert_status!(409)
				Ok({})
			},
		),
		Test.new("the board rejects invalid and cross-site writes", |_| {
			_ = Test.post("/board").header("X-Roc-Signals", "kanban-v1").bytes([]).send!().assert_status!(415)
			_ = write.header("Sec-Fetch-Site", "cross-site").bytes([]).send!().assert_status!(403).assert_header!("X-CSRF-Error", "token-mismatch")
			_ = write.bytes(BoardWire.encode_board({ cards: BoardWire.initial.cards.concat(BoardWire.initial.cards) })).send!().assert_status!(422)
			_ = write.bytes([255]).send!().assert_status!(422)
			_ = write.bytes(List.repeat(0.U8, 2049)).send!().assert_status!(413)
			Ok({})
		}),
		Test.new("only the session that saved the cards sees the new snapshot", |_| {
			loaded = read.send!()
				.assert_ok!()
				.assert_header!("Content-Type", "application/cbor")
				.assert_header!("Cache-Control", "private, no-store")
				.assert_header!("X-Roc-Signals", "kanban-v1")
				.assert_bytes!(BoardWire.encode_board(BoardWire.initial))
			data = BoardWire.encode_board({ cards: [
				{ title: "Added", column: "done", place: 1, flags: 2 },
				{ title: "First", column: "done", place: 0, flags: 0 },
			] })
			saved = write.with_cookies_from(loaded).bytes(data).send!()
				.assert_ok!()
				.assert_header!("Content-Type", "application/cbor")
				.assert_header!("X-Board-Revision", "1")
				.assert_bytes!(BoardWire.encode_summary({ total: 2, done: 2, flags: 1 }))
			_ = read.with_cookies_from(saved).send!().assert_bytes!(data)
			_ = write.with_cookies_from(saved).bytes(data).send!().assert_status!(409)
			_ = read.send!().assert_bytes!(BoardWire.encode_board(BoardWire.initial))
			Ok({})
		}),
		Test.new(
			"public assets stay in the Signals directory",
			|_| {
				_ = Test.get!("/signals/linked.mjs").assert_status!(404)
				_ = Test.get!("/signals/main.roc").assert_status!(404)
				_ = Test.get!("/signals/%2E%2E%2Fmain.roc").assert_status!(404)
				if Config.get!(|env| env.bool_or("SIGNALS_BUILT", Bool.False)) {
					_ = Test.get!("/signals/fonts/ibm-plex-sans-400.woff2").assert_ok!().assert_header!("Content-Type", "font/woff2")
					_ = Test.get!("/signals/bridge.mjs").assert_ok!().assert_header!("Content-Type", "text/javascript").assert_header!("Cache-Control", "no-store")
					_ = Test.get!("/signals/board.wasm").assert_ok!().assert_header!("Content-Type", "application/wasm")
				}
				Ok({})
			},
		),
	].map(|test| test.with_env("DB_CONNECTION", "sqlite").with_env("SESSION_DRIVER", "cookie"))
}

read : Test.Call
read = Test.request("/board").header("X-Roc-Signals", "kanban-v1")

write : Test.Call
write = read.method("POST").header("Content-Type", "application/cbor").header("X-Board-Revision", "0")
