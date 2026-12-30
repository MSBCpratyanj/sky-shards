# Three isles: the Ribs of Oru, the Prism Flats, the Verdant Maw

What every isle needs stands in [OUTER_SKY.md](OUTER_SKY.md). Here is what is special about these three.

## For the player

| Isle | Mood | What there is to see | Special material |
|---|---|---|---|
| The Ribs of Oru (levels 11 to 15) | Golden savanna, wide and open | A giant of the sky lies on its back across the whole isle: the spine is a road on a ridge in the east, the ribs are a hall without a roof, the skull on its hill shelters the way down. Clay towers in the west, a pool under umbrella trees | Marrowstone, near the bones |
| Prism Flats (12 to 16) | White and pastel, glaring | Plates of salt with thin pools that mirror the sky, a cathedral of leaning prisms 48 m high, basins of pink brine on a hill, chimneys and gates of salt, a broken geode with the way down at its bottom | Prism salt, on the slopes and in the geode |
| Verdant Maw (9 to 13) | Dense, dark green, wet | A hole 110 m wide with three falls and a lake 23 m below the rim. A ledge winds down past the falls over fallen trunks. A temple one can climb, a stone face, the greatest tree of the isle behind the hole | Sun resin, from the golden trees |

Marrowstone, prism salt and the resin tree need the second beam of the harvester. Clay towers, bones, great prisms, giant trees and ruins cannot be
gathered.

## Files

| Part | File |
|---|---|
| Landscape | `tools/world/bones.py`, `salt.py`, `jungle.py` -> `assets/world/*.land` (run them after a change; one takes about 10 to 35 s) |
| What stands and grows there | `scripts/biomes/bones.gd`, `salt.gd`, `jungle.gd` |
| Shapes and materials they share | `scripts/biomes/carving.gd`: `loft` (a body along a curve), `lump` (round to blocky), `stone`, `stone_of`, `bark` |
| Ground | textures `savanna`, `salt`, `bone` from `tools/make_textures.py` |
| Items | `marrowstone`, `prism_salt`, `resin` in `data/items.json`, icons in `hud_style.gd`, `harvesters.json`, `levels.json`, `loot.gd` |

## What was added to the shared parts

All of it is optional; the six islands around home are built byte for byte as before.

| Where | What |
|---|---|
| Variant of a kind (`land_field.gd`) | `reach`: how far it extends beyond its foot, in metres, for things larger than about 8 m. `full`: up to where the near mesh is drawn. `landmark`: its simplest version never fades. `shadow`: also for things that only stand there |
| `kit.py` | `stand()` puts one thing at a chosen place, `crest()` raises a ridge along a line, `self.bridge` names the kind that lies over streams |
| `land.py` | `self.tinted = {number of the water: {deep, middle, shore, mirror}}`, `self.wild_moss` (0 = no moss of its own accord) |
| `meta["look"]` | `tall`: height of the blades of grass, 1 = as at home |
| Shaders | `grass.gdshader` `tallness`; `foliage_bark.gdshader` `bark_tint`, `grey`, `moss_share`; `land_water.gdshader` `mirror`; `prop_crystal.gdshader` `grain` |

## When changing them

- Roads: `test_islands.gd -- --isles=<id> --only=<id>` checks landing, gate, dungeon and walks to them; with `--ways=a,b` it walks the others.
  In the jungle `stairs` is the way up the temple. `test_outer.gd -- --only=files` checks slopes, sizes and names of all isles.
- Vertebrae only lie where the ground is nearly level: on a slope they would be steps too high to walk over.
- The plates of salt lie on a grid of hexagons: `HEX` in `salt.gd` and `salt.py` must be the same.
- The notches of the falls in the jungle are cut after the roads, or the road would fill them. Each gets its log by hand (`I.bridges`).
- Speed: `isle_time.gd` measures it in a hidden window, with nothing else drawing at the same time.
