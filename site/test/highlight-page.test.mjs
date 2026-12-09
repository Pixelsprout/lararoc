import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createRocHighlighter, highlightPage } from '../highlight.mjs';

const highlighter = await createRocHighlighter();

// basic-ssg's markup for this Roc fence:
//   x => "a&b" ?? '<'
const basicSsgRoc =
  '<pre><samp class="language-roc">x <span class="op">=&gt;</span> <span class="str">&quot;a&amp;b&quot;</span> ' +
  '<span class="op">??</span> &#39;&lt;&#39;\n</samp></pre>';

function textOf(html) {
  const named = { lt: '<', gt: '>', quot: '"', amp: '&' };
  return html
    .replace(/<[^>]+>/g, '')
    .replace(/&(?:#x([0-9a-f]+)|#([0-9]+)|([a-z]+));/gi, (_, hex, dec, name) =>
      hex ? String.fromCodePoint(parseInt(hex, 16)) : dec ? String.fromCodePoint(Number(dec)) : named[name]);
}

test('a Roc block is highlighted again with the same text', () => {
  const page = `<p>Before</p>\n${basicSsgRoc}\n<p>After</p>`;
  const html = highlightPage(page, highlighter);

  assert.doesNotMatch(html, /language-roc/);
  assert.match(html, /<pre class="shiki[^"]*"/);
  assert.match(html, /var\(--code-operator\)/);
  assert.ok(html.startsWith('<p>Before</p>\n<pre'));
  assert.ok(html.endsWith('</pre>\n<p>After</p>'));
  const pre = html.slice(html.indexOf('<pre'), html.indexOf('</pre>') + 6);
  assert.equal(textOf(pre), `x => "a&b" ?? '<'`);
});

test('other code blocks stay as basic-ssg wrote them', () => {
  const page =
    '<pre><samp>roc main.roc migrate\n</samp></pre>\n' +
    '<pre><samp><span class="source json"><span class="string">&quot;a&quot;</span></span>\n</samp></pre>\n' +
    '<p><code>store!</code></p>';
  assert.equal(highlightPage(page, highlighter), page);
});

test('the highlighted block takes its background from the stylesheet', () => {
  const html = highlightPage(basicSsgRoc, highlighter);
  const preTag = html.match(/<pre[^>]*>/)[0];
  assert.doesNotMatch(preTag, /style=/);
});
