app [main] { pf: platform "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.10.1/J6Dq7kXvGEmY7EeG4fTz5A2Zz5PNmZn2yk6qaTrqUtVY.tar.zst" }

import pf.Engine
import pf.Html

main : Engine.Program
main = Engine.program(
	|| Engine.state(
		"",
		|name| Html.div(
			"welcome",
			[
				Html.h1("Welcome to lararoc", "title"),
				Html.p("Edit frontend/main.roc to change this page.", "hint"),
				Html.text_input("Your name", "text", name.signal(), [Engine.attr("placeholder", "Your name")], name.set_value(|_, text| text)),
				Engine.text_s(name.signal().map(|text| if (text.trim().is_empty()) "Hello from Roc Signals!" else "Hello, ${text}!")),
			],
		),
	),
)

mounted : U64
mounted = Engine.mounts(main)
