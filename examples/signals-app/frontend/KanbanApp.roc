import pf.Engine exposing [Elem, Signal]
import pf.Html
import pf.Port
import pf.Wire
import BoardWire
import AppStore
import Board
import Kanban

KanbanApp := [].{

	view : {} -> Elem(Engine.StoreRoot(_))
	view = |{}| Engine.derive(Board.tally(board), |sizes| page(sizes))

	program : Engine.Program
	program = Engine.program_startup_store({ storage_keys: [], max_inflight: 32 }, Engine.entries({ fallback: Some("/") }, [{ path: "/", route: 0.U8 }]), |_| AppStore.store, |_| KanbanApp.view({})).with_ports(Port.registrations(ports))
}

board = { cards: AppStore.cells.cards, filter: AppStore.cells.filter, limit: AppStore.cells.limit, drag: AppStore.cells.drag }

page : Signal(ctx, Kanban.Tally) -> Elem(ctx)
	where [ctx.store : () -> Engine.Reach(ctx, _)]
page = |sizes| Html.div(
	"app-shell app-shell-wide",
	[
		Html.section(
			"Kanban Board",
			"app-header",
			[
				Html.h1("Kanban Board", "app-title"),
				Html.p("Drag a card by its handle to move it across columns or change its order. The arrow buttons do the same with a keyboard. Filter by title and watch the column counts and WIP limits.", "app-subtitle"),
			],
		),
		controls({}),
		Engine.watch(
			Engine.const({}),
			|_| [ports.load.ask({})],
			Engine.react(
				|_, answer| {
					bytes = answer ?? return []
					saved = BoardWire.decode_board(bytes.to_list()) ?? return []
					rows : Kanban.Listing
					rows = saved.cards.map(
						|item| {
							column = Kanban.all_columns.find_first(|c| Kanban.Column.slug(c) == item.column) ?? Kanban.Column.Backlog
							{ key: item.title, row: { column, place: item.place, flags: item.flags } }
						},
					)
					table = Engine.Table.from_list(rows) ?? return []
					[AppStore.cells.cards.set(table), AppStore.cells.ready.set(Bool.True)]
				},
			),
		),
		server_summary({}),
		Board.drag_status(board, sizes),
		summary(sizes),
		Html.div("grid gap-4 md:grid-cols-2 xl:grid-cols-4", Kanban.all_columns.map(|column| Board.lane(board, column, sizes))),
	],
)

controls : {} -> Elem(ctx)
	where [ctx.store : () -> Engine.Reach(ctx, _)]
controls = |{}| Engine.state(
	"",
	|draft| {
		cards = AppStore.cells.cards
		status = draft.signal().map2(cards.signal(), |text, table| Kanban.add_status(text, |title| table.contains(title)))
		full = cards.signal().map(|table| table.to_list().len() >= 12)
		too_long = draft.signal().map(|text| text.count_utf8_bytes() > 80)
		blocked = full.map2(too_long, |at_limit, long| at_limit or long)
		Html.section(
			"Board controls",
			"panel grid gap-4 p-5",
			[
				Html.div(
					"toolbar",
					[
						labelled_field(
							{ label: "Filter cards", look: "min-w-0 flex-1 basis-56" },
							Html.text_input(
								"Filter cards",
								"text",
								AppStore.cells.filter.signal(),
								[Engine.class("input"), Engine.attr("placeholder", "Search titles, e.g. billing")],
								Engine.handle(|text| [AppStore.cells.filter.set(text)]),
							),
						),
						labelled_field(
							{ label: "WIP limit", look: "w-28 shrink-0" },
							Html.number_input(
								"WIP limit",
								AppStore.cells.limit.signal(),
								[Engine.class("input"), Engine.attr("placeholder", "3"), Engine.attr("min", "0")],
								Engine.handle(|text| [AppStore.cells.limit.set(text)]),
							),
						),
						labelled_field(
							{ label: "New card title", look: "min-w-0 flex-1 basis-56" },
							Html.text_input(
								"New card title",
								"text",
								draft.signal(),
								[Engine.class("input"), Engine.attr("placeholder", "Write release notes"), Engine.attr("maxlength", "80")],
								draft.set_value(|_, text| text),
							),
						),
						Html.button(
							"Add card",
							[Engine.attr("type", "button"), Engine.class("button-primary shrink-0"), Html.disabled(status.map2(blocked, |now, limit| limit or !Kanban.AddStatus.is_ready(now)))],
							Engine.handle_by(draft.signal(), |text, _| Board.added(cards, text)).also(draft.update(|_| "")),
						),
					],
				),
				Html.p_s(status.map2(blocked, |now, limit| if (limit) "Limit: 12 cards and 80 bytes per title" else Kanban.AddStatus.to_str(now)), [Engine.class_s(status.map(Kanban.AddStatus.class)), Engine.test_id("add-status")]),
			],
		)
	},
)

