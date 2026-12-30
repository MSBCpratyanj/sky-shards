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

## Rules for changing code

- Follow the existing architecture and style. No rewrites or refactoring that the task does not need.
- Content goes into `data/*.json`, not into code.
- Never break existing saves. If saved values change meaning, raise `VERSION` in `scripts/save_game.gd`, add a step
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
