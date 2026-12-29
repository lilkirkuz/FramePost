#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash macos/fetch.sh
app=build/FramePost.app
bin=$app/Contents/MacOS
res=$app/Contents/Resources
mkdir -p "$bin" "$res" build/App.iconset
cp macos/Info.plist "$app/Contents/"
cp server.mjs sender.html viewer.html macos/cloudflared-LICENSE.txt "$res/"
swift macos/Icon.swift
iconutil -c icns build/App.iconset -o "$res/App.icns"
for arch in arm64 x86_64; do
  node=$arch
  cf=$arch
  if [[ $arch == x86_64 ]]; then node=x64; cf=amd64; fi
  base=node-v22.24.0-darwin-$node
  tar -xzf "build/$base.tar.gz" -C build "$base/bin/node" "$base/LICENSE"
  cp "build/$base/LICENSE" "$res/node-LICENSE.txt"
  cp "build/$base/bin/node" "build/node-$arch"
  tar -xOzf "build/cloudflared-darwin-$cf.tgz" cloudflared > "build/cloudflared-$arch"
  swiftc -O -target "$arch-apple-macos13.0" macos/App.swift -o "build/FramePost-$arch"
done
for exe in node cloudflared FramePost; do
  lipo -create "build/$exe-arm64" "build/$exe-x86_64" -output "$bin/$exe"
  chmod 755 "$bin/$exe"
  codesign --force --sign - "$bin/$exe"
done
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
ditto -c -k --keepParent "$app" build/FramePost-macOS.zip
shasum -a 256 build/FramePost-macOS.zip
