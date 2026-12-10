// PROTOTYPE: throwaway home-page variants. Not part of site/build.sh, so nothing here ships.
// Run: npm run prototype-home --prefix site, then open http://localhost:4321/?variant=A
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRocHighlighter, highlightPage, rocTheme } from '../highlight.mjs';

const here = fileURLToPath(new URL('.', import.meta.url));
const assets = join(here, '..', 'assets');
const logos = join(here, '..', '..', 'docs', 'logo');
const port = Number(process.env.PORT ?? 4321);

const highlighter = await createRocHighlighter();
await highlighter.loadLanguage('php');

const phpTheme = {
  ...rocTheme,
  name: 'lararoc-php',
  tokenColors: [
    ...rocTheme.tokenColors,
    { scope: ['variable'], settings: { foreground: 'var(--code-text)' } },
    { scope: ['storage.type', 'keyword', 'storage.modifier'], settings: { foreground: 'var(--code-keyword)' } },
    { scope: ['support.class', 'entity.name.type.class'], settings: { foreground: 'var(--code-type)' } },
  ],
};
await highlighter.loadTheme(phpTheme);

const phpBlock = /<pre><samp class="language-php">([\s\S]*?)<\/samp><\/pre>/g;
const decode = (text) => text.replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');

function render(html) {
  const withPhp = html.replace(phpBlock, (_, inner) =>
    highlighter.codeToHtml(decode(inner).replace(/^\n/, '').replace(/\n$/, ''), {
      lang: 'php',
      theme: 'lararoc-php',
      transformers: [{ pre(node) { delete node.properties.style; } }],
    }),
  );
  return highlightPage(withPhp, highlighter);
}

const types = { '.css': 'text/css', '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.html': 'text/html; charset=utf-8' };

createServer(async (req, res) => {
  const path = normalize(decodeURIComponent(new URL(req.url, 'http://x').pathname));
  try {
    if (path === '/' || path === '/index.html') {
      // Read on every request so an edit shows on reload.
      const html = await readFile(join(here, 'index.html'), 'utf8');
      res.writeHead(200, { 'content-type': types['.html'] });
      return res.end(render(html));
    }
    const file = path.startsWith('/assets/logo/')
      ? join(logos, path.slice('/assets/logo/'.length))
      : path.startsWith('/assets/') ? join(assets, path.slice('/assets/'.length)) : null;
    if (!file) throw new Error('not found');
    res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' });
    res.end(await readFile(file));
  } catch {
    res.writeHead(404).end('Not found');
  }
}).listen(port, () => console.log(`Home-page prototype: http://localhost:${port}/?variant=E  (A to E)`));
