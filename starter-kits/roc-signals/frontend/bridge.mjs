import { mountRocEngineApp } from './runtime.mjs'

const root = document.querySelector('#app')
const status = document.querySelector('#status')
try {
  await mountRocEngineApp({ wasmUrl: '/signals/welcome.wasm', root })
  root.inert = false
  status.remove()
} catch (error) {
  status.setAttribute('role', 'alert')
  status.textContent = `Could not load Roc Signals. ${error.message}`
}
