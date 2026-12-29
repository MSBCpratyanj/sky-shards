# Building

Blocks were replaced by 17 parts that snap together, most of them in wood and in stone.

![A stone house at night](screenshots/build_night.png)

## Controls

| Key | Action |
|---|---|
| B | Build menu |
| 1 to 8, mouse wheel | Choose a part from the hotbar |
| Right mouse button | Place it |
| R / T / F | Rotate / wood or stone / raise a new foundation (up to 1 m) |
| Left mouse button | Take a part down, only while holding a part. Everything is paid back |
| Q | Empty hands |
| E | Open or close a door, or use an anchor tower (see [ISLANDS.md](ISLANDS.md)) |

## Rules

- A foundation starts a building and needs ground under all four corners.
- Walls stand on the edge of a floor or on another wall. Floors and roofs need a full wall below or a
  neighbour. Stairs and the anchor tower need a floor below and open space above.
- Bridges need no support from below, so they can reach over the edge.
- When a part goes, everything that only stood because of it comes down too and is paid back.
- Corner posts, gable walls and ridge caps are added by the game and cost nothing.

## Add your own part

1. Add an entry to `data/parts.json`: `id`, `name`, `group`, `slot` (base, floor, wall, stairs, roof, tower
   or free), `shape`, `about` and `styles` with the price for each material. Optional: `holds` (carries
   floors and roofs), `door`, `light`, `effect`.
2. Reuse an existing `shape`, or add a function for a new one in `scripts/part_shapes.gd`.

The build menu and the pictures follow by themselves.

## Files

| File | Content |
|---|---|
| `scripts/building.gd` | Placing, taking down, aiming, doors, lights, gathering, inventory |
| `scripts/building_grid.gd` | What fits where and what falls |
| `scripts/building_view.gd` | Hologram, grid, outline |
| `scripts/part_shapes.gd`, `part_builder.gd`, `part_materials.gd` | The models |
| `scripts/hud_build.gd`, `hud_part_icons.gd` | Menu and pictures |

Every building is one node with its own grid.

## Tests

They run on a hidden Windows desktop: nothing appears on the screen or takes the keyboard.

```
powershell -ExecutionPolicy Bypass -File tools\run_hidden.ps1 -GodotArgs "--script res://tests/test_build.gd"
```

Also `test_save.gd`, `test_anchor.gd`, `test_game.gd`, `test_settings.gd`, `test_grid.gd`, `test_seams.gd` and `check_scripts.gd` (the last three work with
`--headless`), and `bench.gd -- --bench --village`.

Measured on the Intel UHD 770, Medium, 1280x720: 73 fps on the empty island, 61 fps with 113 parts.

## Not there yet

The workbench opens the crafting menu (`data/recipes.json`, see [CREATURES.md](CREATURES.md)). Lamps and campfires keep
night creatures away. The crate has no function.
