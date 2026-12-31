# Data schema

There is **no database**. The equivalents are the content files in `data/` (read only in the game) and the player's
save. "Foreign keys" are ids that must exist in another file.

## Content files

| File | One entry is | Fields explained in | Read by |
|---|---|---|---|
| `assets/world/<id>.land` | the land of an island, made by `tools/world/<id>.py` | `docs/WORLD.md` | `land.gd` |
| `species.json` | a species (24) | `docs/CREATURES.md`, part 2 | `creatures/species.gd` |
| `islands.json` | an island that can be pulled (5) | `docs/ISLANDS.md` | `world.gd` |
| `parts.json` | a building part (36) | `docs/BUILDING.md` | `building.gd` |
| `recipes.json` | something a workbench makes (20): `id`, `name`, `about`, `price`, optional `most`, `gives` (how many at once) | here | `building.gd` |
| `items.json` | a thing of the inventory (59): group, text, what food gives | `docs/BUILDING.md` | `building.gd` |
| `harvesters.json` | `tools` (3 harvesters) and what each kind of thing takes | `docs/SURVIVAL.md` | `gathering.gd` |
| `fruits.json` | a fruit, and on which trees and islands it grows | same | `gathering.gd` |
| `weapons.json` | a weapon, and `fist`; `model` = file, grip and moving parts | same, `docs/WEAPONS.md` | `weapons.gd`, `weapon_shapes.gd` |
| `survival.json` | numbers of hunger, meals, sleep, bags | same | `survival.gd` |
| `cooking.json` | a dish (7) | same | `survival/cooking.gd` |
| `sky_gear.json` | gliders, hook, charged crystals, charms | `docs/SKY_GEAR.md` | `hook.gd`, `sky/*` |
| `levels.json` | highest level, points for each, knowledge, rules for experience | `docs/STORY_AND_PROGRESSION.md` | `levels.gd` |
| `outer.json` | rules of the outer sky: rings, climates, finds, gates | `docs/OUTER_SKY.md`, `docs/OUTER_ADVENTURE.md` | `outer.gd`, `outer/*` |
| `dungeons.json` | look, guards and loot of dungeons for each biome, hints of rooms, days of rest | `docs/DUNGEONS.md` | `dungeons.gd` |
| `bosses.json`, `facet.json` | numbers, attacks, drops, gifts and trophies of the bosses; the prisms of Facet | `docs/BOSSES.md` | `bosses.gd` |
| `isles/<id>.json` | an isle of the outer sky: biome, levels, climate, creatures, level of the ground | `docs/OUTER_SKY.md` | `outer.gd` |
| `supply.json`, `tips.json` | a kind of supply pod; a hint and when it comes | `docs/SUPPLY.md`, `docs/TIPS.md` | `supply.gd`, `tips.gd` |
| `modes.json` | numbers of a game mode, `climate` too | `docs/HOMES_AND_MODES.md` | `modes.gd` |
| `quests.json` | a quest (70) - expansion | below | `progress.gd` |
| `research.json` | `categories` (9) and `techs` (40) - expansion | below | `progress.gd` |
| `records.json` | a story text (56): `id`, `kind`, `place`, `title`, `text`, `knowledge` - expansion | here | `progress.gd` |

`quests.json` and `records.json` are written by `tools/data/make_story.py`, `research.json` by
`tools/data/make_research.py`. Running these overwrites changes made by hand.

**Quest:** `id`, `kind`, `chapter` (story only), `title`, `about`, `needs` (quest ids), `goals` (`fact`, `need`, `text`,
`optional`), `reward` (`knowledge`, `items`, `record`, `tech`, `fact`), `after`.
**Technology:** `id`, `category`, `name`, `about`, `cost` (knowledge), `needs` (tech ids), `quest`, `price`, `gives`
(bonus key -> share), `parts`, `recipes`, `does`. Parts and recipes point back with a field `tech`.

## Relations

| From | To |
|---|---|
| `species.lives`, creature `island` | `islands.id` or `home` |
| `species.prey`, saddle `species` | `species.id` |
| `species.id` | file names in `assets/creatures` (without a model the species does not appear) |
| `islands.grows` | kinds known to `world.gd`: tree, boulder, crystal, bush, big_boulder, big_crystal |
| `parts.shape` | a function in `part_shapes.gd` |
| all `price`, `drops`, `food`, `makes`, `reward.items` | names in `building.inventory` |
| `quests.needs`, `techs.quest` | `quests.id` |
| `quests.goals.fact` | facts of `progress.gd`, listed in `docs/STORY_AND_PROGRESSION.md` |

