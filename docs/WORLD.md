# The large islands: how they are made

Required by `docs/reference/OVERHAUL_SPEC.md`. For players: [ISLANDS.md](ISLANDS.md).

## From design to game

```
tools/world/<id>.py  ->  assets/world/<id>.land  ->  scripts/world/land.gd
```

`python tools/world/grove.py [map.png]` builds one island in 5 to 35 s; the optional picture is a map. Each design says what the
island is (hills, terraces, lakes, streams, roads, forests); the tools do the rest. The same design always gives the same file.

| File | Content |
|---|---|
| `tools/world/land.py` | The ground as a height grid of 1 m, its materials, chunks in four levels of detail, underside, water, writing |
| `tools/world/kit.py` | What designs share: level places, headlands, lakes, streams, roads with footbridges, cliffs, growing things |
| `tools/world/caves.py` | Rooms, tunnels and shafts, as a volume of 1 m; light that creeps in from outside is baked into the corners |
| `scripts/world/land.gd` | Loads a file. Home at once, the others first as a simple version |
| `scripts/world/land_field.gd` | Trees, stones, crystals: pictures in MultiMeshes, a real body only near the player |
| `scripts/world/land_flora.gd`, `land_grass.gd` | Small plants by squares, grass around the camera |
| `shaders/world/land*.gdshader*` | Ground (grass, moss, earth, gravel, rock, mud), caves, lakes, running water |

A `.land` file is a JSON head and packed number blocks. Do not edit it; change the design and build it again.

## Rules for a design

- The old small island lies at (0, 0) and its ground is copied (`core()`), because players' houses stand there.
- The headland that docks is in the south (+z); `even_front()` keeps the shore beside it from reaching into home.
- The ruin stands on level ground in the north, `level("ruin", ...)`, at least 20 m in radius.
- Roads give a way to every region: at most about 25 degrees steep. `test_islands.gd` walks each of them like a player.
- In caves a tunnel must be level as long as it is inside a room, or a ledge remains at the wall.
- After a change of the ground: `test_islands.gd -- --only=<id>`, `test_seams.gd`, `test_old_home.gd`.

## Loading

A drifting island is one simple mesh and has no collision. When the player comes within 210 m of its shore, or during the last part
of a pull, `complete()` builds the rest in steps of at most 4 ms per frame; that takes about 1 to 2 s. Then it sends `settled` and its
creatures appear. Nobody can stand on it earlier.

## Detail by distance

| What | Changes at |
|---|---|
| Ground chunks | `REACH` in `land.gd`, four levels |
| Trees and stones | better model up to 62 m, simpler one up to 170 m, then only an outline (`land_field.gd`) |
| Trees of an island far away | one group for each kind on the whole island, instead of one in every square |
| Low preset | the same at 55 % of these distances (`Gfx.show_between()`) |

## Decisions

| Decision | Why |
|---|---|
| New ground instead of scaling nodes | trees, creatures and buildings keep their size; the spec forbids scaling |
| Files made in advance instead of generating in the game | 5 to 35 s of work per island; caves and roads can be checked |
| Trees and stones without bodies until one is near | about 900 of them per island |
| Creature numbers stay as they were | speed on the UHD 770, asked for by the spec |
| Five fixed headlands instead of any angle | islands of 400 m need room beside each other |
| Islands drift between the headlands, 690 m out | an island docked next to them must not touch them |

## Water

- `pond()` keeps two masks: where nothing may grow, and where water is drawn. The second ends at the shore, so that no sheet hangs
  over lower ground. Changing the first would move plants and stones.
- `_stream()` makes running water as a closed body with 12 points around: flat where it runs, thick where it falls. UV.y is the
  time the water has been under way, so the pattern speeds up by itself. Blobs of stream 0: `r0v` points, `r0u` UV, `r0w` steepness
  and half width, `r0c` foam and fading, `r0m` mist (x, y, z, size), `r0i` triangles.
- `outlet_bridges()` sets a footbridge near every place where a stream leaves the island. It runs after all random calls.
- `world.water_level(at)` gives the height of the lake at a place, or -1000. Player, mounts and creatures ask it.

## Limits

- Shores and cliffs come from a 1 m grid with stone meshes in front of them; there are no overhangs outside the Hollow.
- The far version of an island has no trees nearer than its own detail; they appear when it is completed.
- From above water is opaque: one sees the lake from below only by diving, see [Under water](#under-water). The pool inside the Hollow is not deep enough to swim.

## Under water

Hold C in a lake to dive, Space goes up. Looking up or down steers while one swims, and without a key one rises slowly.
There is no air to run out of. Mounts and friends stay on the surface.

| File | What |
|---|---|
| `scripts/player/player.gd` `_dive()`, `diving`, `surface`, `mouth()` | the movement |
| `scripts/player/player_camera.gd` `mind_water()` | the camera stays above the water, or below it with a diver, and never in the bank |
| `scripts/world/underwater.gd` | everything one sees there; `under` tells whether the camera is in the water |
| `shaders/world/underwater.gdshader` | one picture over the screen: haze, light on the ground, shafts, the surface from below |
| `shaders/world/water_weed.gdshader`, `water_fish.gdshader`, `shaders/effects/fx_bubble.gdshader` | weed that sways and bends away, shoals that keep out of the way, bubbles |
| `tools/assets/make_caustics.py` -> `assets/water/ripples.png` | the pattern of light: rays bent by waves and counted where they land |
| `scripts/sound/sound.gd` `_sink()` | everything sounds dull, with a murmur |

- What makes it look like water: red is swallowed first (`SWALLOWED`, share per metre), the haze has a colour of its own that gets
  darker further down, and from below the whole sky fits into a round window of 97 degrees with a mirror around it.
- All of it is only drawn while the camera is in the water or 16 cm above. Weed and fish of an island are made at the first dive there.
- The colours are worked out from the depth of the picture, so things one can see through (bubbles, ribbons) are drawn after it without haze.
- Forward+ and OpenGL show the same. The low preset leaves out the shafts.
- Pictures: `tests/pictures/shot_water.gd`. Test: `tests/test_water.gd`.
