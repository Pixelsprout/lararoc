app [application] { cbor: "https://github.com/lukewilliamboswell/roc-cbor/releases/download/0.6.3/J3xX4n61WoMZKK3tdWTnZBdKaVbi8SvXvmtC5i3qDAER.tar.zst", pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Config
import pf.Laravel
import pf.Middleware
import pf.Request
import pf.Response
import pf.RocSignals
import pf.Route
import pf.Session
import tests/Tests
import http/middleware/HandleRocSignalsRequests
import BoardWire

application : Application
application = Application.{
	config: Application.Sections.{ database: |env| Config.Database.from_env(env).add_connection("sqlite", Config.Connection.new("sqlite::memory:")) },
	routing: Application.Routing.{ web: [Route.get("/", page!), Route.get("/board", board!), Route.post("/board", board!)].concat(RocSignals.assets) },
	middleware: Application.Groups.{ web: [Middleware.append(HandleRocSignalsRequests.middleware)] },
	tests: Tests.all,
}

page! : Request => Try(RocSignals.Page, Laravel.Error)
page! = |_| Ok(RocSignals.render(HandleRocSignalsRequests.version))

board! : Request => Try(Response, Laravel.Error)
board! = |request| {
	saved : Try({ board : BoardWire.Board, revision : U64 }, [NotFound])
	saved = Session.get!("snapshot")
	current = saved ?? { board: BoardWire.initial, revision: 0 }
	if request.method() == "GET" {
		return Ok(Response.bytes(BoardWire.encode_board(current.board), "application/cbor").header("X-Board-Revision", current.revision.to_str()))
	}
	if request.header("Content-Type") != Ok("application/cbor") {
		return Ok(Response.json({ error: "Expected application/cbor" }).status(415))
	}
	if request.header("X-Board-Revision") != Ok(current.revision.to_str()) {
		return Ok(Response.json({ error: "Board changed. Reload the page." }).status(409))
	}
	data = request.bytes!()?
	if data.len() > 2048 {
		return Ok(Response.json({ error: "Snapshot too large" }).status(413))
	}
	board = BoardWire.decode_board(data) ?? return Ok(Response.json({ error: "Invalid board" }).status(422))
	if !valid(board) {
		return Ok(Response.json({ error: "Invalid card or position, or session limit exceeded" }).status(422))
	}
	revision = current.revision + 1
	Session.put!("snapshot", { board, revision })?
	totals = { total: board.cards.len(), done: board.cards.count_if(|card| card.column == "done"), flags: board.cards.count_if(|card| card.flags > 0) }
	Ok(Response.bytes(BoardWire.encode_summary(totals), "application/cbor").header("X-Board-Revision", revision.to_str()))
}

valid : BoardWire.Board -> Bool
valid = |board| {
	cards = board.cards
	if cards.len() > 12 or Json.to_str(board).count_utf8_bytes() > 1000 {
		return Bool.False
	}
	cards.all(
		|item| {
			!item.title.trim().is_empty() and item.title.count_utf8_bytes() <= 80
				and ["backlog", "progress", "review", "done"].contains(item.column)
				and item.flags <= 1000000
				and cards.count_if(|other| other.title == item.title) == 1
				and item.place < cards.count_if(|other| other.column == item.column)
				and cards.count_if(|other| other.column == item.column and other.place == item.place) == 1
		},
	)
}

expect valid(BoardWire.initial)
expect !valid({ cards: BoardWire.initial.cards.concat(BoardWire.initial.cards) })

expect {
	cards = [0.U64, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].map(|place| { title: place.to_str(), column: "done", place, flags: 1000000.U64 })
	board = { cards: cards }
	valid(board) and BoardWire.decode_board(BoardWire.encode_board(board)) == Ok(board)
}
