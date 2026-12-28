#!/bin/sh
# Makes a release from the newest entry in CHANGELOG.md.
#   sh mac/release.sh           builds dist/afterthought.dmg (for new people) and dist/afterthought.zip (what the app updates itself with)
#   sh mac/release.sh publish   also puts them on GitHub, which is when everyone's app offers the update
set -eu
cd "$(dirname "$0")/.."
REPO="$(sed -n "s#.*https://github.com/\([^/]*/[^/]*\)/releases'.*#\1#p" update.js)"
VERSION="$(sed -n 's/^## \([0-9]*\.[0-9]*\.[0-9]*\) .*/\1/p' CHANGELOG.md | head -1)"
[ -n "$REPO" ] && [ -n "$VERSION" ] || { echo "Need the releases address in update.js and a '## 1.2.3 - date' entry in CHANGELOG.md." >&2; exit 1; }
if [ "${1:-}" = publish ] && gh release view "v$VERSION" --repo "$REPO" >/dev/null 2>&1; then
  echo "v$VERSION is already out. Add a new entry to the top of CHANGELOG.md first." >&2; exit 1
fi

node test.js
rm -rf dist; mkdir -p dist/image
sh mac/build.sh "$PWD/dist/image/afterthought.app"
codesign --verify --deep --strict dist/image/afterthought.app
ditto -c -k --keepParent dist/image/afterthought.app dist/afterthought.zip
ln -s /Applications dist/image/Applications
hdiutil create -quiet -volname afterthought -srcfolder dist/image -format UDZO dist/afterthought.dmg
rm -rf dist/image
cp CHANGELOG.md dist/
awk '/^## /{n++; next} n==1' CHANGELOG.md > dist/notes.md

if [ "${1:-}" = publish ]; then
  gh release create "v$VERSION" dist/afterthought.dmg dist/afterthought.zip dist/CHANGELOG.md --repo "$REPO" --title "afterthought $VERSION" --notes-file dist/notes.md --latest
  echo "Published $VERSION to https://github.com/$REPO/releases/latest"
else
  echo "Built $VERSION in dist/. Nothing was published; run: sh mac/release.sh publish"
fi
