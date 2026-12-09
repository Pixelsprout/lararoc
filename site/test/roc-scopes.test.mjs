import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { createRocHighlighter, rocTheme } from '../highlight.mjs';

const fixture = new URL('fixture.roc', import.meta.url);
const snapshot = new URL('fixture.scopes.txt', import.meta.url);

// One line for each TextMate token: its text and its scopes below source.roc.
async function scopesOfFixture() {
  const highlighter = await createRocHighlighter();
  const code = await readFile(fixture, 'utf8');
  const lines = highlighter.codeToTokens(code.replace(/\n$/, ''), {
    lang: 'roc',
    theme: rocTheme,
    includeExplanation: 'scopeName',
  }).tokens;
  return lines
    .map((line, index) => {
      const pieces = line.flatMap((token) => token.explanation);
      const rows = pieces.map((piece) => {
        const scopes = piece.scopes.slice(1).map((scope) => scope.scopeName);
        return `${JSON.stringify(piece.content)}\t${scopes.join(' > ')}`.trimEnd();
      });
      return [`## line ${index + 1}`, ...rows].join('\n');
    })
    .join('\n\n')
    .concat('\n');
}

test('the fixture keeps its scopes (UPDATE_SCOPES=1 npm test rewrites the snapshot)', async () => {
  const actual = await scopesOfFixture();
  if (process.env.UPDATE_SCOPES === '1') {
    await writeFile(snapshot, actual);
    return;
  }
  assert.equal(actual, await readFile(snapshot, 'utf8'));
});
