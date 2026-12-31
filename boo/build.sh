#!/bin/sh
# Build Boo. `boo/build.sh install` also copies it to /Applications/Boo.app.
set -eu
cd "$(dirname "$0")/.."
zig build -Demit-macos-app=false -Doptimize=ReleaseFast
xcodebuild -quiet -project macos/Ghostty.xcodeproj -scheme Ghostty -configuration ReleaseLocal SYMROOT="$PWD/macos/build" build
if [ "${1:-}" = install ]; then
    rm -rf /Applications/Boo.app
    cp -R macos/build/ReleaseLocal/Ghostty.app /Applications/Boo.app
    echo "Installed /Applications/Boo.app"
fi
