#!/bin/sh
# Build Boo. `boo/build.sh install` also copies it to /Applications/Boo.app;
# `boo/build.sh dmg` packages it as macos/build/Boo.dmg.
set -eu
cd "$(dirname "$0")/.."
zig build -Demit-macos-app=false -Doptimize=ReleaseFast
xcodebuild -quiet -project macos/Boo.xcodeproj -scheme Boo -configuration ReleaseLocal SYMROOT="$PWD/macos/build" build
if [ "${1:-}" = install ]; then
    rm -rf /Applications/Boo.app
    cp -R macos/build/ReleaseLocal/Boo.app /Applications/Boo.app
    echo "Installed /Applications/Boo.app"
fi
if [ "${1:-}" = dmg ]; then
    stage=$(mktemp -d)
    cp -R macos/build/ReleaseLocal/Boo.app "$stage/"
    cp LICENSE "$stage/LICENSE.txt"
    ln -s /Applications "$stage/Applications"
    hdiutil create -quiet -ov -volname Boo -srcfolder "$stage" -format UDZO macos/build/Boo.dmg
    rm -rf "$stage"
    echo "Packaged macos/build/Boo.dmg"
fi