summary : Signal(ctx, Kanban.Tally) -> Elem(ctx)
	where [ctx.store : () -> Engine.Reach(ctx, _)]
summary = |sizes| {
	over = sizes.map2(AppStore.cells.limit.signal(), |tally, text| Kanban.columns_over(tally, Kanban.Limit.from_str(text)))
	Html.section(
		"Board summary",
		"panel grid gap-4 p-5",
		[
			Html.div(
				"stat-grid",
				[
					stat_tile({ label: "Board total", id: "board-total" }, "${sizes.map(Kanban.cards_held)}"),
					stat_tile({ label: "Matching filter", id: "board-matching" }, "${sizes.map(Kanban.cards_shown)}"),
					stat_tile({ label: "Columns over WIP", id: "board-over" }, "${over}"),
				],
			),
			Engine.when(
				over.map(|count| count > 0),
				|| Html.p("Rebalance the board: at least one column is over its WIP limit.", "notice notice-warn"),
				|| Engine.text(""),
			),
		],
	)
}

labelled_field : { label : Str, look : Str }, Elem(ctx) -> Elem(ctx)
labelled_field = |{ label, look }, control| Html.div("field ${look}", [Html.p(label, "field-label"), control])

stat_tile : { label : Str, id : Str }, Signal(ctx, Str) -> Elem(ctx)
stat_tile = |{ label, id }, value| {
	markup : Html.Markup(ctx)
	markup =
		\\<div class="stat">
		\\  <p class="stat-label">${Engine.const(label)}</p>
		\\  <p class="stat-value" data-testid="${Engine.const(id)}">${value}</p>
		\\</div>
	markup.to_elem()
}

snapshot : Kanban.Listing -> BoardWire.Board
snapshot = |cards| { cards: cards.map(|item| { title: item.key, column: Kanban.Column.slug(item.row.column), place: item.row.place, flags: item.row.flags }) }

ports : { load : Port.Call({}, Wire.Bytes), summary : Port.Call(Wire.Bytes, Wire.Bytes) }
ports = { load: Port.call({ name: "lararoc.dev/load" }), summary: Port.call({ name: "lararoc.dev/summary" }) }

server_summary : {} -> Elem(ctx)
	where [ctx.store : () -> Engine.Reach(ctx, _)]
server_summary = |{}| Port.resource_when(
	ports.summary,
	AppStore.cells.cards.signal().map2(AppStore.cells.ready.signal(), |table, ready| if (ready) Run(Wire.Bytes.from_list(BoardWire.encode_board(snapshot(table.to_list())))) else Skip),
	|remote|
		Html.p_s(
			remote.map(
				|result| match result.answer {
					Unanswered => "Checking board with Lararoc…"
					Failed(_) => "Lararoc request failed"
					Answered(bytes) if bytes.to_list().is_empty() => "Loaded from session"
					Answered(bytes) => match BoardWire.decode_summary(bytes.to_list()) {
						Err(_) => "Invalid summary from Lararoc"
						Ok(totals) => "Lararoc · ${totals.done.to_str()} of ${totals.total.to_str()} done · ${totals.flags.to_str()} flagged cards"
					}
				},
			),
			[Engine.class("panel p-5"), Engine.test_id("server-summary")],
		),
)
