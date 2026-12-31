# Coding standards

Taken from the existing code. There is no linter or formatter configuration.

## GDScript

- Tabs. Two empty lines between functions. Long lines are normal (over 140 characters occur).
- Files and functions `snake_case`, constants `UPPER_CASE`, private members with `_`. Preloaded scripts, inner classes and
  enums `PascalCase`.
- **No `class_name`, no autoloads.** Share code with `const Save = preload("res://scripts/saves/save_game.gd")`. The only
  global is `Gfx.instance`.
- Static types everywhere, with return types. `:=` only where the type is clear; values from JSON, Dictionaries or
  untyped objects need a written type (`var x: float = ...`), or Godot cannot infer it.
- Each file starts with `extends`, then a `##` text: what it does, who owns it, what belongs elsewhere.
- Order: signals, consts, vars, `setup()`, `_ready()`, then sections headed `# --- Name ----`.
- `##` documents public members, `#` explains why. Comments are short, plain English.
- Function names read like sentences: `wants_use()`, `light_near(at)`, `regrow_near(at, reach, most)`.

## Patterns to follow

- A new system: script in `scripts/<feature>/` (see "Where things are" in [CLAUDE.md](../CLAUDE.md)), one line in `FOLDERS`, `setup(...)` with what it needs, created and connected in `main.gd`, saved through
  `save_data()` / `load_data()` (see [database_schema.md](database_schema.md)). It reports by signals and does not reach into others.
- A function that may refuse returns the reason as text, `""` = allowed: `problem(spec)`, `craft_problem(recipe)`,
  `ride_problem()`. The interface shows the text.
- Look things up on events or a few times per second, not every frame. Reuse nodes from pools during play.
- Quality settings come from `Gfx.instance.value(key)` and its `changed` signal; surfaces from `materials.gd`.
- Interface: colours, sizes, theme and icons from `hud_style.gd`; new pages like `hud_craft.gd` (`signal closed`,
  `open()`, `close()`).
- Keys: add to `DEFAULTS` in `keys.gd`, and to `NAMES` if the player may change it. Show them with `Keys.glyph()`.
- IDs in data are short, lower case, with `_`. Never rename one: saves contain them.

## Errors and validation

- Mistakes of the developer (missing or wrong data file): `push_error("System: what is wrong")`, then go on.
- Things the player should know: `message.emit("...")`, shown by the HUD.
- Everything read from a save is checked and clamped: `Save.number(value, fallback)`, `Save.list(value)`,
  `Save.to_place(value)` (null if invalid). Unknown ids and doubled `uid`s are left out, never a crash.
- There are no API responses in this project.

## Python tools

Small scripts with a text at the top on how to run them. They write into `assets/` or `data/`. If a generator exists
(`tools/data/*.py`, `tools/assets/make_textures.py`, `tools/creatures`), change it together with its output.

## Tests

Tests are `SceneTree` scripts in `tests/`, without a framework. They print `PASS` / `FAIL` lines and
`Results: N failed`, and exit with 0 or 1 (2 = out of time). They set `Save.folder`, `Save.forced` and `Controls.forced`, so
they never touch the player's save or mouse. Creature tests share `tests/support/creature_test.gd`.

