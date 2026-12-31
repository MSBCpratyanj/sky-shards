# The Long Dunes, Frostcrown and Emberfell

Three isles of the outer sky. The rules for all isles are in [OUTER_SKY.md](OUTER_SKY.md).

## For the player

| Isle | Level | What is there | Only here |
|---|---|---|---|
| **The Long Dunes** | 7 to 11 | Sharp dunes, a broken ring of the builders on the road, a slot canyon between red table mountains, an oasis with a pool, the ribs of a buried hall, one great dune to climb | Sunglass (harvester 2) |
| **Frostcrown** | 9 to 14 | A frozen lake that carries you, a waterfall that stands still, the Blue Hall in the ice behind it with a way up onto the glacier, a crown of ice spires, a fir wood, a bridge of ice | Rime Crystal (harvester 2) |
| **Emberfell** | 14 to 20 | A volcano that broke open, a lake of lava, a stream of it that runs over the edge, a stone bridge, organ pipes of basalt, sulphur terraces around a spring, a burnt wood | Emberstone (harvester 2) |

Lava is not water. Whoever touches it loses 14 health, burns, and is thrown to the nearest shore. Creatures keep away from it.

## Places

| | landing | gate | dungeon | points of interest |
|---|---|---|---|---|
| dunes | south | west of it | north, between two table mountains | `ring`, `canyon`, `oasis`, `ribs`, `crest`, `camp` |
| frost | south | east of it | north, inside the crown on the glacier | `lake`, `blue_hall`, `arch`, `wood`, `camp` |
| ember | south | east of it | north, in the crater beside the lava | `crater`, `organ`, `spring`, `wood`, `camp` |

`camp` is level ground for a house. Every place except `crater` and `blue_hall` has a road; caves are in `meta["caves"]`.

## To change something

| What | Where |
|---|---|
| Shape, roads, what stands where | `tools/world/dunes.py`, `frost.py`, `ember.py`; shared: `wilds.py`. Run one (about a minute), it prints slopes and level places |
| Plants, stones, landmarks | `scripts/biomes/dunes.gd`, `frost.gd`, `ember.gd`; shared shapes and materials: `wild.gd` |
| Ground textures | `python tools/assets/make_textures.py sand clay strata snow ice ash crust basalt`, then `--import` |
| Colours of the ground | `I.meta["look"]` in the design |

### `look`, besides what OUTER_SKY.md says

| Key | Effect |
|---|---|
| `drift_share` | how much the ground changes its colour from place to place (1 = like the meadows) |
| `blade_hue` | colour of the blades of grass, when the ground has another one |
| `gravel_tint`, `gravel_moss` | colour of the stones on roads; `gravel_moss` 1 = they look like the moss layer |
| `heat` | above 0, `I.mud` says how hot the ground is: it glows in its cracks |

Numbers must be written with a point (`1.0`). `meta["step"]` is the sound of footsteps on bare ground.

### Lava, ice and falling sand

| In the design | What it makes |
|---|---|
| `I.crust("lava", level, where)` | a lake of lava; the ground must lie lower than `level` |
| `I.crust("ice", level, where, depth)` | a sheet of ice on level ground; `depth` is only how deep it looks |
| `I.flow("lava" or "sand", line, width)` | a stream, also over the edge |
| `I.spill("sand", turn, wide)` | sand that runs over the edge in this direction |

The file then has `crusts`, falls with a `look`, and a grid `hot`. `scripts/world/land.gd` draws them (`land_lava`, `land_lava_flow`, `land_ice`,
`land_sand_flow`), `scripts/world/land_lava.gd` hurts and throws. `world.lava_level(at)` is the height of the lava or -1000. `water_level()` does not know it.

## Tests and pictures

```
test_islands.gd -- --isles=5,ember --only=ember                    places, a house, roads to gate and dungeon
test_islands.gd -- --isles=5,frost --only=frost --ways=lake,blue_hall,blue_stairs
test_outer.gd   -- --isles=5,ember --only=ground                   lava and ice
shot_islands.gd -- --isles=dunes --only=dunes --preset=medium --out=DIR
```

## Kept cheap

- `scripts/world/land_grass.gd` leaves out pieces of the grass carpet where nothing grows (`_is_bare`). On sand, snow and ash they were drawn
  without a single blade to be seen: about 1.5 ms of a frame on the UHD 770 in the crater of Emberfell.
- Isles of `wilds.py` keep every triangle at the rim (`whole_rim`) and have short skirts there, because no rocks hide the edge.
- The heaviest views are the oasis (palms and reeds) and the crater (columns, smoke and the whole isle behind). Measure these after a change.
