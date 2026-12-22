// Usage: node capture.mjs <name>...   Saves /work/shots/<name>.png at 1920x1080.
import { readFile } from 'node:fs/promises'

import { chromium } from 'playwright'

const { APP_URL, ARGOCD_PASSWORD, GRAFANA_PASSWORD } = process.env
const ARGOCD = 'https://argocd-server.argocd'
const GRAFANA = 'http://monitoring-grafana.monitoring'
const ALERTMANAGER = 'http://monitoring-alertmanager.monitoring:9093'

// One readable line per request instead of the raw JSON.
const LOG_QUERY =
  '{namespace="prod", container="backend"} | json | line_format "{{.method}} {{.path}} {{.status}} {{.duration_ms}}ms"'

async function argocd(page, path) {
  await page.goto(`${ARGOCD}/login`)
  await page.locator('input[name="username"]').fill('admin')
  await page.locator('input[name="password"]').fill(ARGOCD_PASSWORD)
  await page.getByRole('button', { name: /sign in/i }).click()
  await page.waitForURL(/applications/)
  await page.goto(`${ARGOCD}${path}`)
}

async function grafana(page, path) {
  const response = await page.request.post(`${GRAFANA}/login`, {
    data: { user: 'admin', password: GRAFANA_PASSWORD },
  })
  if (!response.ok()) throw new Error(`Grafana login failed: ${response.status()}`)
  await page.goto(`${GRAFANA}${path}`)
}

// Replays a recorded terminal session (made with `script`) in xterm.js.
async function terminal(page, recording) {
  await page.setContent('<body style="margin:0;padding:16px;background:#000"><div id="terminal"></div>')
  await page.addStyleTag({ path: 'node_modules/@xterm/xterm/css/xterm.css' })
  await page.addScriptTag({ path: 'node_modules/@xterm/xterm/lib/xterm.js' })
  const output = (await readFile(recording, 'utf8')).replace(/^Script (started|done).*\n?/gm, '')
  await page.evaluate((text) => {
    const view = new window.Terminal({ cols: 150, rows: 40, fontSize: 20, convertEol: true })
    view.open(document.getElementById('terminal'))
    view.write(text)
  }, output)
}

const shots = {
  '04-terraform-apply': (page) => terminal(page, 'recordings/apply.txt'),
  '07-kubectl-pods': (page) => terminal(page, 'recordings/pods.txt'),
  '01-app-running': (page) => page.goto(APP_URL),
  '08-argocd-apps': (page) => argocd(page, '/applications?view=tiles&search=taskmanager'),
  '09-argocd-rollback': async (page) => {
    await argocd(page, '/applications/argocd/taskmanager-prod')
    await page.getByRole('button', { name: /history and rollback/i }).click()
  },
  '10-grafana-dashboard': (page) =>
    grafana(page, '/d/taskmanager/task-manager?var-namespace=prod&from=now-20m&to=now&kiosk'),
  '11-loki-logs': (page) =>
    grafana(
      page,
      '/explore?schemaVersion=1&orgId=1&panes=' +
        encodeURIComponent(
          JSON.stringify({
            a: {
              datasource: 'loki',
              queries: [
                { refId: 'A', datasource: { type: 'loki', uid: 'loki' }, expr: LOG_QUERY },
              ],
              range: { from: 'now-15m', to: 'now' },
            },
          }),
        ),
    ),
  '13-hpa-scaling': (page) =>
    grafana(page, '/d/taskmanager/task-manager?var-namespace=prod&from=now-15m&to=now&kiosk&viewPanel=6'),
  '12-alert-firing': (page) =>
    page.goto(`${ALERTMANAGER}/#/alerts?filter=${encodeURIComponent('{alertname=~"TaskManager.*"}')}`),
}

const browser = await chromium.launch()
for (const name of process.argv.slice(2)) {
  const context = await browser.newContext({
    viewport: { width: 1920, height: 1080 },
    ignoreHTTPSErrors: true,
  })
  const page = await context.newPage()
  try {
    await shots[name](page)
    await page.waitForTimeout(8000)
    await page.screenshot({ path: `/work/shots/${name}.png` })
    console.log(`${name}: saved`)
  } catch (error) {
    await page.screenshot({ path: `/work/shots/${name}-failed.png` })
    console.log(`${name}: ${error.message}`)
  }
  await context.close()
}
await browser.close()
