# Architecture

How the systems of the expansion work together: `docs/TECHNICAL_ARCHITECTURE.md`.

## Overall

One scene, `main.tscn`, holds one node with `scripts/main.gd`. It creates each system with `_create("name")` (loads
`res://scripts/<name>.gd`), hands over what it needs through `setup(...)`, and connects signals in `_connect_parts()`.
There are no autoloads and no other scenes; every system builds its own child nodes in code.

Order of creation at `a74db95` (the expansion adds `progress`, `discovery` and `spire`): `gfx` -> `atmosphere` -> `world` -> `effects` -> `player` -> `building` -> `anchor` -> `creatures` ->
`save_game` (`prepare()`) -> `hud` -> `_connect_parts()` -> `save_game.restore()`.

Options after `--`: `--parts=a,b` (create only these; then there is no saving), `--time=6.5` (stop the clock),
`--preset=low|medium|high|ultra`.

## Folders

| Folder | Content |
|---|---|
| `scripts/`, `scripts/creatures/` | the game |
| `data/` | game content as JSON, see [database_schema.md](database_schema.md) |
| `shaders/` | materials, sky, terrain, effects, previews, interface |
| `assets/creatures/` | models, saddles, textures and portraits, made by `tools/creatures` |
| `assets/textures/` | surface textures, made by `tools/make_textures.py` |
| `tests/` | tests, benchmark, screenshot scripts |
| `tools/` | asset and data generators, hidden test runner, packaging |
| `docs/` | topic documents, concept art (`reference/`), before and after pictures (`showcase/`) |
| `build/` | packed game, not in git |

`build/`, `docs/`, `memory/` and `tools/creatures/preview/` have a `.gdignore`, so Godot skips them.

## Modules

| Script | Responsibility |
|---|---|
| `main.gd` | creates and connects everything |
| `gfx.gd` | graphics settings and presets; reached through `Gfx.instance` |
| `atmosphere.gd` | clock, sun, moon, sky, fog, wind; owns the only Environment |
| `world.gd` | home island, things to gather and their growing back, distant islands |
| `world_sky_island.gd` | one island that can be pulled home; `solid` once its land is complete |
| `land.gd`, `land_field.gd`, `land_flora.gd`, `land_grass.gd` | the large lands from `assets/world`, see `docs/WORLD.md` |
| `save_moves.gd` | moves docked islands of old saves with all that stands on them |
| `ruins.gd`, `ruins/*`, `guardians.gd`, `guardians/*` | ruins with puzzles, and who guards them |
| `sky.gd`, `sky/*`, `wrecks.gd`, `wrecks/*`, `companions.gd` | weather, calendar, currents; drifting wrecks; mastery, expeditions, outposts |
| `energy.gd` | the energy network |
| `machine_shapes.gd`, `machines/*` | models, states, movement and cables of the energy devices |
| `ancient/*` | stone kit of the ruins, the spire and the anchor tower, `docs/ANCIENT.md` |
| `world_props.gd`, `world_island.gd`, `world_mesh.gd`, `world_grass.gd`, `berry_bush.gd` | meshes, grass, berries |
| `player.gd`, `player_camera.gd`, `player_model.gd`, `player_mesh.gd` | movement, health, camera, body |
| `riding.gd` | the player in the saddle: walk, fly, glide, climb, burrow |
| `building.gd` | placing parts, aiming, **inventory**, gathering, crafting |
| `gathering.gd`, `harvest_*.gd`, `fruit_*.gd` | harvester, holding to gather, fruit on trees, see `docs/SURVIVAL.md` |
| `weapons.gd`, `weapon_shapes.gd` | weapons; their models from `assets/weapons`, put together into one mesh each, `docs/WEAPONS.md` |
| `loot.gd`, `weapon_models.gd`, `creatures/passing.gd` | things on the ground and their shapes, how a beaten creature ends |
| `survival.gd`, `survival/*` | hunger, cooking, bed, lost bags |
| `atlas.gd`, `hud_map.gd`, `hud_compass.gd`, `map_*.gd` | map, pins, compass, light over a place |
| `levels.gd`, `hud_level.gd` | experience and levels of the player, the badge |
| `storage.gd`, `hud_crate.gd`, `building_upgrade.gd`, `building_overview.gd` | crates, rebuilding in stone, view from above |
| `hook.gd`, `sky/charms.gd`, `sky/charged.gd` | grappling hook, charms, charged crystals, `docs/SKY_GEAR.md` |
| `building_grid.gd` | rules for what fits where and what falls; no nodes |
| `building_view.gd`, `part_shapes.gd`, `part_builder.gd`, `part_materials.gd` | hologram and models of parts |
| `anchor.gd`, `anchor_view.gd` | choosing, placing and pulling an island |
| `creatures.gd` | owns all creatures: spawning, taming, saddles, breeding, rider level |
| `creatures/creature.gd` | one creature: state machine (`enum Do`) and walking |
| `creatures/record.gd` | who a creature is: everything that is saved; no nodes |
| `creatures/species.gd` | reads `data/species.json` |
| `creatures/taming.gd`, `moves.gd`, `work.gd`, `rig.gd` | taming, attacks and abilities, tasks, model and poses |
| `effects.gd` | particles from pools |
| `underwater.gd` | everything one sees below the surface of a lake, `docs/WORLD.md` |
| `sound.gd`, `sound/*` | sounds, music, what is heard where, `docs/SOUND.md` |
| `outer.gd`, `outer/*`, `biomes.gd`, `biomes/*` | isles of the outer sky, gates, climate, finds, `docs/OUTER_SKY.md`, `docs/OUTER_ADVENTURE.md` |
| `dungeons.gd`, `dungeons/*` | halls below the isles: plan (pure function of dice), rooms, entrance, light baked into meshes, `docs/DUNGEONS.md` |
| `bosses.gd`, `bosses/*`, `hud_boss.gd` | the six fights; a boss is a creature with `apart = true`: not saved, counted or tamed, `docs/BOSSES.md` |
| `outer/goods.gd` | parts made of isle materials; `eases` in `parts.json` makes a part count as fire or water, `docs/ISLE_GOODS.md` |
| `land_lava.gd` | lava: harm, creatures keep away; `world.lava_level()` |
| `creatures/jobs.gd`, `nests.gd`, `egg.gd`, `boosts.gd` | places of work (`work.gd` walks there), eggs, boosts (`riding.gd` moves) |
| `supply.gd`, `tips.gd`, `hud_tip.gd`, `loading.gd`, `renderer_choice.gd` | supply pods, hints, picture while loading, renderer kept in `user://renderer.cfg` |
| `homes.gd`, `modes.gd`, `home_picture.gd`, `hud_homes.gd` | the files of several homes, game modes, `docs/HOMES_AND_MODES.md` |
| `photo_mode.gd`, `hud_photo.gd` | photo mode, `docs/PHOTO_MODE.md` |
| `hud.gd` | all interface and the pause; pages in `hud_build.gd`, `hud_craft.gd`, `hud_inventory.gd`, `hud_creatures.gd`, `hud_menu.gd` |
| `hud_frame.gd` | the frame of every page and window: head, tabs, close button, `docs/MENUS.md` |
| `hud_style.gd`, `hud_widgets.gd`, `hud_creature.gd`, `hud_part_icons.gd` | look, widgets, creature card, part pictures |
| `keys.gd`, `controls.gd` | keys, and whether the mouse is captured |
| `save_game.gd` | the save file, migration, backup |

