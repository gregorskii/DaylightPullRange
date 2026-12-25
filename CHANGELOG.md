# Changelog

## [0.1.7-alpha] - 2026-12-25

- **Simpler settings:** four cards (Nameplates, Nearby window, Warnings, General) instead of six;
  rows that only matter for another choice stay hidden until they do (the dot's position and size
  with the line marker, the glow strength, which sound). The glow and the sound share one "where".
- **Nearby window, Fade while flying** (on to start): on a flying mount or a flight path it fades
  to its faded opacity, and comes back when you land.
- **Nearby window, Opacity & fade:** Daylight UI's own fade, as on its frames: always, fade out of
  combat, in combat or until mouseover, with the faded opacity, delay and mouseover.

## [0.1.6-alpha] - 2026-12-24

- **Fixed:** in a dungeon fight a mob right in front of you could read **30+**. When the game
  stops answering range checks, a mob in the fight now keeps its swords without a distance
  instead of a made-up one, and a mob that isn't fighting isn't guessed at.
- **`/dui pull debug`:** prints what the game answers about your target's range, for bug reports.
- Release zips are now named `DaylightPullRange-<version>-forever.zip`.

## [0.1.5-alpha] - 2026-12-22

- **Nearby window, Order:** **Nearest** (the new default: every mob by distance, fighting or not)
  or **Closest to pulling** (the old order: fewest yards to spare first, then the fight). The
  folded summary and the warnings still go by the mob you're closest to pulling.

## [0.1.4-alpha] - 2026-12-22

- **Where** for the alert sound and the screen edge glow: anywhere, or only in dungeons and raids.

- **Adds in a fight:** the close-to-pulling warnings (growing orb, on-screen warning, edge glow,
  Proc Alert flare) now also speak while you're fighting, for a mob that would add. **In a fight**
  picks how: red only (inside its radius, the default), yellow and red, or off.

## [0.1.3-alpha] - 2026-12-22

- **Gap from the bar:** a setting for the space between the health bar and the orb or dot.

- **Fixed:** the screen edge glow stopped short of the top of the screen (on Macs with a notch, and
  under bars along the edges like Daylight UI's top strip): it now covers the whole screen and
  draws over them.

## [0.1.2-alpha] - 2026-12-22

- **Close to pulling** (out of a fight, mobs not fighting yet): the nameplate orb grows in yellow and
  more in red, and a big **warning** near the top of the screen shows the closest mob you're about
  to pull (`PULL`, `edge` or the yards left) with its name. The **screen's edges glow** yellow as
  you near a mob and red, breathing, inside its radius (strength adjustable). Optionally, Daylight
  UI's **Proc Alert** flare shows while you're inside. Each can be turned off; the warning moves
  with `/dui unlock`.

## [0.1.1-alpha] - 2026-12-22

- **Fixed:** the nameplate orb or swords could sit over Daylight UI's own pieces beside the bar,
  such as the health % or threat % that appear in a fight. The marker now measures what's showing
  on its side (health and threat %, level, raid marker, quest mark, elite dragon, target arrow) and
  steps past it.

## [0.1.0-alpha] - 2026-12-22

First release.

- **Nameplate markers:** a see-through orb in Daylight UI's look on every enemy nameplate, green
  when you're clear of its aggro radius, yellow near the edge, red inside it (the glow breathes in
  danger), with the distance in yards beside it. Flat dot and line styles too.
- **In a fight:** Daylight UI's crossed swords in place of the orb, red when the mob is fighting you
  or your group, grey when it's someone else's (a mob already fighting won't come for you).
- **Nearby window:** the unpulled mobs you're closest to pulling, sorted by yards to spare, for
  creeping past packs in a dungeon. Shows elites, lists the mobs already on you after them (swords and distance), folds to one line, and
  moves with `/dui unlock`.
- **Tooltips:** the mob's aggro radius and your distance on Daylight UI's tooltips.
- **Alert:** an optional sound (raid warning or map ping) when you step inside an unpulled mob's
  aggro radius.
- **`/dui pull`** shows or hides the Nearby window; `fold` and `options` too.
- Safe in a fight: values the game hides from addons mid-fight count as unknown instead of
  erroring.
- **Settings** in Daylight UI's options: marker style, position and size, colors (Daylight UI's,
  bright, colorblind), the yellow margin, an earlier warning when mounted, combat and city pauses.
- Standalone: LibRangeCheck-3.0 is bundled. If AggroRange is installed too, its nameplate orbs can
  be turned off while these show.
