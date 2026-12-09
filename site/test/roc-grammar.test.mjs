import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createRocHighlighter, rocTheme } from '../highlight.mjs';

const highlighter = await createRocHighlighter();

// Shiki joins neighbouring TextMate tokens of one color into one token, so a whole
// string is one token. `scopes` keeps the innermost scope of each TextMate token in it.
function tokenize(code) {
  const lines = highlighter.codeToTokens(code, {
    lang: 'roc',
    theme: rocTheme,
    includeExplanation: 'scopeName',
    mergeWhitespaces: 'never',
  }).tokens;
  return lines.flat().map((token) => ({
    text: token.content,
    color: token.color,
    scopes: token.explanation.map((piece) => piece.scopes.at(-1).scopeName),
  }));
}

function tokenOf(code, text) {
  const tokens = tokenize(code);
  const found = tokens.filter((token) => token.text === text);
  assert.equal(found.length, 1, `expected one token "${text}" in ${JSON.stringify(code)}, got ${JSON.stringify(tokens)}`);
  return found[0];
}

test('an effect name at the start of a line keeps its ! and colors as a function', () => {
  const token = tokenOf('store! : Request => Try(Redirect, Laravel.Error)\n', 'store!');
  assert.match(token.scopes[0], /^entity\.name\.function/);
  assert.equal(token.color, 'var(--code-function)');
});

test('a string after a module call stays a string', () => {
  const code = '\tOk(Redirect.route("notes.show", { note: note.id }))\n';
  assert.equal(tokenOf(code, '"notes.show"').color, 'var(--code-string)');
  assert.equal(tokenOf(code, 'Redirect').color, 'var(--code-type)');
  assert.equal(tokenOf(code, 'route').color, 'var(--code-function)');
});

test('effect calls on modules and records keep their !', () => {
  assert.equal(tokenOf('\tnote = Note.find!(id)?\n', 'find!').color, 'var(--code-function)');
  assert.equal(tokenOf('\tform = request.validate!()?\n', 'validate!').color, 'var(--code-function)');
});

test('keywords color as keywords at the start of a line and indented', () => {
  const lines = {
    if: 'if ready then',
    else: 'else',
    match: 'match result {',
    for: 'for note in notes {',
    var: 'var $count = 0',
    return: 'return Ok(note)',
    crash: 'crash "unreachable"',
  };
  for (const [keyword, line] of Object.entries(lines)) {
    for (const code of [`${line}\n`, `\t${line}\n`]) {
      const token = tokenOf(code, keyword);
      assert.equal(token.color, 'var(--code-keyword)', JSON.stringify(code));
      assert.match(token.scopes[0], /^keyword\.control/, JSON.stringify(code));
    }
  }
  assert.equal(tokenOf('\tfor note in notes {\n', 'in').color, 'var(--code-keyword)');
});

test('a name that starts with a keyword is not a keyword', () => {
  for (const code of ['format = 1\n', '\tx = matches(y)\n', '\tis_valid = for_each\n']) {
    const keywords = tokenize(code).filter((token) => token.color === 'var(--code-keyword)');
    assert.deepEqual(keywords, [], JSON.stringify(code));
  }
});

test('operators are one token each and color as operators', () => {
  const lines = {
    '|>': '\tnotes |> List.len',
    '??': '\tpage = query.get("page") ?? "1"',
    '==': '\tif count == 0 then',
    '!=': '\tif count != 0 then',
    '=>': '\tOk(note) => note',
    ':=': 'Cors := [].{',
    '?': '\tuser_id = Auth.id!()?',
    '->': 'title : Note -> Str',
  };
  for (const [operator, line] of Object.entries(lines)) {
    const token = tokenOf(`${line}\n`, operator);
    assert.equal(token.scopes.length, 1, `${operator} is one TextMate token`);
    assert.equal(token.color, 'var(--code-operator)', operator);
  }
});

test('the effect arrow in a type signature is one operator token', () => {
  const token = tokenOf('store! : Request => Try(Redirect, Laravel.Error)\n', '=>');
  assert.equal(token.scopes.length, 1);
  assert.equal(token.color, 'var(--code-operator)');
});

test('.{ opens a block as one punctuation token', () => {
  const token = tokenOf('application = Application.{\n', '.{');
  assert.equal(token.scopes.length, 1);
  assert.match(token.scopes[0], /^punctuation\./);
});

test('code inside ${...} in a string colors as code', () => {
  const code = '\t_ = Test.request("/notes/${note.id.to_str()}")\n';
  assert.equal(tokenOf(code, 'to_str').color, 'var(--code-function)');
  assert.equal(tokenOf(code, '"/notes/').color, 'var(--code-string)');
});

test('an unused name does not color as a keyword', () => {
  for (const code of ['\t_ = Test.request("/")\n', 'index! = |_request| Ok({})\n', '\tErr(_) => 0\n']) {
    const keywords = tokenize(code).filter((token) => token.color === 'var(--code-keyword)');
    assert.deepEqual(keywords, [], JSON.stringify(code));
  }
});

test('a name does not take the ! of a following !=', () => {
  for (const code of ['\tif a.ok!=b then\n', '\tif Str.ok!=b then\n', 'ok!=b\n']) {
    const token = tokenOf(code, '!=');
    assert.equal(token.scopes.length, 1, JSON.stringify(code));
    assert.equal(token.color, 'var(--code-operator)', JSON.stringify(code));
  }
});
