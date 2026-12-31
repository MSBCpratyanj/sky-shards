# Building

Parts snap together, most of them in wood and in stone, 13 of them also in crystal. 17 can be built from the start, the others need a technology:
the menu shows them with its name.

![A stone house at night](screenshots/build_night.png)

## Controls

| Key | Action |
|---|---|
| B | Build menu |
| 1 to 8, mouse wheel | Choose from the hotbar: parts, food or tools |
| Right mouse button | Place the part, or eat what is in the hand |
| I or Tab | Inventory. Drag food and tools into the hotbar, or press the number of the slot. A right click empties it |
| R / T / F | Rotate / wood, stone or crystal / raise a new foundation (up to 1 m) |
| T, held on a wooden or stone part | Rebuild it in the next better material. Keep holding and sweep over a wall for more |
| N | View from above and back |
| Left mouse button, held for 3 s | Take a part down, only while holding a part. Letting go stops it. Everything is paid back |
| C or Q | Stop building (empty hands) |
| E | Open or close a door, open a crate, or use an anchor tower (see [ISLANDS.md](ISLANDS.md)) |

## Rules

- A foundation starts a building and needs ground under all four corners.
- Walls stand on the edge of a floor or on another wall. Floors and roofs need a full wall below or a
  neighbour. Stairs and the anchor tower need a floor below and open space above.
- Bridges need no support from below, so they can reach over the edge.
- When a part goes, everything that only stood because of it comes down too and is paid back.
- Corner posts, gable walls and ridge caps are added by the game and cost nothing.

## Crates

E opens a crate: what is in it on the left, what one has on the right. Buttons move 1, 10 or all; a double click or dragging moves
all, a right click one; "Put away what is in here already" does what it says. A crate holds 500 things; a filled one is tied with a
rope. A knock-out does not touch it. If it is taken down or falls, everything in it comes back into the inventory.

**Building, workbenches, saddles and cooking also pay from crates** within 20 m of the open bench or fire, otherwise of the player. The
inventory pays first, then the nearest crate. Prices show both together, and with a small crate how much of it lies in crates.
Research, machines and quests use the inventory only.

In code: `building.stock()`, `missing()` and `pay()` are the only places that count; `storage.gd` looks for crates twice a second.

## Rebuilding: wood, stone, crystal

T makes stone from wood and crystal from stone. With a part of crystal in the hands wood becomes crystal at once.

It costs the new material and gives the old one back, the same as taking the part down and building it anew. Place, neighbours, what stands on
it, doors, gardens and the chosen bed stay as they are, and it does not count as built for quests. There is no way back: one
sweep could undo a house. A sweep keeps to the material with which it began. Parts with the next material can do it (`building_upgrade.gd`).

## Crystal

Foundation, floor, wall, window, doorway, half wall, arch, roofs, stairs, ramp, railing and bridge: cut crystal in frames of pale stone
and bronze. It needs no technology, only crystals: 1 to 3 for a part, and 1 or 2 stone.

| Close by | Does |
|---|---|
| 6 parts of crystal within 8 m | its glow keeps night creatures away, like a lamp |
| 12 parts | health and stamina come back faster, up to twice as fast in a house of crystal (`COMFORT`, `PLENTY` in `building_upgrade.gd`) |

The panels are one surface of the shared material (`gem` in `materials.gd`, branch `cut` in `part_build.gdshader`): facets, depth and
the light at night come from the shader, so a crystal part costs one draw call, like a stone one, and nothing for each single part.
Shapes: `scripts/building/crystal_shapes.gd`. What stops the player is the same as for stone.

## View from above

The mouse or WASD moves the view (up to 22 m from the player), Ctrl with the mouse turns it, Ctrl with the wheel zooms (7 to 26 m), Space
and Shift go a floor up or down. Higher floors and roofs are hidden. Everything else works as always, at the crosshair. N, C or being
hurt goes back (`building_overview.gd`).

## Energy

Devices join a network by themselves when they are close enough: 7 m, a relay 14 m. The page Energy of the journal shows each
network. When there is too little, the devices that were placed last go dark first.

| Part | Does |
|---|---|
| Generator, Sun Leaf, Storm Rod, Wind Catcher | Make energy: always, by day, in thunderstorms, in the wind |
| Crystal Cell | Stores it |
| Relay | Reaches further |
| Sky Lantern | Light |
| Garden Bed | Grows berries, more with energy |
| Crusher, Harvester, Purifier | Stone to crystal; gathers what stands around it; heals its island |
| Crystal Bench | A workbench; with energy everything costs a quarter less |
| Sky Lift | Carries you 9 m up, or as far as there is room |

Look at a generator, a collector or a cell to improve it, up to level 3 (half as much again for each level). The broken spire
at home needs 5 units at the end of the story.

You see how a device is doing. Without energy its crystals and lamps are dark and nothing moves. The bars and the cell show how
full it really is. Rollers, arm, water and rings move only while the machine works, and only within 40 m of you. The Sun Leaf
turns to the sun and closes at night, the wind wheel turns with the wind.

Dark cables on the ground join the devices of a network, with a faint pulse while energy flows. The bright lines appear
only while you hold a part, have the build menu open or look at a device.

| File | Content |
|---|---|
| `scripts/machines/energy.gd` | Networks and machines, one step each second. Numbers: `energy` and `machine` in `data/parts.json` |
| `scripts/machines/machine_shapes.gd` | Which models there are, their collision boxes and the places where cables start |
| `scripts/machines/energy_models.gd`, `utility_models.gd` | The models, made with the tools in `forge.gd` |
| `scripts/machines/look.gd`, `life.gd` | Materials for each state; what moves |
| `scripts/machines/conduits.gd` | Cables and bright lines |
| `shaders/machines/machine_*.gdshader` | Surface, glass, cable, line |

