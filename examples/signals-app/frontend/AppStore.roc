import pf.Engine
import Board
import Kanban

AppStore := [KanbanBoard].{
	empty : Engine.Table(Str, Kanban.Card)
	empty = match Engine.Table.from_list([]) {
		Ok(table) => table
		Err(_) => crash "Empty table cannot contain duplicate titles"
	}

	store = Engine.store(
		AppStore.KanbanBoard,
		{
			cards: Engine.table(AppStore.empty),
			ready: Engine.cell(Bool.False),
			filter: Engine.cell(""),
			limit: Engine.cell("1"),
			drag: Engine.cell(Board.idle_drag),
		}.Engine.Cells,
	)

	cells = AppStore.store.cells()
}
