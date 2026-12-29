#!/bin/bash
set -euo pipefail
mkdir -p build
cd build
fetch() {
  local name=${1##*/}
  if [ ! -f "$name" ]; then
    curl -fLsS --retry 3 "$1" -o "$name.part"
    mv "$name.part" "$name"
  fi
  echo "$2  $name" | shasum -a 256 -c -
}
node=https://nodejs.org/dist/v22.24.0/node-v22.24.0-darwin
cf=https://github.com/cloudflare/cloudflared/releases/download/2026.12.2/cloudflared-darwin
fetch "$node-arm64.tar.gz" 3c50870c74752340f1413be9b5005f1b1d71dbbe8e1a890a9425568614a75b5b
fetch "$node-x64.tar.gz" c31d8e8e0312aa534472f9bbc08745cc00df11ec32038a29a52c34a486478741
fetch "$cf-arm64.tgz" 9a01239dc2fbdb1af4b7ea7230db612069ae2e6a2ca4466ee70e18b04b7156e3
fetch "$cf-amd64.tgz" f64432dc7b116f78f70853900cc2bb2fd8bc2d9b38acd704b23dcdce2cacfa97
