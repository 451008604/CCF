#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
mode=${1:---check}
godot=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
tmp=$(mktemp -d "/tmp/ccf-check.XXXXXXXX")
tmp=$(cd "$tmp" && pwd -P)
pid=""
cleanup() {
    if [[ -n "$pid" ]]; then
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
    rm -rf "$tmp"
}
trap cleanup EXIT
# 独立副本避免改动用户的存档、语言设置和工程导入缓存。
mkdir -p "$tmp/project" "$tmp/home"
cp -R frontend_gd/{assets,locales,scenes,scripts,project.godot,export_presets.cfg} "$tmp/project/"
if [[ "$mode" == "--check" || "$mode" == "--proto" ]]; then
    if [[ "$mode" == "--check" ]]; then
        (cd backend && go build -o "$tmp/ccf" .)
    fi
    (cd backend && go build -o "$tmp/protocheck" ./cmd/protocheck)
    cp -R tools/godot "$tmp/project/checks"
elif [[ "$mode" != "--pack" ]]; then
    exit 2
fi
export HOME="$tmp/home"
cd "$tmp/project"
"$godot" --headless --log-file "$tmp/editor.log" --path "$tmp/project" --editor --quit > "$tmp/import.log" 2>&1 || { cat "$tmp/import.log"; exit 1; }
if [[ "$mode" != "--pack" ]]; then
    (cd "$tmp" && ./protocheck write)
    CCF_CHECK_DIR="$tmp" "$godot" --headless --log-file "$tmp/codec.log" --path "$tmp/project" --script res://checks/protocol.gd 2>&1 | tee "$tmp/protocol.log"
    if grep -E 'SCRIPT ERROR|ERROR:' "$tmp/import.log" "$tmp/protocol.log"; then exit 1; fi
    (cd "$tmp" && ./protocheck verify)
    if [[ "$mode" == "--proto" ]]; then exit 0; fi
fi
"$godot" --headless --log-file "$tmp/pack.log" --path "$tmp/project" --export-pack Desktop "$tmp/demo.pck" > "$tmp/export.log" 2>&1 || { cat "$tmp/export.log"; exit 1; }
cd "$tmp"
if grep -E 'SCRIPT ERROR|ERROR:' import.log export.log; then exit 1; fi
# 交付包只含游戏内容，测试包额外带无头检查场景。
if [[ "$mode" == "--pack" ]]; then
    "$godot" --headless --log-file "$tmp/player.log" --main-pack "$tmp/demo.pck" --quit-after 60 2>&1 | tee run.log
    if grep -E 'SCRIPT ERROR|ERROR:' run.log; then exit 1; fi
    mkdir -p "$root/build"
    cp demo.pck "$root/build/ccf.pck"
    echo "$root/build/ccf.pck"
    exit 0
fi
# 由内核分配空闲端口，绝不连接用户已经启动的服务。
./ccf -addr 127.0.0.1:0 > server.log 2>&1 &
pid=$!
for ((i=0; i<100; i++)); do
    if grep -q '^ws://' server.log; then break; fi
    kill -0 "$pid" 2>/dev/null || { cat server.log; exit 1; }
    sleep 0.05
done
CCF_TEST_WS=$(grep '^ws://' server.log)
export CCF_TEST_WS
"$godot" --headless --log-file "$tmp/player.log" --main-pack "$tmp/demo.pck" --quit-after 6000 res://checks/smoke.tscn 2>&1 | tee run.log
if grep -E 'SCRIPT ERROR|ERROR:' run.log; then exit 1; fi
grep -q '^CCF_SMOKE_OK' run.log
grep -q '^CCF_ROOMS_OK' run.log
grep -q '^CCF_MATCH_OK' run.log
grep -q '^CCF_HEARTBEAT_OK' run.log
