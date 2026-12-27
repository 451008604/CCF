#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
backend="$PWD/backend"
godot=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
tmp=$(mktemp -d "/tmp/ccf-check.XXXXXXXX")
tmp=$(cd "$tmp" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
# 独立副本避免改动用户的存档、语言设置和工程导入缓存。
mkdir -p "$tmp/project" "$tmp/home"
cp -R frontend_gd/{assets,locales,scenes,scripts,project.godot,export_presets.cfg} "$tmp/project/"
cp -R tools/godot "$tmp/project/checks"
export HOME="$tmp/home"
cd "$tmp/project"
"$godot" --headless --log-file "$tmp/editor.log" --path "$tmp/project" --editor --quit > "$tmp/import.log" 2>&1 || { cat "$tmp/import.log"; exit 1; }
"$godot" --headless --log-file "$tmp/pack.log" --path "$tmp/project" --export-pack Desktop "$tmp/demo.pck" > "$tmp/export.log" 2>&1 || { cat "$tmp/export.log"; exit 1; }
# 从打包产物启动，防止本地源文件掩盖资源遗漏。
cd "$tmp"
"$backend/node_modules/.bin/ts-node" --project "$backend/tsconfig.json" "$backend/test/runGodot.ts" "$godot" "$tmp/demo.pck" 2>&1 | tee run.log
if grep -E 'SCRIPT ERROR|ERROR:' import.log export.log run.log; then exit 1; fi
grep -q '^CCF_SMOKE_OK' run.log
grep -q '^CCF_ROOMS_OK' run.log
