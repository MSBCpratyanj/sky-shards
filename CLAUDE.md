# Sky Shards

Offline, single-player, third-person creature survival and building game on floating islands. Windows PC.
Godot **4.7.2**, typed **GDScript**, everything built in code from one root scene (`main.tscn` -> `scripts/main.gd`).
Python and Blender 4.5 are only used by `tools/` to make assets and data. No server, database, API or accounts.

## Start of a session

1. Read this file, then the `memory/` files that fit the task:

| Task | Read |
|---|---|
| HUD, creature menus, camera or playtest fixes | [QA handoff](docs/qa/c281223/README.md) · its five findings are fixed; read how before changing the layout |
| Any implementation | `memory/current_progress.md`, `memory/architecture.md`, `memory/coding_standards.md` |
| Data files or saves | `memory/database_schema.md` |
| Choosing what to do next | `memory/next_tasks.md`, `memory/known_issues.md` |
| Changing a design or asking "why" | `memory/technical_decisions.md` |
| "Does this exist already?" | `memory/completed_work.md` |
| Background | `memory/project_overview.md` |

2. Run `git status`. Uncommitted work may belong to another session that is running: do not overwrite or revert it.
3. Read the source of the systems you will touch, and the matching topic document in `docs/`. If a document and
   the code disagree, the code is right: fix the document.
4. Do not build something again that is already there.

## Where things are

Look here before searching, and put new files in the same places. Folders are named for the part of the game (feature), as
the Godot documentation recommends; `scripts/` and `shaders/` use the same names. All names are `snake_case`.

| Working on | `scripts/` | Also |
|---|---|---|
| Start, order of creation, wiring | `main.gd` (the only script outside a folder) | `main.tscn`, `project.godot` |
| Graphics settings, keys, surface materials, particles | `core/` | `shaders/effects/`, `assets/textures/` |
| Save file, several homes, game modes | `saves/` | `data/modes.json`, `docs/SAVING.md` |
| Player body, camera, grappling hook | `player/` | `shaders/player/` |
| Weapons, loot | `weapons/` | `data/weapons.json`, `assets/weapons/` |
| Harvest tool, fruit | `gathering/` | `data/harvesters.json`, `data/fruits.json` |
| Hunger, cooking, bed, lost bags | `survival/` | `docs/SURVIVAL.md` |
| Building parts, crates | `building/` | `data/parts.json`, `shaders/building/` |
| Energy network, machines | `machines/` | `shaders/machines/` |
| Creatures, taming, riding, work, expeditions | `creatures/` | `data/species.json`, `assets/creatures/<id>/`, `shaders/creatures/` |
| Islands, ground, grass, props, water, anchor, restoration, spire | `world/` | `data/islands.json`, `assets/world/`, `shaders/world/` |
| Day and night, weather, calendar, gliders, supply pods | `sky/` | `shaders/sky/` |
| Isles of the outer sky, gates | `outer/`, plants and props of each biome in `biomes/` | `data/isles/`, `shaders/outer/` |
| Ruins and their stone kit, guardians, wrecks | `ruins/`, `ancient/`, `guardians/`, `wrecks/` | `shaders/guardians/` |
| Dungeons, bosses | `dungeons/`, `bosses/` | `data/bosses.json`, `shaders/dungeons/`, `shaders/bosses/` |
| Quests, research, levels, tips | `progress/` | `data/quests.json`, `data/research.json` |
| HUD, style, widgets, photo mode | `ui/`; full pages `ui/pages/`, map `ui/map/`, journal `ui/journal/` | `shaders/ui/`, `assets/icons/` |
| Sounds, music | `sound/` | `data/sounds.json`, `assets/audio/` |

| Folder | Content |
|---|---|
| `tests/` | `test_*.gd`, `check_scripts.gd`, `play_bot.gd`; `pictures/` screenshots, `speed/` measurements, `support/` shared base scripts |
| `tools/` | commands for every day; `assets/` sounds and textures, `creatures/` models, `world/` islands, `data/` JSON, `pictures/` sheets for `docs/showcase` |
| `docs/`, `memory/` | how each part works; state of the project and decisions |

Rules for the layout:

- A new system: `scripts/<feature>/<name>.gd`, and one line in `FOLDERS` of `scripts/main.gd`. The script that runs a feature
  lies in the same folder as its parts (`scripts/bosses/bosses.gd`).
- A page or display that only one feature uses may stay with it (`scripts/survival/hud_cook.gd`).
- A new shader goes into the folder of its feature. `Props.material("name")` looks in `shaders/world/`; for another folder
  write `"effects/name"`.
- Move files together with their `.uid` and `.import`, change every `res://` path, then run `--import` and `check_scripts.gd`.
  `check_scripts.gd` fails when a script or shader lies outside a folder.
- If you add or rename a folder, change this table in the same step.

## Rules for changing code

- Follow the existing architecture and style. No rewrites or refactoring that the task does not need.
- Content goes into `data/*.json`, not into code.
- Never break existing saves. If saved values change meaning, raise `VERSION` in `scripts/saves/save_game.gd`, add a step
  to `_migrate()`, and check every loaded value. New systems need `save_data()` and `load_data()`.
- Do not change the shape, `seed` or order of random calls of existing islands: players' homes stand on them.
- Every visual effect must work, or be cleanly absent, on the OpenGL fallback (`Gfx.is_forward()` is false).
- Speed target: medium preset on an Intel UHD 770 stays above 60 fps in the normal view. Never invent measurements.
- A feature is done when its test passes and its picture was looked at, not when the scripts load.

## Rules for working here

- **Never open a game or test window on the user's desktop.** Use `--headless`, or `tools/run_hidden.ps1` for tests
  that need a window.
- Never touch the player's real save in `%APPDATA%\Godot\app_userdata\Sky Shards`. Test old saves with copies.
- Commit or push only when the user asks. Ask before downloading anything (export templates were declined).
- For visible features take a "before" picture first; pairs go to `docs/showcase` (see its README).
- Commit `*.import` and `*.uid` files together with what they belong to.

## Commands (from the project folder)

`godot` = `Godot_v4.7.2-stable_win64_console.exe`, on the PATH.

```
godot --headless --path . --script res://tests/check_scripts.gd
godot --headless --path . --script res://tests/test_grid.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_taming.gd -- --only=mossback
powershell -ExecutionPolicy Bypass -File tools\run_hidden.ps1 -Limit 90 -GodotArgs "--script res://tests/test_save.gd"
godot --headless --path . --import
python tools/make_game.py
python tools/share_game.py
```

Run `check_scripts.gd` after every code change. Godot can exit with 0 in spite of script errors: read the output for
`SCRIPT ERROR` and for `Results: N failed`. All tests and how to run them: `memory/coding_standards.md`.

## After significant work

- `memory/completed_work.md`: add what is finished and tested.
- `memory/current_progress.md` and `docs/IMPLEMENTATION_PROGRESS.md`: new state.
- `memory/next_tasks.md`: remove what is done, add what follows.
- `memory/known_issues.md`: new or solved problems.
- `memory/technical_decisions.md`: new important decisions, with the reason.
- `memory/architecture.md`, `memory/database_schema.md` and the document in `docs/`: if structure or data changed.

Keep each fact in one place: details in `docs/`, summary and state in `memory/`. Mark what you could not check as
"Needs verification". Never write secrets or personal data into these files.
