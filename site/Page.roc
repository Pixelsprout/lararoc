Page := [].{
	render : { slug : Str, body : Str, nav : Str } -> Str
	render = |{ slug, body, nav }| {
		{ main, contents } = split_contents(callouts(rewrite_links(body)))
		layout({
			slug,
			title: title_of(body),
			nav: mark_current(nav_groups(rewrite_links(nav)), slug),
			main,
			contents,
		})
	}
}

base_url = "/docs"

# Link previews need absolute URLs.
site_url = "https://lararoc.com"

# Only a relative link points at another guide page. A GitHub link to an ADR keeps its .md.
rewrite_links : Str -> Str
rewrite_links = |html| {
	chunks = Str.split_on(html, "href=\"")
	rewritten = List.map_with_index(
		chunks,
		|chunk, index|
			if index == 0 or is_absolute(chunk) {
				chunk
			} else {
				match Str.split_first(chunk, "\"") {
					Ok({ before: url, after: rest }) => "${base_url}/${Str.replace_first(url, ".md", "")}\"${rest}"
					Err(_) => chunk
				}
			},
	)
	Str.join_with(rewritten, "href=\"")
}

# The nav headings are h2 in documentation.md, so they read as headings on GitHub.
nav_groups : Str -> Str
nav_groups = |nav| {
	chunks = Str.split_on(nav, "<h2>")
	groups = List.map_with_index(
		chunks,
		|chunk, index|
			if index == 0 {
				chunk
			} else {
				match Str.split_first(chunk, "</h2>") {
					Ok({ before: name, after }) => "<p class=\"nav-group\">${icon(name)}${name}</p>${after}"
					Err(_) => chunk
				}
			},
	)
	Str.join_with(groups, "")
}

icon : Str -> Str
icon = |group| {
	shape =
		match group {
			"Getting Started" => "<path d=\"M5 12l5 5L20 7\"/>"
			"The Basics" => "<path d=\"M4 6h16M4 12h16M4 18h10\"/>"
			"Frontend" => "<rect x=\"3\" y=\"4\" width=\"18\" height=\"12\" rx=\"2\"/><path d=\"M8 20h8M12 16v4\"/>"
			"Security" => "<path d=\"M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z\"/>"
			"Database" => "<ellipse cx=\"12\" cy=\"6\" rx=\"8\" ry=\"3\"/><path d=\"M4 6v12c0 1.7 3.6 3 8 3s8-1.3 8-3V6\"/>"
			"Digging Deeper" => "<path d=\"M12 3l9 5-9 5-9-5z\"/><path d=\"M3 13l9 5 9-5\"/>"
			"Testing" => "<path d=\"M9 3h6M10 3v6L4.2 18.8A1.5 1.5 0 0 0 5.5 21h13a1.5 1.5 0 0 0 1.3-2.2L14 9V3\"/>"
			_ => "<circle cx=\"12\" cy=\"12\" r=\"3\"/>"
		}
	"<svg class=\"icon\" width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">${shape}</svg>"
}

mark_current : Str, Str -> Str
mark_current = |nav, slug| {
	link = "href=\"${base_url}/${slug}\""
	Str.replace_first(nav, link, "${link} aria-current=\"page\"")
}

title_of : Str -> Str
title_of = |body|
	match Str.split_first(body, "<h1>") {
		Ok({ before: _, after }) =>
			match Str.split_first(after, "</h1>") {
				Ok({ before, after: _ }) => before
				Err(_) => "lararoc"
			}
		Err(_) => "lararoc"
	}

# basic-ssg does not render GitHub alerts, so the marker arrives as text.
callouts : Str -> Str
callouts = |html|
	html
		.replace_each("<blockquote>\n<p>[!NOTE]\n", "<blockquote class=\"callout note\">\n<p><span class=\"callout-label\">Note: </span>")
		.replace_each("<blockquote>\n<p>[!WARNING]\n", "<blockquote class=\"callout warning\">\n<p><span class=\"callout-label\">Warning: </span>")

# Each guide page opens with its title and then a list of its sections.
split_contents : Str -> { main : Str, contents : Str }
split_contents = |body|
	match Str.split_first(body, "</h1>\n") {
		Ok({ before: title, after }) if Str.starts_with(after, "<ul>") =>
			match first_list(Str.split_on(after, "</ul>"), 1) {
				Ok({ list, rest }) => { main: "${title}</h1>\n${Str.drop_prefix(rest, "\n")}", contents: list }
				Err(_) => { main: body, contents: "" }
			}
		_ => { main: body, contents: "" }
	}

first_list : List(Str), U64 -> Try({ list : Str, rest : Str }, [Unclosed])
first_list = |chunks, closed| {
	list = "${Str.join_with(List.take_first(chunks, closed), "</ul>")}</ul>"
	if count_of(list, "<ul>") == closed {
		Ok({ list, rest: Str.join_with(List.drop_first(chunks, closed), "</ul>") })
	} else if closed >= List.len(chunks) - 1 {
		Err(Unclosed)
	} else {
		first_list(chunks, closed + 1)
	}
}

count_of : Str, Str -> U64
count_of = |text, part| List.len(Str.split_on(text, part)) - 1

