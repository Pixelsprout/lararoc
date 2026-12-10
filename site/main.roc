app [main!] { pf: platform "https://github.com/lukewilliamboswell/basic-ssg/releases/download/0.16.2/5A3CxTLQNwJ4g1Fx1DCCx7du6bytCLUKJ6KnJ7f19JyG.tar.zst" }

import pf.Path
import pf.OsStr
import pf.SSG
import Page
import Home

main! : List(OsStr) => Try({}, _)
main! = |_args| {
	input_dir = Path.unix("guide")
	output_dir = Path.unix("_site/docs")
	nav = SSG.parse_markdown!(Path.join(input_dir, "documentation.md"))?
	pages = SSG.markdown_pages!(input_dir)?
	for page in pages {
		if page.url != "/documentation.html" {
			markdown = SSG.read_source!(page)?
			body = SSG.render_markdown!({ source_path: page.source_path, markdown })?
			slug = Str.drop_suffix(Str.drop_prefix(page.url, "/"), ".html")
			SSG.write_file!({ output_dir, output_path: page.output_path, content: Page.render({ slug, body, nav }) })?
		}
	}
	SSG.write_file!({ output_dir: Path.unix("_site"), output_path: Path.unix("index.html"), content: Home.page })?
	Ok({})
}
