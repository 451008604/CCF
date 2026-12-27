#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
creator=${COCOS_BIN:-/Applications/Cocos/Creator/3.8.8/CocosCreator.app/Contents/MacOS/CocosCreator}
tmp=$(mktemp -d "/tmp/ccf-cocos.XXXXXXXX")
tmp=$(cd "$tmp" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/frontend"
cp -R frontend/{assets,settings,package.json,package-lock.json,tsconfig.json,node_modules} "$tmp/frontend/"
scene=$(node -p "JSON.parse(require('fs').readFileSync('frontend/assets/Main.scene.meta')).uuid")
# Creator 的命令行构建成功也可能返回 36，必须继续检查生成的资源并运行网页。
code=0
"$creator" --project "$tmp/frontend" --build "platform=web-desktop;debug=true;buildPath=project://build;startScene=$scene" > "$tmp/build.log" 2>&1 || code=$?
if [[ "$code" != 0 && "$code" != 36 ]] || ! grep -q 'build Task (web-desktop) Finished' "$tmp/build.log"; then
    grep -m 5 -E " - error:|Error:" "$tmp/build.log" || true
    tail -60 "$tmp/build.log"
    exit 1
fi
"$tmp/frontend/node_modules/.bin/tsc" --noEmit --skipLibCheck -p "$tmp/frontend"
python3 tools/check-cocos.py "$tmp/frontend/build/web-desktop"
