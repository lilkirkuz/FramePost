#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir=$(mktemp -d)
ditto -xk build/FramePost-macOS.zip "$dir"
app=$dir/FramePost.app
codesign --verify --strict --deep "$app"
export PATH=/usr/bin:/bin
bin=$app/Contents/MacOS
for name in FramePost node cloudflared; do
  lipo "$bin/$name" -verify_arch arm64 x86_64
done
"$bin/node" --version
"$bin/cloudflared" --version
# Simulate a delayed tunnel registration without exposing a public endpoint.
mkdir "$dir/test"
cp "$bin/node" "$dir/test/node"
cat > "$dir/test/cloudflared" <<'STUB'
#!/bin/sh
echo 'https://test.trycloudflare.com' >&2
sleep 1
echo 'Registered tunnel connection' >&2
exec sleep 10
STUB
chmod +x "$dir/test/cloudflared"
"$dir/test/node" --input-type=module - "$app/Contents/Resources/server.mjs" <<'JS'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
const start = Date.now()
const p = spawn(process.execPath,[process.argv[2],'--desktop','--public','--no-open'])
try {
  const data = await Promise.race([once(p.stdout,'data'), once(p,'exit').then(()=>{throw Error('Early exit')})])
  assert.ok(Date.now()-start >= 1000)
  const url = new URL(String(data[0]).split(' ')[2].split('\n')[0])
  assert.equal((await fetch(url)).status,200)
  const res = await fetch(url.origin+'/start',{method:'POST',headers:{
    origin:url.origin,authorization:'Bearer '+url.hash.slice(1)
  }})
  assert.ok((await res.text()).startsWith('https://test.trycloudflare.com/#'))
  console.log('PASS delayed registration and sender session')
} finally { p.kill() }
JS