layout : { slug : Str, title : Str, nav : Str, main : Str, contents : Str } -> Str
layout = |{ slug, title, nav, main, contents }|
	\\<!doctype html>
	\\<html lang="en">
	\\<head>
	\\<meta charset="utf-8">
	\\<meta name="viewport" content="width=device-width, initial-scale=1">
	\\<title>${title} · lararoc</title>
	\\<meta name="description" content="A Roc platform for writing Laravel-style web applications.">
	\\<meta property="og:type" content="website">
	\\<meta property="og:site_name" content="lararoc">
	\\<meta property="og:url" content="${site_url}${base_url}/${slug}">
	\\<meta property="og:title" content="${title} · lararoc">
	\\<meta property="og:description" content="A Roc platform for writing Laravel-style web applications.">
	\\<meta property="og:image" content="${site_url}${base_url}/assets/og.jpg">
	\\<meta property="og:image:width" content="2400">
	\\<meta property="og:image:height" content="1260">
	\\<meta property="og:image:alt" content="lararoc: a Roc platform for Laravel-style web apps">
	\\<meta name="twitter:card" content="summary_large_image">
	\\<link rel="icon" type="image/svg+xml" href="${base_url}/assets/logo/lararoc-mark.svg">
	\\<link rel="preload" href="${base_url}/assets/fonts/Geist-Variable.woff2" as="font" type="font/woff2" crossorigin>
	\\<link rel="stylesheet" href="${base_url}/assets/style.css">
	\\</head>
	\\<body>
	\\<header class="top-bar">
	\\<a class="brand" href="/">
	\\<img src="${base_url}/assets/logo/lararoc-mark.svg" width="28" height="31" alt="">
	\\<span>lararoc</span>
	\\</a>
	\\<nav class="project-links" aria-label="Project">
	\\<a class="menu-link" href="#sidebar">Menu</a>
	\\<a href="${base_url}/installation" aria-current="true">Docs</a>
	\\<a href="https://github.com/Pixelsprout/lararoc/releases">Releases</a>
	\\<a href="https://github.com/Pixelsprout/lararoc">GitHub</a>
	\\</nav>
	\\</header>
	\\<div class="layout">
	\\<nav class="sidebar" id="sidebar" aria-label="Documentation">${nav}</nav>
	\\<main class="content">${main}</main>
	\\<aside class="on-this-page" aria-labelledby="on-this-page">
	\\<p id="on-this-page">On this page</p>
	\\${contents}
	\\</aside>
	\\</div>
	\\</body>
	\\</html>

is_absolute : Str -> Bool
is_absolute = |url| Str.starts_with(url, "http://") or Str.starts_with(url, "https://") or Str.starts_with(url, "#") or Str.starts_with(url, "/")

guide_nav : Str
guide_nav = "<ul>\n<li>\n<h2>Testing</h2>\n<ul>\n<li><a href=\"testing.md\">Getting Started</a></li>\n<li><a href=\"http-tests.md\">HTTP Tests</a></li>\n</ul>\n</li>\n</ul>\n"

routing_body : Str
routing_body = "<h1>Routing</h1>\n<ul>\n<li><a href=\"#introduction\">Introduction</a>\n<ul>\n<li><a href=\"#files\">Files</a></li>\n</ul>\n</li>\n<li><a href=\"#groups\">Groups</a></li>\n</ul>\n<p><a name=\"introduction\"></a></p>\n<h2>Introduction</h2>\n<p>See <a href=\"http-tests.md#making-requests\">HTTP tests</a>.</p>\n<blockquote>\n<p>[!NOTE]\nRoutes are data.</p>\n</blockquote>\n<blockquote>\n<p>[!WARNING]\nNot supported yet.</p>\n</blockquote>\n"

routing_page : Str
routing_page = Page.render({ slug: "routing", body: routing_body, nav: guide_nav })

http_tests_page : Str
http_tests_page = Page.render({ slug: "http-tests", body: routing_body, nav: guide_nav })

expect routing_page.contains("<a href=\"/docs/http-tests#making-requests\">HTTP tests</a>")

expect http_tests_page.contains("<a href=\"/docs/http-tests\" aria-current=\"page\">HTTP Tests</a>")

expect http_tests_page.contains("<a href=\"/docs/testing\">Getting Started</a>")

routing_contents : Str
routing_contents = "<ul>\n<li><a href=\"#introduction\">Introduction</a>\n<ul>\n<li><a href=\"#files\">Files</a></li>\n</ul>\n</li>\n<li><a href=\"#groups\">Groups</a></li>\n</ul>"

expect routing_page.contains("<aside class=\"on-this-page\" aria-labelledby=\"on-this-page\">\n<p id=\"on-this-page\">On this page</p>\n${routing_contents}\n</aside>")

expect routing_page.contains("<h1>Routing</h1>\n<p><a name=\"introduction\"></a></p>")

expect routing_page.contains("<blockquote class=\"callout note\">\n<p><span class=\"callout-label\">Note: </span>Routes are data.</p>")

expect routing_page.contains("<blockquote class=\"callout warning\">\n<p><span class=\"callout-label\">Warning: </span>Not supported yet.</p>")

expect routing_page.contains("<p class=\"nav-group\"><svg class=\"icon\"")

expect routing_page.contains("</svg>Testing</p>")

expect !routing_page.contains("<h2>Testing</h2>")

expect routing_page.contains("<meta property=\"og:url\" content=\"https://lararoc.com/docs/routing\">")

expect routing_page.contains("<meta property=\"og:image\" content=\"https://lararoc.com/docs/assets/og.jpg\">")
