export async function request(path, { version, data, headers = {}, type = 'application/json' }) {
  const binary = type === 'application/cbor'
  const write = data !== undefined
  const fields = new Headers(headers)
  fields.set('X-Roc-Signals', version)
  fields.set('Accept', type)
  if (write) {
    const token = document.cookie.split('; ').find(cookie => cookie.startsWith('XSRF-TOKEN='))
    if (!token) throw Error('Missing session token')
    fields.set('X-XSRF-TOKEN', decodeURIComponent(token.slice(11)))
    fields.set('Content-Type', type)
  }
  const response = await fetch(path, {
    mode: 'same-origin', redirect: 'error', cache: 'no-store', headers: fields,
    method: write ? 'POST' : 'GET',
    body: write && !binary ? JSON.stringify(data) : data
  })
  const media = response.headers.get('Content-Type')?.split(';')[0]
  if (!response.ok) {
    const problem = media === 'application/json' ? await response.json() : {}
    throw Error(problem.error || problem.message || `HTTP ${response.status}`)
  }
  if (response.headers.get('X-Roc-Signals') !== version || media !== type) {
    throw Error('Unexpected response. Reload the page.')
  }
  return {
    data: binary ? new Uint8Array(await response.arrayBuffer()) : await response.json(),
    headers: response.headers
  }
}
