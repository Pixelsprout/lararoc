import assert from 'node:assert/strict'
import { chromium } from 'playwright'

const origin = process.argv[2] || 'http://localhost:8000'
const browser = await chromium.launch()
try {
  const page = await browser.newPage({ viewport: { width: 1500, height: 1100 } })
  const button = name => page.getByRole('button', { name, exact: true })
  const ready = () => page.getByText('Ready', { exact: true }).waitFor()
  const position = () => page.getByTestId('card-position-Draft onboarding copy').textContent()
  const writes = []
  page.on('request', req => {
    if (req.method() === 'POST') writes.push(req)
  })
  await page.goto(origin)
  await ready()
  assert.equal(writes.length, 0)
  const csrf = await page.request.post(origin + '/board', {
    headers: { 'Sec-Fetch-Site': 'cross-site', 'X-Roc-Signals': 'kanban-v1', 'Content-Type': 'application/cbor' },
    data: Buffer.from([255])
  })
  assert.equal(csrf.status(), 403)
  assert.equal(csrf.headers()['x-csrf-error'], 'token-mismatch')
  const saved = async () => {
    await page.getByText('Saved to session', { exact: true }).waitFor()
    const count = writes.length
    await page.reload()
    await ready()
    assert.equal(writes.length, count)
  }
  await page.getByTestId('grip-Draft onboarding copy').dragTo(page.getByTestId('lane-end-progress'))
  await saved()
  assert.equal(await position(), '2 of 2 in In Progress')
  await button('Move up: Draft onboarding copy').click()
  await button('Flag: Draft onboarding copy').click()
  await button('Flag: Draft onboarding copy').click()
  await saved()
  assert.equal(await position(), '1 of 2 in In Progress')
  assert.equal(await page.getByTestId('card-flags-Draft onboarding copy').textContent(), '2 flags')
  await page.getByLabel('New card title').fill('Release')
  await button('Add card').click()
  await saved()
  await button('Delete: Release').click()
  await saved()
  assert.equal(await button('Delete: Release').count(), 0)
  const fresh = await browser.newPage()
  await fresh.goto(origin)
  await fresh.getByText('Ready', { exact: true }).waitFor()
  assert.equal(await fresh.getByTestId('card-position-Draft onboarding copy').textContent(), '1 of 2 in Backlog')
  await page.route('**/board', route => route.fulfill({ status: 500 }))
  await button('Move right: Draft onboarding copy').click()
  await page.getByRole('alert').waitFor()
  assert.equal(await page.locator('#app').evaluate(root => root.inert), true)
} finally {
  await browser.close()
}
