#!/bin/sh
# Build dist/DaylightPullRange-<version>.zip: the add-on folder as players install it
# (TOC, Lua, bundled libraries, media, LICENSE), with @project-version@ filled in.
set -e
cd "$(dirname "$0")/.."
VERSION="${1:?usage: tools/package.sh <version>}"
NAME=DaylightPullRange
OUT="dist/$NAME"
mkdir -p dist
[ -d "$OUT" ] && mv "$OUT" "${TMPDIR:-/tmp}/$NAME-old-$$"
mkdir -p "$OUT/media"
cp "$NAME.toc" Core.lua LICENSE "$OUT/"
cp -R Libs "$OUT/"
cp media/icon.png "$OUT/media/"
sed -i.bak "s/@project-version@/$VERSION/" "$OUT/$NAME.toc" && rm -f "$OUT/$NAME.toc.bak"
( cd dist && rm -f "$NAME-$VERSION.zip" && zip -qr "$NAME-$VERSION.zip" "$NAME" )
echo "dist/$NAME-$VERSION.zip"
