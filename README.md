<p align="center"><img src="docs/media/icon-512.png" width="128" alt="Pull Range icon"></p>

# Pull Range (DaylightUI Plugin)

How close you can get before a mob pulls, drawn in [Daylight UI](https://www.curseforge.com/wow/addons/daylight-ui)'s
look. For WoW Forever.

<p align="center">
  <img src="docs/media/screenshots/plate.png" width="420" alt="An orb and its distance beside an enemy nameplate">
  <img src="docs/media/screenshots/nearby.png" width="300" alt="The Nearby window">
</p>

## What it shows

- **On every enemy nameplate:** a see-through orb, green when you're clear of the mob's aggro
  radius, yellow near the edge, red inside it, with your distance beside it (`28-31`). The glow
  breathes in danger.
- **In a fight:** Daylight UI's crossed swords take the orb's place, red when the mob is fighting
  you or your group, grey when it's fighting someone else (a mob that's already fighting won't come
  for you just for walking past).
- **The Nearby window:** the unpulled mobs you're closest to pulling, for creeping through a
  dungeon. Sorted by yards to spare, not distance, so an elite pack at 30 yards can sit above a grey
  at 15. `PULL` once you're inside, `edge` when you're right at it. Elites are marked, the header
  counts the mobs on you (listed after the ones you could still pull, with Daylight UI's swords and their distance), a click on the header folds it to one line, and it moves with
  `/dui unlock`.
- **On mob tooltips:** the aggro radius and how far away you are.
- **Close to pulling (a new pull, or an add in a fight):** the orb grows as you near a mob, and a big warning near
  the top of the screen names the closest mob you're about to pull, with `PULL`, `edge` or the
  yards left (moves with `/dui unlock`). The screen's edges glow yellow, then red and breathing
  once you're inside; Daylight UI's Proc Alert flare can show too. In a fight they catch adds: red
  only by default, or yellow and red, or off.
- **An alert (optional):** one sound when you step inside an unpulled mob's aggro radius, for when
  your eyes are on the pack, not the plates.

`/dui pull` shows or hides the Nearby window (`/dui pull fold`, `/dui pull options`), handy in a
macro.

## The aggro radius

The Classic rules: 20 yards at your level, 1.5 more per level the mob is above you (up to 45), one
less per level below (down to 5), 30 for a boss. Mind Soothe takes 10 off; stealth cuts it to about
40%. "Yellow margin" and "Earlier warning when mounted" in the settings move where yellow and red
start.

The game only measures range to a mob with a nameplate (enemy nameplates on, within about 41
yards), and only as a bracket, so distances read like `25-28`.

## Settings

<p align="center"><img src="docs/media/screenshots/settings.png" width="640" alt="Pull Range's settings in Daylight UI"></p>

`/dui`, then **Plugins → Pull Range**: marker style (orb, flat dot, line), position, size,
distance text, colors (Daylight UI's, bright, colorblind), neutral mobs, the swords, the Nearby
window, the alert, the yellow margin, mounted warning, and whether to show in a fight and in
cities.

## Install

Needs **Daylight UI**. [AggroRange](https://www.curseforge.com/wow/addons/aggrorange) isn't needed;
if it's installed too, its nameplate orbs can be turned off while these show.

For development, `tools/install.sh` copies the add-on into the game.

## Development

- `tests/run.sh`: offline tests (LuaJIT)
- `luacheck .`: lint
- `tools/package.sh X.Y.Z`: the release zip in `dist/`
- `tools/make_icon.sh`: icons from `docs/media/icon.svg`
- Releasing: [docs/RELEASING.md](docs/RELEASING.md)

## License

GPL-3.0. Bundled libraries keep their own licenses: LibStub (public domain), CallbackHandler-1.0
(Ace3, BSD-style), LibRangeCheck-3.0 (MIT).
