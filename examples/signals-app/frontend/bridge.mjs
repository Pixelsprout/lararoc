import { mountRocEngineApp } from './runtime.mjs'
import { request } from './http.mjs'

const root = document.querySelector('#app')
const status = document.querySelector('#status')
const options = { version: root.dataset.version, type: 'application/cbor' }

function fail(cause) {
  root.inert = true
  status.textContent = `Board unavailable. ${cause.message} Reload to restore the session.`
  status.setAttribute('role', 'alert')
}

try {
  const initial = await request('/board', options)
  let revision = initial.headers.get('X-Board-Revision')
  if (!revision) throw Error('Missing board revision.')
  let mounted = false
  let pending = Promise.resolve()
  const ports = {
    'lararoc.dev/load': { call: () => initial.data },
    'lararoc.dev/summary': {
      async call(data) {
        // The root is inert until Wasm has decoded and installed the snapshot.
        if (!mounted) {
          mounted = true
          root.inert = false
          status.textContent = 'Ready'
          return new Uint8Array()
        }
        status.textContent = 'Saving…'
        // Cancelling a port result cannot undo an HTTP write.
        const write = pending = pending.then(async () => {
          const saved = await request('/board', {
            ...options, data, headers: { 'X-Board-Revision': revision }
          })
          const next = saved.headers.get('X-Board-Revision')
          if (!next || next === revision || !saved.data.length) throw Error('Incomplete save response.')
          revision = next
          return saved.data
        })
        try {
          const summary = await write
          if (pending === write) status.textContent = 'Saved to session'
          return summary
        } catch (cause) {
          fail(cause)
          throw cause
        }
      }
    }
  }
  await mountRocEngineApp({ wasmUrl: '/signals/board.wasm', root, ports, onPortFault: fail })
  if (!mounted) setTimeout(() => {
    if (!mounted) fail(Error('Could not load the snapshot.'))
  }, 5000)
} catch (cause) {
  fail(cause)
}