| Test | Checks | Run with |
|---|---|---|
| `check_scripts.gd` | every script loads, none lies outside a folder | `--headless` |
| `test_grid.gd`, `test_seams.gd` | building rules, shores of docked islands | `--headless` |
| `smoke.gd` | the game starts | `--headless` |
| `test_taming.gd`, `test_riding.gd` | all 24 species (`--only=a,b`, `--limit=400`) | `--headless --fixed-fps 60` |
| `test_home_life.gd` | `--part=1`, `2` or `3`: growth and tasks, fights, saves | `--headless --fixed-fps 60` |
| `test_islands.gd` | `--only=room` or an island (`--ways=a,b`): every road is walked | `--headless --fixed-fps 60` |
| `test_menus.gd` | keys, tabs and layout of all pages at three sizes and three scales | `--headless --fixed-fps 60` |
| `test_sound.gd` | every sound, volumes, music, under water | `--headless --fixed-fps 60` |
| `test_homes.gd` (also `--only=old`), `test_modes.gd` | several homes and their files; Cozy, Standard, Hard | `--headless --fixed-fps 60` |
| `test_photo.gd` | photo mode | `--headless --fixed-fps 60` |
| `test_water.gd` | swimming, diving, falling, friends and mounts in a lake (`--out=` takes pictures) | `--headless --fixed-fps 60` |
| `test_inventory.gd` | stamina, food, hotbar, inventory page, display settings, what is saved | `--headless --fixed-fps 60` |
| `test_gathering.gd`, `test_map.gd` | harvesters and fruit; map, pins, compass | `--headless --fixed-fps 60` |
| `test_weapons.gd` | `--part=1` to `4`: weapons, beaten creatures and loot; 4 = models, poses and effects of the weapons | `--headless --fixed-fps 60` |
| `test_survival.gd` | `--only=hunger,cooking,bed,bags,saving` | `--headless --fixed-fps 60` |
| `test_levels.gd`, `test_storage.gd`, `test_friend_page.gd` | levels; crates, rebuilding, view from above; page of a friend and card | `--headless --fixed-fps 60` |
| `test_hook.gd` | `--only=gliders,hook,shore,limits,weather,charms,save` (one of them): gliders, hook, rain, charms | `--headless --fixed-fps 60` |
| `test_stuck.gd` | nobody is caught between solids at the spire | `--headless --fixed-fps 60` |
| `test_progress.gd`, `test_story.gd`, `test_restoration.gd`, `test_ruins.gd`, `test_guardians.gd`, `test_sky.gd`, `test_wrecks.gd`, `test_companions.gd`, `test_energy.gd`, `test_old_home.gd` | the systems of the expansion; most know `--only=` | `--headless --fixed-fps 60` |
| `test_jobs.gd`, `test_eggs.gd`, `test_boosts.gd`, `test_supply.gd`, `test_tips.gd`, `test_renderer.gd` | round 4: work at home, eggs, boosts, pods, tips, remembered renderer | `--headless --fixed-fps 60` |
| `test_outer.gd`, `test_biomes.gd` | the outer sky (`--only=`), what is special about three isles (`--isles=1,mushroom,coral,blossom`) | `--headless --fixed-fps 60` |
| `test_dungeons.gd` | `--only=plan,light,weights,water,leaps,song,guards,play,boss,rules,save` (one of them), `--isles=1,<isle>`, `--dice=N` | `--headless --fixed-fps 60` |
| `test_bosses.gd` | `--only=base` or a boss, one for each run (all in one run end out of time): the whole fight is played by a simple bot | `--headless --fixed-fps 60` |
| `test_isle_goods.gd` | charms, dishes and parts of isle materials (`--isles=1`) | `--headless --fixed-fps 60` |
| `test_journey.gd` | one long day: gate in the saddle, knock-outs, friends in a dungeon, saving inside | `--headless --fixed-fps 60` |
| `test_release_home.gd` | a home of an earlier version opens with everything in it, also after a journey (`--isles=1,dunes`, `--home=` for another file) | `--headless --fixed-fps 60` |
| `test_mishaps.gd` | what once went wrong around dungeons and bosses (`--isles=1,frost`, `--only=beaten,tamed,stays,whistle,photo,images,finished,dying`, one of them) | `--headless --fixed-fps 60` |
| `play_bot.gd` | plays by itself and looks for errors, holes, places without a way out | `--headless --fixed-fps 60` |
| `speed/land_cost.gd` | what each part of an island costs the graphics card | `run_hidden.ps1` |
| `test_save.gd`, `test_anchor.gd`, `test_build.gd`, `test_game.gd`, `test_settings.gd` | what the name says | `run_hidden.ps1` |
| `speed/bench.gd` | frames per second; run nothing else meanwhile | `run_hidden.ps1` |
| `speed/creature_cost.gd` | time of the creature code | `--headless` |
| `pictures/shot*.gd`, `pictures/make_portraits.gd` | pictures to look at | `run_hidden.ps1` |

- **All of them:** `python tools/test_all.py` (30 to 60 minutes), or only some: `python tools/test_all.py boss_ du_`.
- `run_hidden.ps1` keeps test settings in `.godot/test_user` and returns 5 if `-Limit` (60 s) is exceeded.
- After adding or changing assets run `godot --headless --path . --import` first.
- A test or picture script must not have an option `--parts=`, `--time=` or `--isles=` of its own: `main.gd` reads them.
- New behaviour gets a test in the same style; a new save field also a check in a save test.

## Documents

Topic documents in `docs/` have a part for the player and a part for changes, with tables. Plain, short English. State
measured results with the hardware, and list limits honestly.
