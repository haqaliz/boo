# Developing Boo

You need Zig 0.17.1, Xcode with the Metal Toolchain, and `gettext`.

```sh
boo/build.sh                 # core and app (add `install` to copy to /Applications)
zig build test               # core tests
zig build test-lib-vt        # library tests
xcodebuild -project macos/Boo.xcodeproj -scheme Boo -configuration Debug \
  SYMROOT="$PWD/macos/build" -skip-testing BooUITests test
```

Run `zig build` once before the app tests. Where things live and the rules for changing them
are in [CLAUDE.md](CLAUDE.md).

## Fixes from Ghostty

Upstream no longer merges. Check its security advisories and crash fixes after each release,
apply them with the names rewritten, and run both test suites:

```sh
git fetch upstream main --no-tags
git format-patch -1 --stdout <commit> | sed 's/Ghostty/Boo/g; s/ghostty/boo/g; s/GHOSTTY/BOO/g' | git apply --3way
```