Resources: wood, stone, crystal, berry, fiber, hide, meat, chitin, honey. Made things are kept in the same inventory
under their recipe id. `progress.gd` checks its own three files at start (`problems()`); the other files have only
simple checks when they are used.

## The save: `home.json`

Player's folder `%APPDATA%\Godot\app_userdata\Sky Shards`; files and recovery: `docs/SAVING.md`.
Version **4** (`VERSION` in `scripts/saves/save_game.gd`). 2 = before the expansion, 3 = small islands. The step from 3 to 4 needs the
islands, so `restore()` lets `scripts/saves/save_moves.gd` do it before anything is put back.

| Key | Content | Written by |
|---|---|---|
| `version`, `saved`, `hour` | format, time of saving, clock in the game | `save_game.gd` |
| `home` | `name`, `mode` (cozy, standard, hard; missing = standard), `played` in seconds; more homes have files of the same names in `homes/home_2/` ..., `docs/HOMES_AND_MODES.md` | `save_game.gd`, `homes.gd` |
| `player` | `at` [x, y, z, turn], `look`, `health`, `stamina` (missing = full) | `player.gd` |
| `building` | `inventory`, `hotbar` (`{id, style}`; style `item` = food or tool; `{}` = empty), `style`, `buildings`, `things` | `building.gd` |
| `world` | `docked` (island -> place), `gathered` (thing -> seconds left), `growing` (bushes and fruit trees) | `world.gd` |
| `creatures` | `all`, `gear`, `seen`, `rider`, `last_mount`, `numbers`, `loot` (things on the ground), `eggs` | `creatures.gd` |
| `progress` (3) | `facts`, `done`, `techs`, `claimed`, `knowledge`, `tracked` | `progress.gd` |
| `atlas` | `pins`, `followed`, `hidden`, `known` (island -> bits of what was seen) | `atlas.gd` |
| `survival` | `hunger`, `effects`, `bed`, `bags`, `cooking` | `survival.gd` |
| `storage` | `crates`: `[{at: [x, y, z], things: {id: amount}}]`; what belongs to no crate any more goes to the player | `storage.gd` |
| `hook` | `charms` {`worn`, `caught`}, `charged` {`lying`, `storm`} | `hook.gd` |
| `levels` | `level`, `xp`, `counts` (what was already done how often) | `levels.gd` |
| `outer` | `seed`, `isles` (id, place, turn, dice; made once for each home), `finds` (rest times of shrines) | `outer.gd` |
| `dungeons` | for each isle: clears, days of rest, solved rooms, secrets, whether the court was reached and the boss beaten | `dungeons.gd` |
| `bosses` | `tries`: defeats since a boss was last beaten (it gets a little easier). Facts: `boss <id>`, `bosses beaten`, `highest boss <id>` | `bosses.gd` |
| `supply`, `tips` | the pod that lies there and when the next comes; hints already seen | `supply.gd`, `tips.gd` |
| `discovery`, `spire`, ... (3) | one key for each system named in `SYSTEMS` | the system |

From version 3 a new system adds its name to `SYSTEMS` in `save_game.gd`; its `load_data()` must cope with `{}`, which is
what an older home gives it.

- `buildings[]`: `at` and `parts` rows `[part, style, x, storey, z, kind, turn, door angle]`. (x, storey, z, kind) is
  unique in a building; kind is FLOOR, EDGE_X, EDGE_Z or SPACE of `building_grid.gd`. A cell is 3 m, a storey 2.5 m.
- `things[]` (lamps, benches...): `part`, `style`, `at`, `on` = what it stands on, by index.
- `creatures.all[]`: `record.gd` `to_data()`: `uid`, `species`, level, skills, genes, look, growth, needs, `saddle`,
  `worn`, `bag`, `task`, places. Friends are saved with world positions, wild ones relative to their island.
- Saddle: `uid`, `species`, `tier` (0-2), `wear` (0-100). On a creature or in `gear`, never both.
- `seen`: the bestiary, species -> `tamed`, `beaten`, `ridden`. `rider`: `level`, `xp`.

## Rules

- Each `uid` exists once; doubled creatures and saddles are dropped on loading.
- Limits: 40 friends, level 30, tier 2, inventory 999999 of a thing.
- A saddle only fits its species, and only friends wear one.
- Unknown parts, styles or species are left out on loading, with what stood on them.
- Falling or being knocked out costs 20% of every inventory entry except things for the hand (`hand` in `items.json`). It lies in a bag, but still things of the story must not be kept there.
- Raising `VERSION` needs a step in `_migrate()`. An older game puts a newer save aside as unreadable.

## Settings

`graphics.cfg` (`gfx.gd`) and `keys.cfg` (`keys.gd`) in the same folder, both `ConfigFile`. Not part of a home.