A model is one mesh with one material (glass is a second one), so equal devices in the same state are drawn together. Pieces move
in the shader. Each model has a plain version for the distance and for shadows.

Test: `test_energy.gd`. Pictures and cost: `shot_new_parts.gd` (`--show=energy,machines,off,close,net,cost,live,menu`).
On the Intel UHD 770 (Medium, 1280x720) 60 devices in one picture take about 1.8 ms of graphics time.

Parts made of the materials of the far isles: [ISLE_GOODS.md](ISLE_GOODS.md).

## Add a thing to the inventory

`data/items.json`: `id`, `name`, `group` (`material`, `food`, `gear`), `about`. Food has `verb` ("Eat", "Drink"), `heals`,
`stamina` and optional `cures`. `hand` lets a tool into the hotbar. Things from the workbench take name and text from
`data/recipes.json`. The icon is a drawing in `scripts/ui/hud_style.gd` (`RESOURCE_ART`), what is seen in the hand comes from
`in_hand()` in `scripts/world/world_props.gd`. Test: `test_inventory.gd`.

## Add your own part

1. Add an entry to `data/parts.json`: `id`, `name`, `group`, `slot` (base, floor, wall, stairs, roof, tower
   or free), `shape`, `about` and `styles` with the price for each material. Optional: `holds` (carries
   floors and roofs), `door`, `light`, `effect`, `tech` (a technology of `data/research.json`), `energy`, `machine`.
2. Reuse an existing `shape`, or add a function for a new one in `scripts/building/part_shapes.gd`.

The build menu and the pictures follow by themselves.

## The models

All made in code. A piece is a block or an outline with thickness (`piece()` and `extrude()` in `part_builder.gd`):

- Each side gets a letter: `r` seen with bevelled edges, `f` seen but cut off square, `s` hidden, only a groove towards the
  neighbour, `n` hidden. Hidden sides are not made, which keeps a wall at 280 (wood) or 710 (stone) triangles.
- What it is made of is a look: `plank`, `beam`, `pale`, `ashlar`, `trim`, `paving`, `mortar`, `tile_wood`, `tile_stone`, `iron`,
  `bronze`. They are listed in `materials.gd` and share one material (`shaders/building/part_build.gdshader`), so all wood, stone, slate
  and metal of a part is one draw call. The textures are layers of `build_albedo.png` and `build_detail.png`:
  `python tools/assets/make_textures.py build`, then import.
- Worn, lighter edges come from the shader: each point knows its distance to four edges.
- For the distance each mesh brings two simpler versions, without bevels and without small things.
- `b.solid()` is what you bump into, and the outline. It does not follow the model: change it only with a reason.

Joints: a cell is 3 m wide and 2.5 m high, and nothing may lie in the same plane as its neighbour. Walls end at the grid
line inside the corner post. Posts are deeper than beams, beams deeper than boards. Foundations stand out 13 cm below the walls.
Pieces on a shared corner (feet of foundations, blocks on the ridge) are built by both neighbours with `b.shared`, which makes
them look the same. The board along a gable covers the ends of the tiles.

## Files

| File | Content |
|---|---|
| `scripts/building/building.gd` | Placing, taking down, aiming, doors, lights, gathering, inventory |
| `scripts/building/building_grid.gd` | What fits where and what falls |
| `scripts/building/building_view.gd` | Hologram, grid, outline |
| `scripts/building/part_shapes.gd`, `part_builder.gd` | The models |
| `scripts/core/materials.gd`, `scripts/building/part_materials.gd` | Looks of the wood and stone parts; the other materials |
| `scripts/ui/pages/hud_build.gd`, `scripts/ui/hud_part_icons.gd` | Menu and pictures |
| `scripts/building/storage.gd`, `scripts/ui/pages/hud_crate.gd`, `scripts/ui/hud_stock.gd` | Crates, their page, the small crate at prices |
| `scripts/building/building_upgrade.gd`, `crystal_shapes.gd` | Rebuilding in stone and crystal, what crystal does; its shapes |
| `scripts/building/building_overview.gd`, `scripts/ui/hud_overview.gd` | View from above |

Every building is one node with its own grid.

## Tests

They run on a hidden Windows desktop: nothing appears on the screen or takes the keyboard.

```
powershell -ExecutionPolicy Bypass -File tools\run_hidden.ps1 -GodotArgs "--script res://tests/test_build.gd"
```

`test_storage.gd` (headless, `--fixed-fps 60`) checks crates, paying, rebuilding and the view from above; `shot_storage.gd` takes its pictures.
Also `test_save.gd`, `test_anchor.gd`, `test_game.gd`, `test_settings.gd`, `test_grid.gd`, `test_seams.gd` and `check_scripts.gd` (the last three work with
`--headless`), and `bench.gd -- --bench --village`. `shot_parts.gd` takes pictures (`--scene=studio`, `parts`, `houses` or `yard`); `studio` also counts
triangles and finds faces that are turned the wrong way.

Measured on the Intel UHD 770, Medium, 1280x720: 73 fps on the empty island, 61 fps with 113 parts.

## Not there yet

The workbench opens the crafting menu (`data/recipes.json`, see [CREATURES.md](CREATURES.md)). Lamps and campfires keep
night creatures away.
