#!/bin/sh
# Render the direction arrow (media/pointer.png): a white chevron pointing up, drawn at 4x and shrunk
# for soft edges, with a faint glow under it. The game tints and turns it. PNG32 for WoW.
set -e
cd "$(dirname "$0")/.."
magick -size 256x256 xc:none \
    \( -size 256x256 xc:none -fill white -draw "polygon 128,40 214,196 128,150 42,196" -blur 0x14 -channel A -evaluate multiply 0.55 +channel \) -composite \
    -fill white -draw "polygon 128,40 214,196 128,150 42,196" \
    -resize 64x64 -depth 8 PNG32:media/pointer.png
echo "pointer: media/pointer.png"
# The direction glow (media/pointer-glow.png): a soft arc of light, bulging up (the way it faces),
# for a glow on the ring toward the mob.
magick -size 512x256 xc:none -fill none -stroke white -strokewidth 46 -draw "arc 56,96 456,496 235,305" \
    -blur 0x22 -resize 128x64 -depth 8 PNG32:media/pointer-glow.png
echo "pointer: media/pointer-glow.png"
# The tether (media/pointer-tether.png): a line from you to the mob, clear at your end and solid at
# the mob's, for where the game won't tell add-ons where a nameplate is (dungeons).
magick -size 16x256 gradient:none-white -rotate -90 -channel A -evaluate pow 1.4 +channel -resize 256x16\! -depth 8 PNG32:media/pointer-tether.png
echo "pointer: media/pointer-tether.png"
