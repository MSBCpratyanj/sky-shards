# Project overview

## Purpose

An original game, not a copy of its inspirations: discover floating islands, restore them, befriend their creatures,
recover the technology of their builders and connect everything into a sky of your own.
Design in short: `docs/GAME_DESIGN_DOCUMENT.md`. Full requirements: `docs/reference/EXPANSION_SPEC.md`.

## Requirements that hold for everything

- Offline single player on Windows, keyboard and mouse, third person. No multiplayer, servers or spacecraft.
- Calm by day, moderate danger at night. No grinding, no arbitrary waiting.
- The story can never be blocked. A creature may help with a puzzle but is never required.
- Older saves keep working, and nothing they unlocked is taken away.
- Stylized semi-realistic look, playable on integrated graphics (Intel UHD 770).

## Features

| Feature | State | Document |
|---|---|---|
| Visuals, day and night, graphics presets | implemented | `docs/VISUAL_OVERHAUL.md` |
| Building with snapping parts in wood and stone | implemented | `docs/BUILDING.md` |
| Six large islands; five can be pulled home with an anchor tower | implemented | `docs/ISLANDS.md` |
| Saving | implemented | `docs/SAVING.md` |
| 24 creatures: taming, riding, breeding, tasks, fights | implemented | `docs/CREATURES.md` |
| Crafting, saddles, rider level | implemented | `docs/CREATURES.md` |
| Story, quests, research, ruins, guardians, weather, wrecks, energy, outposts | implemented | `docs/IMPLEMENTATION_PROGRESS.md` |

## Technology

| Part | Used |
|---|---|
| Engine | Godot 4.7.2 stable (`project.godot`: features 4.7, Forward Plus) |
| Language | GDScript; Godot shaders in `shaders/` |
| Renderer | Forward+ (Vulkan); OpenGL Compatibility as the automatic fallback |
| Physics | Godot's own 3D physics (nothing else is set in `project.godot`) |
| Data | JSON in `data/`; saves are JSON too, settings are `ConfigFile` |
| Tools | Python 3 (3.13 on this PC) with numpy and Pillow; Blender 4.5 in the background; PowerShell for hidden test runs |

No Godot add-ons, no autoloads, no package manager and no `requirements.txt`.

## Integrations

None at run time: no network, accounts, analytics or services. The repository is on GitHub
(`MSBCpratyanj/sky-shards`). No CI is set up.

`.claude/skills/` holds general Godot skills. They are examples, not rules of this project: where they differ (for
example autoloads, `class_name`, Resource saves), [coding_standards.md](coding_standards.md) counts.

## Delivery

`python tools/make_game.py` writes `build/SkyShards/` and `build/SkyShards.zip` (not in git); `python tools/share_game.py` puts it
into `play/` in pieces that GitHub accepts. It packs the project and
copies the installed Godot program beside it, because export templates are not installed.

## Unknown

- Release plan, audience, price and license of the game: not documented.
