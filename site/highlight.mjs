import { readFile } from 'node:fs/promises';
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
