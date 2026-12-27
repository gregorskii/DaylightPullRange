# Pull Range (DaylightUI Plugin)

**See how close you can get before a mob pulls, drawn in Daylight UI's look.** For WoW Forever.

Made for creeping through dungeons and around packs: every enemy nameplate shows how close you are to its aggro radius, and the **Nearby** window lists the mobs you're closest to pulling.

## What you get

**On every enemy nameplate**
- A see-through orb: **green** when you're clear of the mob's aggro radius, **yellow** near the edge, **red** inside it (its glow pulses in danger).
- Your distance beside it, in the same color (`28-31`).

**In a fight**
- Daylight UI's crossed swords replace the orb: **red** when the mob is fighting you or your group, **grey** when it's fighting someone else (a mob that's already fighting won't come for you just for walking past).

**The Nearby window**
- Every mob near you, nearest first (the ones fighting you marked with swords), or, with Order: Closest to pulling, the ones you could still pull **sorted by yards to spare**: an elite pack at 30 yards can sit above a grey mob at 15.
- `+6 yd` when you have room, `edge` when you're right at it, `PULL` when you're inside.
- Elites are marked. Mobs already fighting you come after, with Daylight UI's swords and their distance, and the header counts them, so mid-fight the packs you could still add stay on top.
- A click on the header folds it to one line (still showing the closest mob). Move it with `/dui unlock`.

**Close to pulling** (a new pull, or an add in a fight)
- The orb grows as you near a mob's aggro radius, more in red.
- A big warning near the top of the screen names the closest mob you're about to pull, with `PULL`, `edge` or the yards you have left. Move it with `/dui unlock`.
- The edges of the screen glow yellow as you near a mob, and red, breathing, once you're inside.
- An **arrow around your character** (or a soft glow on Healer Auras' ring, or both) pointing at the mob you're about to pull, in its yellow or red. In dungeons, where the game won't tell add-ons where a nameplate is, a line from you to the mob instead.
- Optionally, Daylight UI's Proc Alert flare around your character while you're inside.
- In a fight, the same warnings catch adds: red only by default (you've stepped inside another pack's radius), or yellow and red, or off.

**And**
- The aggro radius and your distance on mob tooltips.
- An optional sound when you step inside a mob's aggro radius (once, not again until you've been clear a few seconds, never mid-fight).
- `/dui pull` shows or hides the Nearby window (also `fold` and `options`), handy in a macro.

## Settings

`/dui` → **Plugins → Pull Range**: marker style (orb, flat dot or line), position, size, distance text, colors (Daylight UI's, bright or colorblind), neutral mobs, the swords, the Nearby window, the alert, the close-to-pulling warnings (bigger orb, on-screen warning, edge glow and its strength, Proc Alert flare), the yellow margin, an earlier warning when mounted, the arrow (look, distance, size), and whether to show in a fight and in cities. A live preview at the top switches between the nameplates, the arrow, the Nearby window and the warning.

## How it works

The aggro radius follows the Classic rules: 20 yards at your level, 1.5 more for each level the mob is above you (up to 45), one less for each level below (down to 5), 30 for a boss. Mind Soothe takes 10 off; stealth cuts it to about 40%.

It's an estimate, so give yourself a margin; that's what yellow is for. The game only measures range to mobs with a nameplate (enemy nameplates on, within about 41 yards), and only as a bracket, so distances read like `25-28`.

## Requirements

- **Daylight UI** (required)
- Plate markers need Daylight UI's **Nameplates** module. The Nearby window and tooltips work without it.
- [AggroRange](https://www.curseforge.com/wow/addons/aggrorange) isn't needed. If you use it too, Pull Range can turn its nameplate orbs off while its own markers show.

This is an **alpha**: please report anything odd on [GitHub](https://github.com/gregorskii/DaylightPullRange/issues).

## Credits

Bundles [LibRangeCheck-3.0](https://www.curseforge.com/wow/addons/librangecheck-3-0) (MIT), LibStub (public domain) and CallbackHandler-1.0 (Ace3, BSD-style). Inspired by AggroRange. Licensed GPL-3.0.
