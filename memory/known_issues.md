# Known issues

No `TODO` or `FIXME` marks exist in the code. This list comes from the documents and from reading the code.

## Open problems

| Problem | Where | Source |
|---|---|---|
| The crate has no function | `data/parts.json` | `docs/BUILDING.md` |
| A very fast camera swing past a corner can jump up to 1 m | `player_camera.gd` | `docs/VISUAL_OVERHAUL.md` 5 |
| A renderer chosen in the menu lasts only until the game is closed | `hud_menu.gd` | `docs/VISUAL_OVERHAUL.md` 8 |
| About 50 fps with 12 creatures close to the camera (medium, UHD 770), below the target of 60 | creatures | `docs/PERFORMANCE_BASELINE.md` |
| High (22 fps) and Ultra (17 fps) are not playable on the UHD 770 | presets | same, `docs/VISUAL_OVERHAUL.md` 6 |

## Risks

- **Save version 3:** starting the working copy with a real version 2 home upgrades that file. The package in `build/`
  (version 2) then puts it aside as unreadable. Copy `home.json` before trying the expansion.
- After a migration the old file survives only as `home_backup.json`, and only until the second save, 30 s later.
- Falling costs 20% of every inventory entry, also of things added later.
- Changing `seed`, `grows` or the order of random calls of an island moves its props: gathered things are remembered by place.

## Technical limits

- OpenGL allows about 256 per-instance shader values: add no new ones.
- Godot can exit with 0 in spite of script errors: read the log.
- SDFGI is off on Intel graphics (white surfaces).
- Animations are calculated and simpler than handmade ones.
- Models differ from the concept art in some places, listed in `docs/CREATURES.md`, "Test results and limits".
- Binary assets are in git without LFS (no `.gitattributes`), so the repository grows with each new model build.

## Not tested

- High and Ultra on a modern graphics card; displays above 60 Hz.
- The package on another PC. It is not signed, so Windows shows a warning.
- Hours of real play: prices, damage and taming times may need tuning.

## Outdated texts

| Text | Correct |
|---|---|
| `docs/VISUAL_OVERHAUL.md` 8: "The game has no saving yet" | saving exists, `docs/SAVING.md` |
| `docs/VISUAL_OVERHAUL.md` 4: `building.gd` and `block_*` | marked there as old; see `docs/BUILDING.md` |
| `docs/SAVING.md`: version number "now 2" | 3 in the working copy; update it when the expansion is committed |
| `scripts/building.gd`, comment at `claimed`: "see foes.gd" | that file does not exist; `creatures.gd` sets it |
| `docs/reference/EXPANSION_SPEC.md`: 68 and 47 fps | measured baseline: 72 and 49.7 (`docs/PERFORMANCE_BASELINE.md`) |

## Technical improvements that nobody has planned

- No CI: tests are started by hand. No root `README.md` and no license file for the project.
