import { join, dirname } from 'node:path'
import http from 'node:http'
import { randomBytes } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { spawn } from 'node:child_process'
import { once } from 'node:events'

const token = () => randomBytes(24).toString('hex')
const admin = token()
const page = name => readFileSync(new URL(name, import.meta.url))
const sender = page('sender.html'), viewer = page('viewer.html')
let link, key, frame, last, tunnel

async function listen(handler) {
  const server = http.createServer((req, res) => {
    res.setHeader('Cache-Control', 'no-store')
    res.setHeader('Referrer-Policy', 'no-referrer')
    res.setHeader('X-Content-Type-Options', 'nosniff')
    res.setHeader('Content-Security-Policy', "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; img-src blob:; media-src blob: 'self'; frame-ancestors 'none'; base-uri 'none'")
    const send = (status, data, type = 'text/plain') =>
      res.writeHead(status, {'Content-Type': type}).end(data)
    handler(req, send)
  })
  server.requestTimeout = 10000
  server.listen(0, '127.0.0.1')
  await once(server, 'listening')
  return 'http://127.0.0.1:' + server.address().port
}

function clear() { key = frame = last = undefined }
setInterval(() => { if (Date.now() - last > 15000) clear() }, 1000)

const local = await listen((req, send) => {
  if (req.method !== 'GET') return send(405)
  if (req.url === '/') return send(200, viewer, 'text/html; charset=utf-8')
  if (req.url !== '/frame' || !key || req.headers.authorization !== 'Bearer ' + key)
    return send(403)
  if (!frame || Date.now() - last > 4500) return send(204)
  send(200, frame, 'image/jpeg')
})

link = local
if (process.argv.includes('--public')) {
  const desktop = process.argv.includes('--desktop')
  const binary = desktop ? join(dirname(process.execPath), 'cloudflared') : 'cloudflared'
  if (desktop) {
    const parent = process.ppid
    setInterval(() => { if (process.ppid !== parent) process.exit() }, 1000)
  }
  tunnel = spawn(binary, ['tunnel', '--url', local, '--no-autoupdate'], {stdio:['ignore','ignore','pipe']})
  const timeout = setTimeout(() => { console.error('Tunnel timeout'); process.exit(1) }, 45000)
  tunnel.on('error', () => { console.error('Install cloudflared first'); process.exit(1) })
  tunnel.on('exit', () => { console.error('Tunnel closed'); process.exit(1) })
  process.on('exit', () => tunnel.kill())
  for (const sig of ['SIGINT','SIGTERM']) process.on(sig, () => process.exit())
  link = await new Promise(resolve => {
    let log = '', publicURL
    tunnel.stderr.on('data', chunk => {
      log = (log + chunk).slice(-4096)
      const match = log.match(/https:\/\/[a-z0-9-]+\.trycloudflare\.com\b/)
      if (match) publicURL = match[0]
      // Quick Tunnel allocates a URL before it connects to the edge.
      if (publicURL && log.includes('Registered tunnel connection')) resolve(publicURL)
    })
  })
  clearTimeout(timeout)
}

const host = await listen((req, send) => {
  if (req.headers.host !== new URL(host).host) return send(403)
  if (req.url === '/' && req.method === 'GET') return send(200, sender, 'text/html; charset=utf-8')
  if (req.method !== 'POST' || req.headers.origin !== host ||
      req.headers.authorization !== 'Bearer ' + admin) return send(403)
  if (req.url === '/start') {
    clear()
    key = token()
    last = Date.now()
    return send(200, link + '/#' + key)
  }
  if (!key || req.headers['x-session'] !== key) return send(403)
  if (req.url === '/stop') { clear(); return send(204) }
  if (req.url !== '/upload') return send(404)
  const size = Number(req.headers['content-length'])
  if (!(size > 2 && size <= 4000000)) return send(413)
  const chunks = []
  req.on('data', chunk => chunks.push(chunk))
  req.on('end', () => {
    if (key !== req.headers['x-session']) return send(403)
    const data = Buffer.concat(chunks)
    if (data.readUInt16BE() !== 0xffd8) return send(400)
    frame = data
    last = Date.now()
    send(204)
  })
})
const url = host + '/#' + admin
console.log('Sender (private): ' + url)
console.log('Viewer mode: ' + (tunnel ? 'Cloudflare' : 'local preview') + '  |  Ctrl+C to exit')
if (process.platform === 'darwin' && !process.argv.includes('--no-open'))
  spawn('open', [url])
