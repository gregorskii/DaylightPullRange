#!/bin/sh
# Copy the add-on into the WoW Forever AddOns folder (its own files only), version "dev".
set -e
cd "$(dirname "$0")/.."
DEST="${WOW_FOREVER_ADDONS:-/Applications/World of Warcraft/_forever_/Interface/AddOns}/DaylightPullRange"
mkdir -p "$DEST"
rsync -a --delete --include='DaylightPullRange.toc' --include='Core.lua' --include='LICENSE' \
    --include='Libs/***' --include='media/***' --exclude='*' ./ "$DEST/"
sed -i.bak "s/@project-version@/dev/" "$DEST/DaylightPullRange.toc" && rm -f "$DEST/DaylightPullRange.toc.bak"
echo "installed to $DEST"
