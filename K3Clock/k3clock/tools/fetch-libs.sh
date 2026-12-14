#!/bin/sh
# Fetch only the upstream Lua modules used by the desktop regression harness.
set -eu
target=${1:?Usage: fetch-libs.sh target-directory [v2026.07.1|v2023.10]}
release=${2:-v2026.07.1}
case "$release" in
    v2026.07.1) base=6e4bc81af4e04f78d81677a323a780a71b29702a ;;
    v2023.10) base=16a856a637421dc23956ab89925c46a113c5291a ;;
    *) exit 2 ;;
esac
mkdir -p "$target/ffi" "$target/frontend/device" "$target/frontend/ui/widget/container"
for file in device/key ui/time ui/uimanager ui/widget/eventlistener ui/widget/widget ui/widget/container/widgetcontainer ui/geometry ui/event optmath; do
    curl -fsSL --retry 2 "https://raw.githubusercontent.com/koreader/koreader/$release/frontend/$file.lua" -o "$target/frontend/$file.lua"
done
curl -fsSL --retry 2 "https://raw.githubusercontent.com/koreader/koreader-base/$base/ffi/blitbuffer.lua" -o "$target/ffi/blitbuffer.lua"
