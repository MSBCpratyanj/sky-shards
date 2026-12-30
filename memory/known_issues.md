# Known issues

No `TODO` or `FIXME` marks exist in the code. This list comes from the documents and from reading the code.

## Open problems

| Problem | Where | Source |
|---|---|---|
| The crate has no function | `data/parts.json` | `docs/BUILDING.md` |
| A very fast camera swing past a corner can jump up to 1 m | `player_camera.gd` | `docs/VISUAL_OVERHAUL.md` 5 |
| A pin can cover the name of an island on the map of the whole sky | `hud_map.gd` | pictures |
| The light over a followed place is pale against a bright sky | `map_beam.gd` | pictures |
| Help obscures creature prompts | `hud.gd` | [QA-01](../docs/qa/c281223/README.md#qa-01) |
| Quest tracker covers the species label at 140% | `hud.gd` | [QA-02](../docs/qa/c281223/README.md#qa-02) |
| Pickup numbers cover the next row of counters | `hud.gd` | [QA-03](../docs/qa/c281223/README.md#qa-03) |
| Condition and Skills disagree by one on health or stamina | `hud_creatures.gd` | [QA-04](../docs/qa/c281223/README.md#qa-04) |
| Grove foliage blocks the camera in the docking test | `player_camera.gd` | [QA-05](../docs/qa/c281223/README.md#qa-05) |
| A renderer chosen in the menu lasts only until the game is closed | `hud_menu.gd` | `docs/VISUAL_OVERHAUL.md` 8 |
| The GT 730 with OpenGL lost a quarter of its speed with the large islands (low: 37 fps) | land, trees | `docs/PERFORMANCE_BASELINE.md` |
| One small opening in the mountain of the Hollow shows daylight inside the hall | `tools/world/hollow.py` | seen in pictures |
| Lakes are opaque: one swims on top, there is no diving. The pool in the cave of the Hollow is waded through | `player.gd` | `docs/WORLD.md` |
| "Too many instances" messages in the log with OpenGL on some islands, without visible effect | `berries.gdshader` | log |
| About 50 fps with 12 creatures close to the camera (medium, UHD 770), below the target of 60 | creatures | `docs/PERFORMANCE_BASELINE.md` |
| High (16.5 fps) and Ultra (about 10 fps before the last change) are not playable on the UHD 770; they are for dedicated cards | presets | `docs/PERFORMANCE_BASELINE.md` |

## Risks

- A home of save version 4 cannot be opened by an older package. The old file stays as `home_version_<number>.json`.
- Falling puts 20% of every inventory entry into a bag, also of things added later, except things for the hand.
- Changing `seed`, `grows` or the order of random calls of an island moves its props: gathered things are remembered by place.

## Technical limits

- OpenGL allows about 256 per-instance shader values: add no new ones.
- Godot can exit with 0 in spite of script errors: read the log.
- SDFGI is off on Intel graphics (white surfaces).
- Animations are calculated and simpler than handmade ones.
- Models differ from the concept art in some places, listed in `docs/CREATURES.md`, "Test results and limits".
- Binary assets are in git without LFS, so the repository grows with each new model build, and by about 260 MB with each
  packed game in `play/`. Put a new one there only when the user asks.

## Not tested

- High and Ultra on a modern graphics card; displays above 60 Hz.
- The package on another PC. It is not signed, so Windows shows a warning.
- Hours of real play: prices, damage, taming times, hunger and the amounts of fruit and loot may need tuning.
- The map while the anchor pulls or while gliding.

## Outdated texts

| Text | Correct |
|---|---|
| `docs/VISUAL_OVERHAUL.md` 4: `building.gd` and `block_*` | marked there as old; see `docs/BUILDING.md` |
| `docs/reference/EXPANSION_SPEC.md`: 68 and 47 fps | measured baseline: 72 and 49.7 (`docs/PERFORMANCE_BASELINE.md`) |

## Technical improvements that nobody has planned

- No CI: tests are started by hand. No root `README.md` and no license file for the project.
