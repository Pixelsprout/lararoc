import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { setTimeout as sleep } from 'node:timers/promises'
import { JSDOM } from 'jsdom'

const assets = new URL('../../examples/signals-app/public/signals/', import.meta.url)
const { window } = new JSDOM('<p id="status"></p><div id="app" data-version="kanban-v1" inert></div>', {
  url: 'http://localhost/', pretendToBeVisual: true
})
for (const name of [
  'window', 'document', 'location', 'navigator', 'history', 'localStorage', 'Element', 'Node',
  'HTMLElement', 'HTMLInputElement', 'HTMLSelectElement', 'HTMLTextAreaElement', 'HTMLButtonElement',
  'Event', 'CustomEvent', 'MutationObserver', 'AbortController', 'AbortSignal', 'getComputedStyle',
  'requestAnimationFrame', 'cancelAnimationFrame'
]) Object.defineProperty(globalThis, name, { value: window[name], configurable: true })
window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} })
document.cookie = 'XSRF-TOKEN=token%3D'

// One card named A in Done. An independent fixture catches changes to the derived field names.
const board = flags => Buffer.from('a165636172647381a466636f6c756d6e64646f6e6565666c616773' + flags + '65706c61636500657469746c656141', 'hex')
const summary = Buffer.from('a364646f6e650165666c6167730165746f74616c01', 'hex')
const writes = []
let revision = 0
globalThis.fetch = async (path, options) => {
  if (path === '/signals/board.wasm') {
    return new Response(await readFile(new URL('board.wasm', assets)), { headers: { 'Content-Type': 'application/wasm' } })
  }
  assert.equal(path, '/board')
  assert.equal(options.headers.get('X-Roc-Signals'), 'kanban-v1')
  if (options.method === 'POST') {
    assert.equal(options.headers.get('X-XSRF-TOKEN'), 'token=')
    assert.equal(options.headers.get('Content-Type'), 'application/cbor')
    assert.equal(options.headers.get('X-Board-Revision'), String(revision))
    writes.push(Buffer.from(options.body))
    await sleep(100)
    if (++revision === 3) return new Response(null, { status: 409 })
  }
  return new Response(revision ? summary : board('00'), {
    headers: { 'Content-Type': 'application/cbor', 'X-Roc-Signals': 'kanban-v1', 'X-Board-Revision': String(revision) }
  })
}

const status = document.querySelector('#status')
async function waitFor(text) {
  for (let i = 0; i < 100 && !status.textContent.includes(text); i++) await sleep(30)
  assert.ok(status.textContent.includes(text), status.textContent)
}
await import(new URL('bridge.mjs', assets))
await waitFor('Ready')
assert.equal(writes.length, 0)
assert.equal(document.querySelector('[data-testid="card-position-A"]').textContent, '1 of 1 in Done')
const flag = () => document.querySelector('[aria-label="Flag: A"]').click()
flag()
await sleep(40)
flag()
await waitFor('Saved to session')
assert.deepEqual(writes, [board('01'), board('02')])
assert.match(document.querySelector('[data-testid="server-summary"]').textContent, /1 of 1 done · 1 flagged/)
flag()
await waitFor('HTTP 409')
assert.equal(document.querySelector('#app').inert, true)
window.close()
