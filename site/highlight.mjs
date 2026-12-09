import { readFile, readdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHighlighter } from 'shiki';

const grammar = JSON.parse(await readFile(new URL('grammars/roc.tmLanguage.json', import.meta.url), 'utf8'));

// The colors are CSS variables, so site/assets/style.css sets them.
export const rocTheme = {
  name: 'lararoc',
  type: 'dark',
  colors: { 'editor.foreground': 'var(--code-text)', 'editor.background': 'var(--code-bg)' },
  tokenColors: [
    { scope: ['comment'], settings: { foreground: 'var(--code-comment)', fontStyle: 'italic' } },
    { scope: ['keyword', 'storage.modifier'], settings: { foreground: 'var(--code-keyword)' } },
    { scope: ['keyword.operator', 'punctuation.separator.arrow'], settings: { foreground: 'var(--code-operator)' } },
    { scope: ['keyword.other'], settings: { foreground: 'var(--code-text)' } },
    { scope: ['entity.name.function', 'support.function'], settings: { foreground: 'var(--code-function)' } },
    { scope: ['entity.name.type', 'support.class', 'storage.type'], settings: { foreground: 'var(--code-type)' } },
    { scope: ['string', 'constant.character'], settings: { foreground: 'var(--code-string)' } },
    { scope: ['meta.embedded'], settings: { foreground: 'var(--code-text)' } },
    { scope: ['constant.numeric'], settings: { foreground: 'var(--code-number)' } },
  ],
};

export function createRocHighlighter() {
  return createHighlighter({ themes: [rocTheme], langs: [{ ...grammar, name: 'roc' }] });
}

const rocBlock = /<pre><samp class="language-roc">([\s\S]*?)<\/samp><\/pre>/g;

// basic-ssg escapes only these characters in code.
function decodeEntities(text) {
  return text
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&#x27;', "'")
    .replaceAll('&amp;', '&');
}

// The pre styles in style.css set the block's background and text color.
const dropPreStyle = {
  pre(node) {
    delete node.properties.style;
  },
};

export function highlightPage(html, highlighter) {
  return html.replace(rocBlock, (_, inner) => {
    const code = decodeEntities(inner.replace(/<[^>]*>/g, '')).replace(/\n$/, '');
    return highlighter.codeToHtml(code, { lang: 'roc', theme: rocTheme, transformers: [dropPreStyle] });
  });
}

async function highlightSite(dir) {
  const highlighter = await createRocHighlighter();
  const pages = (await readdir(dir)).filter((name) => name.endsWith('.html'));
  let blocks = 0;
  for (const name of pages) {
    const path = join(dir, name);
    const html = await readFile(path, 'utf8');
    blocks += html.match(rocBlock)?.length ?? 0;
    const highlighted = highlightPage(html, highlighter);
    if (highlighted.includes('class="language-roc"')) {
      throw new Error(`${path} has a Roc block in markup that highlight.mjs does not read.`);
    }
    await writeFile(path, highlighted);
  }
  console.log(`Highlighted ${blocks} Roc blocks in ${pages.length} pages.`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await highlightSite(process.argv[2] ?? '_site/docs');
}
