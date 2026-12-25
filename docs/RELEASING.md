# Releasing

1. Update `CHANGELOG.md`: move *Unreleased* into a new `## [x.y.z] - YYYY-MM-DD` section.
2. Check: `tests/run.sh`, `luacheck .`, and a run in the game (`tools/install.sh`).
3. Commit, then tag and push: `git tag vX.Y.Z && git push origin main vX.Y.Z`.
4. The **Release** workflow tests, builds `DaylightPullRange-X.Y.Z-forever.zip` (version filled in) and
   makes the GitHub release with the changelog's notes.
5. **CurseForge** (by hand, as for BiS Path: Forever isn't a game version the packagers know):
   upload the zip from the GitHub release.
   - Project name: **Pull Range (DaylightUI Plugin)**, the `.toc` Title (Daylight UI's naming rule)
   - Game version: **Forever** (the current client)
   - Release type: Release (CurseForge lists a project only once it has one)
   - Relations: **Required dependency** on Daylight UI; **Optional** on AggroRange
   - Changelog: the version's section from `CHANGELOG.md` (`tools/notes.sh X.Y.Z`)
   - Description: `docs/CURSEFORGE.md` (paste into CurseForge's markdown editor)
   - Images: `docs/media/icon-400.png` as the avatar, and the screenshots in
     `docs/media/screenshots/` for the gallery (plate, swords, nearby, nearby-folded, settings)

`tools/package.sh X.Y.Z` builds the same zip locally into `dist/`.

Once the CurseForge project exists, add its ID to the `.toc` as `## X-Curse-Project-ID`.

## Third-party code

`Libs/` holds LibStub (public domain), CallbackHandler-1.0 (Ace3, BSD-style) and LibRangeCheck-3.0 (MIT),
unchanged. Update them by copying newer releases over the folders.
