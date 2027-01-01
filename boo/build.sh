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
    # Local and debug symbols carry the build machine's paths; drop them from what we hand out.
    plugin="$stage/Boo.app/Contents/PlugIns/DockTilePlugin.plugin"
    strip -S -x "$stage/Boo.app/Contents/MacOS/boo" "$plugin/Contents/MacOS/DockTilePlugin"
    codesign --force --sign - --preserve-metadata=entitlements,flags "$plugin"
    cp LICENSE "$stage/Boo.app/Contents/Resources/LICENSE.txt"
    codesign --force --sign - --preserve-metadata=entitlements,flags "$stage/Boo.app"
    codesign --verify --deep --strict "$stage/Boo.app"
    ln -s /Applications "$stage/Applications"
    mkdir "$stage/.background"
    swift boo/make-dmg-background.swift "$stage/.background/1x.png" 1
    swift boo/make-dmg-background.swift "$stage/.background/2x.png" 2
    tiffutil -cathidpicheck "$stage/.background/1x.png" "$stage/.background/2x.png" \
        -out "$stage/.background/background.tiff" 2>/dev/null
    rm "$stage/.background/1x.png" "$stage/.background/2x.png"
    cp "$stage/Boo.app/Contents/Resources/Boo.icns" "$stage/.VolumeIcon.icns"

    if [ -e /Volumes/Boo ]; then
        echo "Eject the mounted Boo disk first" >&2
        exit 1
    fi
    # Finder stores the window layout on the volume, so set it on a writable image first.
    work=$(mktemp -d)
    hdiutil create -quiet -volname Boo -srcfolder "$stage" -fs HFS+ -format UDRW "$work/rw.dmg"
    disk=$(hdiutil attach -readwrite -noverify -noautoopen "$work/rw.dmg" | grep -o '/Volumes/.*')
    SetFile -a C "$disk"
    # A tiling window manager would resize the window, and Finder would save that size.
    if command -v yabai >/dev/null; then
        yabai -m rule --add label=boo-dmg app='^Finder$' title='^Boo$' manage=off || true
    fi
    osascript - "$(basename "$disk")" <<'APPLESCRIPT'
on run argv
    tell application "Finder"
        tell disk (item 1 of argv)
            open
            set current view of container window to icon view
            set toolbar visible of container window to false
            set statusbar visible of container window to false
            set bounds of container window to {200, 120, 860, 548}
            set options to icon view options of container window
            set arrangement of options to not arranged
            set icon size of options to 128
            set text size of options to 13
            set background picture of options to file ".background:background.tiff"
            set position of item "Boo.app" of container window to {170, 200}
            set position of item "Applications" of container window to {490, 200}
            close
            open
            delay 1
            close
        end tell
    end tell
end run
APPLESCRIPT
    if command -v yabai >/dev/null; then yabai -m rule --remove boo-dmg || true; fi
    sync
    hdiutil detach -quiet "$disk"
    hdiutil convert -quiet -ov "$work/rw.dmg" -format UDZO -o macos/build/Boo.dmg
    rm -rf "$stage" "$work"
    echo "Packaged macos/build/Boo.dmg"
fi
