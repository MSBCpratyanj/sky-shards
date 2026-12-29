# Pulling islands home

![Choosing where an island goes](screenshots/island_place.png)

## How to play

1. Build a foundation and an **Anchor Tower** on it (build menu, group Sky).
2. Look at the tower and press **E**. The view rises above it.
3. Look at a drifting island and **click**.
4. Look along your shore. The hologram shows where the island will be. **Click** to pay and pull.
5. It takes 9 to 16 seconds. Start walking at any time to stop watching.

**Q** cancels until the hook flies. A docked island stays where it is: it cannot be moved again.

An island cannot go where another one is, or through something you built (a bridge, for example).
You can only build on it once it has arrived.

## The islands

| Island | Price | Wild ones: friendly, hostile | Levels | Species |
|---|---|---|---|---|
| Grove | 5 crystals | 3, 1 | 2 to 5 | Petalfin, Lanternmoth, Bramblekin, Coralstrider, Honeydrift, Skyrill, Rootling, Riftclaw, Sporefang, Bloomsnare |
| Quarry | 8 crystals, 20 wood | 2, 1 | 3 to 7 | Prismtail, Cloudbison, Thornmaw, Shardback, Hollowjaw |
| Marsh | 10 crystals, 30 wood, 10 fiber | 4, 2 | 3 to 7 | Mossback, Lanternmoth, Honeydrift, Dewbell, Reedhopper, Thornmaw, Sporefang, Bloomsnare, Gloomskitter |
| Hollow | 14 crystals, 60 stone | 2, 2 | 5 to 10 | Lanternmoth, Prismtail, Ashstalker, Sporefang, Shardback, Hollowjaw, Obsidian Warden, Gloomskitter |
| Storm | 20 crystals, 40 wood, 6 chitin | 3, 2 | 6 to 12 | Petalfin, Coralstrider, Cloudbison, Riftclaw, Ashstalker, Wyrmcoil, Tempest Kite, Stormshell |

The creatures live there before the island is pulled, and come with it. You can also fly there on a mount. More about them in
[CREATURES.md](CREATURES.md).

The Hollow has a cave: a room of stones, with crystals along its wall. A Lanternmoth lights it up.

## What grows back

| Gathered | Comes back after |
|---|---|
| Berries | 4 minutes |
| Trees, boulders, crystals, bushes that were dug up | 20 minutes |

This also holds for the home island. Nothing grows back where you have built or where something stands; the game tries again every
minute.

## Add your own island

Add an entry to `data/islands.json`:

| Field | Meaning |
|---|---|
| `id`, `name` | A unique short name, and the name on the screen |
| `position` | Where it drifts: right, up, back, in metres from the middle of home |
| `radius`, `depth`, `hills` | Its size, and how high its hills are, in metres |
| `seed` | Another number gives another shape |
| `price` | What it costs to pull |
| `grows` | How many of each: `tree`, `boulder`, `crystal`, `bush` (berries), `big_boulder`, `big_crystal` |
| `plants` | Number of flowers, ferns and mushrooms |
| `wild` | How many friendly and how many hostile creatures live there at the same time |
| `level` | The lowest and the highest level of its creatures |
| `cave` | Optional: `true` puts a cave in the middle |
| `waterfall` | Optional: its direction in radians |

Which species live there is in `data/species.json`: add the `id` of the island to their `lives`.

Keep it at least 50 m from the middle of home and within 85 m of the tower. Then run `test_seams.gd`: it
checks all around home that the new island can be walked onto and does not touch anything on its way.

## Files

| File | Content |
|---|---|
| `scripts/anchor.gd` | The steps, the rules, the path and the docking place |
| `scripts/anchor_view.gd` | Hologram, hook and chain |
| `scripts/world_sky_island.gd` | One island: ground, props, plants, grass, cave |
| `scripts/world.gd` | The home island, and what grows back (`REGROW`) |
| `scripts/berry_bush.gd` | Berries that ripen again |

Textures and grass are measured from the middle of each island, so nothing slides while it moves.
