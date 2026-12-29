# Completed work

Only what is finished, tested and committed. Work in progress: [current_progress.md](current_progress.md). How things
work is in the linked documents.

## State at commit `a74db95` (29 December 2026)

| Area | Done | Document |
|---|---|---|
| Look | terrain, sky, day and night, 11 surface texture sets, effects, 4 presets, settings menu | `docs/VISUAL_OVERHAUL.md` |
| Player | movement, camera, animated body, health, falling, strike | - |
| Building | 17 parts in wood and stone (5 of them in one style), support rules, doors, lights, build menu | `docs/BUILDING.md` |
| Gathering | wood, stone, crystal, berries, fiber; everything grows back | `docs/ISLANDS.md` |
| Islands | 5 islands that can be pulled home and docked, with their own creatures; a cave on Hollow | `docs/ISLANDS.md` |
| Creatures | 24 species with models and saddles, 15 ways of taming (`tame.way`), growth, breeding, rare variants, skills, equipment, tasks, fights, night visitors | `docs/CREATURES.md` |
| Riding | walking, flying, gliding, climbing, burrowing; three moves for each mount | `docs/CREATURES.md` |
| Crafting | workbench, 6 recipes, saddles in 3 tiers, rider level | `docs/CREATURES.md` |
| Saving | automatic, backup, repair of damaged files, version 1 -> 2 | `docs/SAVING.md` |
| Interface | HUD, build, craft and creature pages, pause menu, keys that can be changed | - |
| Package | `tools/make_game.py` | [project_overview.md](project_overview.md) |

## Details worth knowing

- The interface has no scenes or image files of its own: icons are SVG texts in `hud_style.gd`, pictures of parts are
  taken at start by `hud_part_icons.gd`. Only the creature portraits are files.
- A species without a model does not appear in the world. `test_home_life.gd` expects exactly 24.
- Friends that are beaten come back after 45 seconds; they are never lost.
- A docked island cannot be moved again.

## Test results

Full run of 29 December 2026, before the expansion, as reported in `docs/CREATURES.md`: taming 24 of 24, riding 178
checks, home life 28 + 17 + 10, saving 26; islands, building, grid, seams, game and settings without failures.

Run again while this file was written, with the first expansion files present: `check_scripts.gd` and
`test_grid.gd`, 0 failed. The other tests were not repeated.

## Fixed problems

The git history has three commits (`init`, `remaining`, `Add missing creature assets...`) and does not list single
fixes. Add important ones here from now on.
