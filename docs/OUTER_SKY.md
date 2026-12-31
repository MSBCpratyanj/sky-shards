# The outer sky: isles, dungeons and bosses

Beyond the five islands that drift around home lies the outer sky: large isles with biomes of their own. Each home has eight of them,
at places of their own. They cannot be pulled home. One flies there, or goes through a gate. On each isle a way leads down into a
dungeon, and at its end waits a boss.

## How it fits together

| Part | Files |
|---|---|
| Pool of isles, one file each | `data/isles/<id>.json`, `tools/world/<id>.py` -> `assets/world/<id>.land` |
| What grows in a biome | `scripts/biomes/<biome>.gd`, see `scripts/biomes/biomes.gd` |
| Which isles a home gets and where, gates, climate, treasure | `scripts/outer/outer.gd`, `scripts/outer/*`, `data/outer.json` |
| Dungeons | `scripts/dungeons/dungeons.gd`, `scripts/dungeons/*`, `data/dungeons.json` |
| Bosses | `scripts/bosses/bosses.gd`, `scripts/bosses/*`, `data/bosses.json` |

The isles are built by `world.gd` with `world_sky_island.gd` like the islands around home, so creatures, marker stones, map, hook and
gathering work there. `island.outer` is true, `island.info` is the content of the file plus `position`, `turn`, `dice`.
From one number (`outer.number`, saved) follow isles, places and `dice`; the list itself is saved too, so later isles never move old ones.
`--isles=7,dunes` in a test or picture without a save gives the sky with seed 7 and only that isle.

## An isle: data/isles/<id>.json

```
{ "id": "dunes", "biome": "dunes", "name": "The Long Dunes", "about": "One sentence.",
  "level": [7, 11], "wild": [4, 3], "lives": { "cloudbison": 2, "riftclaw": 2 },      peaceful, hostile; species -> how many at most
  "boss": "sandmaw", "climate": "heat", "tone": "d8b070", "stone": "c08a5a" }                 colours on the map: ground, rock
```

Places that every design must give (`level(name, x, z, height, inner, outer)`), measured from the middle:

| Place | What it is for | Free level ground |
|---|---|---|
| `landing` | wide open spot in the south where one lands with a mount or glider | 14 m radius, no trees within 18 m |
| `gate` | the gate of the ancients | 8 m radius, 30 to 60 m from `landing` |
| `dungeon` | the way down into the dungeon, in the north, remote, impressive surroundings | 15 m radius |
| two to four of your own | points of interest with names for the map | as needed |

Roads lead from `landing` to `gate`, `dungeon` and each point of interest (at most 25 degrees steep). There is no docking headland and no old
middle: do not call `headlands()`, `even_front()` or `core()`. An isle is 150 to 200 m in radius and at most 9 MB.
`meta["look"]` may name other textures: `"grass": "sand"` uses `assets/textures/sand_albedo.png` and `sand_normal.png` as the turf
(the texture gives light and dark, `grass_hue` the colour), also `"moss"`, `"dirt"`, `"rock"`. `bare` = 1 keeps blades of grass away.

## A dungeon and a boss

- `dungeons.gd` puts an entrance at the place `dungeon` of each isle. Inside are 3 to 5 rooms, chosen by `info["dice"]`, in the style of the biome,
  the last one is the court of the boss. The rooms are built when one enters, far above the isle (closed rooms, so nobody sees it), and removed when one
  leaves. `world.dark_at()` is 1 in there.
- The dungeon starts the fight: `main.bosses.awaken(boss: String, court: Transform3D, radius: float, level: int, tier: int)`. `court` is the middle of a flat floor
  without obstacles, `radius` is 18 to 22 m. `tier` 0 is the first time, then harder each time.
- `bosses` tells: `signal beaten(boss: String, tier: int)`, `signal withdrew(boss: String)` (the player fled, fell or was knocked out), `func busy() -> bool`,
  `func title(boss: String) -> String`. It gives the drops itself; the dungeon opens the treasure room and the way out.
- A boss is a `scripts/creatures/creature.gd` (a script that extends it) in `creatures.all`, so weapons, friends and mounts can fight it.
- Facts for quests, tips and the journal: `visited <isle>`, `gate <isle>`, `gates opened`, `dungeon <isle>` (reached the court), `dungeons cleared`,
  `boss <boss>` (times beaten), `bosses beaten`, `isle treasures`. Those of the open world: [OUTER_ADVENTURE.md](OUTER_ADVENTURE.md).
