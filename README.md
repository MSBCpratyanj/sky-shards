# Sky Shards

An offline, single-player creature survival and building game on floating islands, in third person, for Windows.
Discover the islands, heal them, befriend their creatures, build a home and pull the islands together into a sky of your own.
Calm by day, dangerous at night. Made with Godot 4.7.2.

![The home island at night](docs/showcase/homes/night.jpg)

## Play

Double-click **`play/PLAY.bat`**. It unpacks the game the first time and starts it; nothing is installed. Details: [play/README.md](play/README.md).

Needs Windows 10 or 11 (64 bit) and a graphics card with Vulkan or OpenGL 3.3. Integrated graphics are enough for the medium preset.

> The packed game in `play` is older than the source. It does not have survival, weapons, levels, crates, the grappling hook and
> charms yet, nor what stands below under "New". To play the newest state, start it from the source.

**From the source:** install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), then in this folder:

```
godot --headless --path . --import
godot --path .
```

The first line is needed once and prepares the models and pictures.

## What there is

- **Six large islands** to explore, with forests, lakes, caves, ruins and guardians. Five can be pulled home with an anchor tower.
- **24 creatures** of our own design: tame, ride, fly, breed, give them work and saddles, or fight them.
- **Building** in wood and stone with parts that snap together, crates, machines and crystal energy.
- **Survival:** gathering with three harvesters, hunger and cooking, a bed, weapons, loot, levels and research.
- **A sky that matters:** weather, wind, drifting wrecks, gliders, a grappling hook and charms.
- **A story** with quests, records and an anchor spire to repair.

### New

- **Five weapon models:** Crystal Blade, Crystal Spear, Dawn Blade, Crystal Crossbow and the Sunskipper, an energy pistol.
- **Diving**, with a real view under water.
- **New menus** with one look for all pages.
- **Sound and music**, all made by a tool in this repository.
- **Several homes**, each in the mode Cozy, Standard or Hard, and a **photo mode**.

| | |
|---|---|
| ![Weapons](docs/showcase/weapon_overhaul/all_four.jpg) | ![Under water](docs/showcase/underwater/after_diving.jpg) |
| ![Friends](docs/showcase/menus_new/friend_stats.jpg) | ![Photo mode](docs/showcase/homes/photo_mode.jpg) |

Everything before and after: [docs/showcase](docs/showcase/README.md).

## Controls

All of them are in the game: **F1**, or **Esc > Controls**, where they can be changed.

| Key | |
|---|---|
| W A S D, Shift, Space | move, sprint, jump and glide |
| C | dive, fly down, stop building |
| Left mouse button | gather, take down, strike, shoot |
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
| `scripts`, `shaders`, `data` | the game: GDScript, shaders, and its content as JSON |
| `assets` | models, textures, icons, sounds |
| `tests` | tests and picture scripts |
| `tools` | Python and Blender scripts that make assets and the packed game |
| `docs`, `memory` | how each part works; state of the project and decisions |

Start with [CLAUDE.md](CLAUDE.md) (rules and commands) and [memory/architecture.md](memory/architecture.md). A first check:

```
godot --headless --path . --script res://tests/check_scripts.gd
```

How each part works: [building](docs/BUILDING.md), [creatures](docs/CREATURES.md), [islands](docs/ISLANDS.md), [world and water](docs/WORLD.md),
[survival](docs/SURVIVAL.md), [weapons](docs/WEAPONS.md), [sky gear](docs/SKY_GEAR.md), [story and levels](docs/STORY_AND_PROGRESSION.md),
[menus](docs/MENUS.md), [sound](docs/SOUND.md), [homes and modes](docs/HOMES_AND_MODES.md), [photo mode](docs/PHOTO_MODE.md),
[saving](docs/SAVING.md), [speed](docs/PERFORMANCE_BASELINE.md).
What comes next: [memory/next_tasks.md](memory/next_tasks.md).