Large files, so search before reading: `creatures.gd` (1500 lines), `creature.gd`, `building.gd` (1100 each).

## Flow

- **In play:** `building.gd` casts a ray each physics frame and emits `aim_changed(info)` when the target changes.
  The use key acts on doors, towers and workbenches first; `creatures.gd` asks `building.wants_use()` before it
  takes the key for a creature.
- **Results** are told by signals (`harvested`, `part_placed`, `docked`, `bonded`...). `main.gd` passes them to effects
  and the player's animation; `hud.gd` listens and asks for nothing per frame.
- **Resources** live in `building.inventory` (name -> amount) and in crates. Prices are only checked and paid through
  `building.missing()` and `building.pay()`, which also use crates nearby.
- **Pages:** `hud.gd` opens one page at a time, sets `building.busy` and releases the mouse. Esc pauses the tree.
- **Saving:** `save_game.gd` asks each system for `save_data()` every 30 s, on pause, when an island arrives and on
  closing. Loading order matters: belongings and clock -> world -> 2 physics frames -> buildings -> 2 frames ->
  player -> creatures.
- **Isles of the outer sky:** never dock. Ask `island.rests()` (docked or outer) for ground that never moves; `docked` means only the islands
  of home. `outer.prepare(data)` must run before anything of a save is put back.
- **Dungeons** lie 900 m above their isle. While one is inside, `world` is hidden, `atmosphere.indoors` holds the air and `survival.shelter` the place
  where one comes to. `dungeons.gd` calls `main.bosses.awaken()` and hears `beaten` or `withdrew`; `send_away()` ends a fight at once.
- **Shader globals:** `night_amount`, `wind` and `sky_clock` from `atmosphere.gd`, `player_position` from `main.gd`.

## Systems around the player

`main.gd` `PLAYER_SYSTEMS` creates `atlas`, `gathering`, `weapons` and `survival`, and gives each `setup(main)`; `join(hud)` comes when the
interface exists. There they use `add_page()`, `add_bar()`, `add_display()` and `set_rows()` of `hud.gd`. Marks on the map come from
`atlas.mark()`. A new system of this kind is a script and one name in that list.

## Patterns

- Data-driven content: JSON definition + generic code.
- Signals between systems; shared code through `const X = preload(...)`.
- Record and node are separate (`record.gd` / `creature.gd`), rules and nodes too (`building_grid.gd` / `building.gd`).
- Pools for particles, attacks and creature models; static caches for meshes and materials.
- Everything procedural comes from fixed seeds, so islands are the same in each game.
- Collision is on layer 1. Harvestable things are in the group `harvestable` with metas `resource`, `amount`,
  `display_name`.

## Not applicable

- **API, authentication, authorization, multi-tenancy:** none; this is an offline game for one player.
- **Database:** none; see [database_schema.md](database_schema.md) for data and save files.
