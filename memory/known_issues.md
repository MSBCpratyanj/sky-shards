# Known issues

No `TODO` or `FIXME` marks exist in the code. This list comes from the documents and from reading the code.

## Open problems

| Problem | Where | Source |
|---|---|---|
| A very fast camera swing past a corner can jump up to 1 m | `player_camera.gd` | `docs/VISUAL_OVERHAUL.md` 5 |
| A pin can cover the name of an island on the map of the whole sky | `hud_map.gd` | pictures |
| The light over a followed place is pale against a bright sky | `map_beam.gd` | pictures |
| The GT 730 with OpenGL lost a quarter of its speed with the large islands (low: 37 fps) | land, trees | `docs/PERFORMANCE_BASELINE.md` |
| Lakes are opaque from above; the depth is only seen by diving. Of the mounts and friends only Reedhopper, Thornmaw, Stormshell, Wyrmcoil and Dewbell dive, the others stay at the surface. The pool in the cave of the Hollow is waded through | `player.gd`, `underwater.gd` | `docs/WORLD.md` |
| The very first dive has one long frame: 57 ms (UHD 770, Vulkan) or 105 ms (GT 730, OpenGL), measured on a busy PC; it was 0.15 s and 1.9 s | `underwater.gd` | `shot_water.gd --show=first`, 30 December 2026 |
| "Too many instances" messages in the log with OpenGL on some islands, without visible effect | `berries.gdshader` | log |
| About 50 fps with 12 creatures close to the camera (medium, UHD 770), below the target of 60 | creatures | `docs/PERFORMANCE_BASELINE.md` |
| Video memory with 12 kinds of creatures in view is 588 MB (361 MB without them) since the new models | textures of 2048 | `docs/PERFORMANCE_BASELINE.md` |
| Speed of the new models on the GT 730 with OpenGL is not measured | creatures | - |
| Another program on this PC sometimes locks asset files while they are written ("Invalid argument"); a creature then has a new texture on an old body, which no test notices. `kit.py` and `fill_gaps.py` now wait; look at the picture after each `--full` | `tools/creatures` | 31 December 2026 |
| High (16.5 fps) and Ultra (about 10 fps before the last change) are not playable on the UHD 770; they are for dedicated cards | presets | `docs/PERFORMANCE_BASELINE.md` |
| Many lit parts of the far isles in one view cost about 4 ms by night on the UHD 770 (seven lights) | `outer/goods.gd` | `docs/ISLE_GOODS.md` |
| In dense places of Thousand Petals and the jungle isle single frames are slow (lowest 1 %: 46 and 53 fps; average above 60) | `outer/` isles | `docs/PERFORMANCE_BASELINE.md` |

## Risks

- A home of save version 4 cannot be opened by an older package. The old file stays as `home_version_<number>.json`.
- Falling puts 20% of every inventory entry into a bag, also of things added later, except things for the hand.
- Changing `seed`, `grows` or the order of random calls of an island moves its props: gathered things are remembered by place.

## Technical limits

- Godot measures `visibility_range` to the middle of a mesh's bounds. Levels of detail of one thing need the same
  `custom_aabb`, or from some places none of them is drawn (walls of the Hollow were missing at one distance).
- Beyond the shadow distance the sun reaches the inside of closed rooms: cave shaders take it out themselves.
- OpenGL allows about 256 per-instance shader values: add no new ones.
- Godot can exit with 0 in spite of script errors: read the log.
- SDFGI is off on Intel graphics (white surfaces).
- Animations are calculated and simpler than handmade ones.
- Models differ from the concept art in some places, listed in `docs/CREATURES.md`, "Test results and limits".
- Binary assets are in git without LFS, so the repository grows with each new model build, and by the size of the package (395 MB
  on 31 December 2026) with each packed game in `play/`. Put a new one there only when the user asks.

## Not tested

- High and Ultra on a modern graphics card; displays above 60 Hz.
- The package on another PC. It is not signed, so Windows shows a warning.
- Hours of real play: prices, damage, taming times, hunger and the amounts of fruit and loot may need tuning.
- Bosses played by a person: a scripted player beats all six in Cozy, Standard and Hard (`test_bosses.gd --mode=`), which says little about how hard they feel.
- A long-played older home. Tested: one of version 2 with houses on three islands (`test_old_home.gd`), an early real one without friends or buildings, and one made with build `8fce8b2` (`test_release_home.gd`).
- How everything sounds: nobody has listened to it.
- The map while the anchor pulls or while gliding.

## Outdated texts

| Text | Correct |
|---|---|
| `docs/VISUAL_OVERHAUL.md` 4: `building.gd` and `block_*` | marked there as old; see `docs/BUILDING.md` |
| `docs/reference/EXPANSION_SPEC.md`: 68 and 47 fps | measured baseline: 72 and 49.7 (`docs/PERFORMANCE_BASELINE.md`) |

## Technical improvements that nobody has planned

- No CI: tests are started by hand. No license file for the project.
