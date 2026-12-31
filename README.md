# Sky Shards

An offline, single-player creature survival and building game on floating islands, in third person, for Windows.
Discover the islands, heal them, befriend their creatures, build a home and pull the islands together into a sky of your own.
Calm by day, dangerous at night. Made with Godot 4.7.2.

![The home island at night](docs/showcase/homes/night.jpg)

## Play

Double-click **`play/PLAY.bat`**. It unpacks the game the first time and starts it; nothing is installed. Details: [play/README.md](play/README.md).

Needs Windows 10 or 11 (64 bit) and a graphics card with Vulkan or OpenGL 3.3. Integrated graphics are enough for the medium preset.

**From the source:** install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), then in this folder:

```
godot --headless --path . --import
godot --path .
```

The first line is needed once and prepares the models and pictures.

The packed game in `play/` is older than the source: it still has the creatures and bosses as they were before they were made again.
Start from the source to see the new ones.

## What there is

- **Six large islands** around your home, with forests, lakes, caves, ruins and guardians. Five can be pulled home with an anchor tower.
- **The outer sky:** nine kinds of large isles far away, from a desert to a glowing mushroom forest. Every home has its own mix in its own places, and ancient gates lead there.
- **Dungeons** below each isle: rooms with mirrors, weights, water, leaps, songs and guards, put together anew each time.
- **Six bosses** with three phases, weak points and unique rewards, harder each time you come back.
- **24 creatures** of our own design, modelled in Blender after the drawings of their field guide: tame, ride, fly, dive, hatch eggs, give them work and saddles, or fight them.
- **Building** in wood, stone and crystal with parts that snap together, crates, machines and crystal energy.
- **Survival:** gathering, hunger and cooking, a bed, weapons, loot, levels, research, and the climate of far isles.
- **A sky that matters:** weather, wind, drifting wrecks, supply pods, gliders, a grappling hook and charms.
- **A story** with quests, records and an anchor spire to repair.
- **Your way:** several homes, the modes Cozy, Standard and Hard, a photo mode, and tips at the right moment.

| | |
|---|---|
| ![Bosses](docs/showcase/bosses/in_the_courts.jpg) | ![Halls of the dungeons](docs/showcase/dungeons/halls.jpg) |
| ![Sporewood](docs/showcase/isles_b/sporewood.jpg) | ![Emberfell](docs/showcase/isles_sand_ice_fire/ember.jpg) |
| ![Weapons](docs/showcase/weapon_overhaul/all_four.jpg) | ![Under water](docs/showcase/underwater/after_diving.jpg) |

### The creatures

![All 24 creatures](docs/showcase/field_guide/all.jpg)

Each one as drawn, as it was and as it is now, and the six bosses before and now: [the field guide](docs/showcase/README.md#the-field-guide-all-creatures-and-bosses-made-again).
How they are made: [tools/creatures/README.md](tools/creatures/README.md).

### The way to the outer sky

1. Follow the quests of the Grove, then research and build the **Sky Gate** at home.
2. For 40 crystals it leads to an isle you have not been to. Put your hand on the gate there: from then on the way there and back is free.
3. Every isle has a dungeon. Take food, a weapon and up to three friends.

Everything before and after: [docs/showcase](docs/showcase/README.md).

## Controls

All of them are in the game: **F1**, or **Esc > Controls**, where they can be changed.

| Key | |
|---|---|
| W A S D, Shift, Space | move, sprint, jump and glide |
| C | dive, fly down, stop building |
| Left mouse button | gather, take down, strike, shoot |
| X, Q | attack and boost of your mount |
| E, H | use, ride, cook, sleep; eat |
| B, I, J, K, M | build, inventory, journal, creatures, map |
| 1 to 8 | hotbar |
| G, V | call friends; friends attack |
| Z | grappling hook |
| F9 | photo mode |
| Esc | pause: homes, graphics, audio, controls |

The game saves by itself, in `%APPDATA%\Godot\app_userdata\Sky Shards`.

## For developers

| Folder | |
|---|---|
| `scripts`, `shaders` | the game, in one folder for each part of it: `player`, `world`, `creatures`, `building`, `ui` ... |
| `data` | its content as JSON |
| `assets` | models, textures, icons, sounds |
| `tests` | tests; `pictures`, `speed` and `support` beside them |
| `tools` | Python and Blender scripts that make assets and the packed game |
| `docs`, `memory` | how each part works; state of the project and decisions |

Start with [CLAUDE.md](CLAUDE.md) (rules and commands) and [memory/architecture.md](memory/architecture.md). A first check:

```
godot --headless --path . --script res://tests/check_scripts.gd
```

How each part works: [building](docs/BUILDING.md), [creatures](docs/CREATURES.md), [islands](docs/ISLANDS.md), [world and water](docs/WORLD.md), [outer sky](docs/OUTER_SKY.md), [dungeons](docs/DUNGEONS.md), [bosses](docs/BOSSES.md), [isle materials](docs/ISLE_GOODS.md),
[survival](docs/SURVIVAL.md), [weapons](docs/WEAPONS.md), [sky gear](docs/SKY_GEAR.md), [story and levels](docs/STORY_AND_PROGRESSION.md),
[menus](docs/MENUS.md), [sound](docs/SOUND.md), [homes and modes](docs/HOMES_AND_MODES.md), [photo mode](docs/PHOTO_MODE.md),
[saving](docs/SAVING.md), [speed](docs/PERFORMANCE_BASELINE.md).
What comes next: [memory/next_tasks.md](memory/next_tasks.md).
