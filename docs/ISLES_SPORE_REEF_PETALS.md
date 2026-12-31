# Sporewood, the Risen Reef and Thousand Petals

Three isles of the outer sky. What all isles have in common is in [OUTER_SKY.md](OUTER_SKY.md).

## For the player

| | Sporewood | The Risen Reef | Thousand Petals |
|---|---|---|---|
| id, biome | `mushroom` | `coral` | `blossom` |
| Level | 6-10 | 8-12 | 6-10 |
| First look | three giant caps on a knoll | a worn arch over the way in | pillars of karst, trees with hanging flowers |
| Places | `mere` dark lake, `steps` springy caps up a wall, `ledge` above it, `knoll` | `lagoon` and `blue_hole` (about 7 m deep), `shells`, `arches`, `high_pool` | `terraces` pools above each other, `court` of lanterns, `grove` of canes, `valley` full of mist |
| Way down (`dungeon`) | in a ring of ancient caps | in a bowl of pipe corals | on the plateau, at the end of the long stair |
| Only here | **Glowcap** | **Reef Pearl**, on land and on the floor of the lagoons | **Silkpetal** |
| Wood and stone | Stalkwood | Kelpwood, Reefstone | Petalwood, Canewood, Karststone |

- **Springy caps** (orange, flat, knee-high) throw you up when you land on them, about 5 m, and 9 m if you hold the jump key. Falling onto one never hurts.
- On the flat caps of the great table mushrooms one can stand.
- The road to the way down in Sporewood goes through a fallen giant.

Pictures: [Sporewood](showcase/isles_b/sporewood.jpg), [by night](showcase/isles_b/sporewood_night.jpg),
[the Risen Reef](showcase/isles_b/risen_reef.jpg), [Thousand Petals](showcase/isles_b/thousand_petals.jpg).

## For changes

| What | Where |
|---|---|
| Shape, roads, what stands where | `tools/world/<id>.py` -> `assets/world/<id>.land` (about 17 s each) |
| Level, animals, boss, climate, map colour | `data/isles/<id>.json` |
| Models, small plants, map symbols (`LOOKS`) | `scripts/biomes/<id>.gd` |
| Shared shapes and materials | `scripts/biomes/growth.gd`: `lathe()`, `flesh()`, `stone()`, `versions()`, `cliffs()` |
| Skin of mushrooms, corals and shells | `shaders/world/growth.gdshader`. The alpha of a colour says how much it shines: write colours with alpha 0 |
| Grounds | `reefsand`, `reefrock`, `mycel`, `karst` in `tools/assets/make_textures.py` |

New things any isle can use:

| Key | Where | Effect |
|---|---|---|
| `shadow` | variant without a resource | casts a shadow close by, also on medium |
| `glow`, `glow_at`, `glow_reach`, `glow_power` | variant without a resource | a light of its own at night (Forward+ only) |
| `bounce` | variant without a resource | metres it throws one up with the jump key held (60 % without) |
| `water`: `deep`, `middle`, `shore`, `murk`, `reef` | `meta["look"]` | colours of the lakes; `murk` below 1 is clearer water, `reef` dark patches on the floor |
| `moss` | `meta["look"]` | also changes the blades that grow in it |

## Tests

```
test_islands.gd -- --isles=coral --only=coral                          places level and free, every road walked
test_biomes.gd  -- --isles=mushroom,coral,blossom                      springy caps, diving, the three resources
shot_islands.gd -- --isles=coral --only=coral --out=DIR --cams=...     pictures (window)
bench_isles.gd  -- --isles=coral --only=coral --with=grove             speed beside an island of home (window)
```

## Speed

Medium, UHD 770, 1280x720, best of four rounds. **Other programs used the PC and the graphics chip at the same time**, so the
grove, measured in the same run, is the scale. Needs to be measured again on a quiet PC.

| Isle | Landing | Heaviest view | Grove, glade, same run |
|---|---|---|---|
| Sporewood | 65.0 | 56.2 (before the hollow log) | 53.7 |
| Thousand Petals | 65.2 | 55.7 (from the plateau over the isle) | 57.2 |
| The Risen Reef | 74.6 | 58.0 (under water), 58.4 (from the north edge) | 56.1 |
