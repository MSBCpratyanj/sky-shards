# Pulling islands home

![Choosing where an island goes](screenshots/island_place.png)

## How to play

1. Build a foundation and an **Anchor Tower** on it (build menu, group Sky).
2. Look at the tower and press **E**. The view rises above it.
3. Look at a drifting island and **click**.
4. Look along your shore. Home has five headlands where an island can dock; the hologram shows the nearest one. **Click** to
   pay and pull.
5. It takes 12 to 30 seconds. Start walking at any time to stop watching.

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

The islands drift about 690 m from the middle of home. You can also fly there on a mount or glide along a sky current; the
creatures come out as soon as you are near. More about them in [CREATURES.md](CREATURES.md).

| Island | Across | What it is like |
|---|---|---|
| Home | 320 m | Meadows around the spire, a lake with a waterfall, forest, a mountain of 41 m |
| Grove | 375 m | Living forest: giant trees, a glade, pools and a stream, giant roots around the temple garden |
| Quarry | 325 m | The lost builders: terraces up to 51 m, broad gravel yards, a pit with water at its bottom |
| Marsh | 370 m | Ponds on two levels with reeds and lilies, dry causeways, spoiled water in the west that clears as the island heals |
| Hollow | 330 m | A mountain with a great hall, an underground lake, crystal chambers, a hidden passage and a gallery high in its side |
| Storm | 400 m | Jagged ridges up to 68 m around a sheltered valley, stone needles, four resting places |

Roads lead from the landing headland to the ruin and around each island. In the depths of the Hollow crystals give light, and a
soft light goes with you.

## What grows back

| Gathered | Comes back after |
|---|---|
| Berries | 4 minutes |
| Trees, boulders, crystals, bushes that were dug up | 20 minutes |

This also holds for the home island. Nothing grows back where you have built or where something stands; the game tries again every
minute.

## Healing an island

Each of the five islands is ill in four or five ways (plants, crystals, water, old machines, wildlife). What to do stands on
the page Islands of the journal; the places glow. Every place pays with knowledge, seeds or goods, and some friends do the work
for less. The ground, the plants and the light get their colour back as the health rises. Nothing gets ill again.

Numbers: `data/restoration.json`. Code: `scripts/world/restoration.gd`, `scripts/ruins/ruin_props.gd`. Test: `test_restoration.gd`.

## The ruins

Each island has its ruin on level ground in its far part, away from home; that of the Hollow stands in the great hall inside
the mountain. A road leads there.

| Ruin | Puzzle | Friends that help |
|---|---|---|
| Grove | Turn lenses until the light reaches the bloom | Prismtail, Lanternmoth |
| Quarry | Resonators that also turn their neighbours, and a plate that needs weight | Shardback, Stormshell |
| Marsh | Sluices in the order of a song, and hidden crystals | Coralstrider, Reedhopper |
| Hollow | Relays that switch their neighbours; a hidden passage leads from the hall to the chamber with the relic | Lanternmoth, Gloomskitter |
| Storm | Charge three conductors before they run empty; every failed try gives 2 more seconds | Wyrmcoil, Tempest Kite, Skyrill |

A stone beside the court starts a puzzle again. When it is solved, two places of the island are healed and its guardian has
been calmed, the core opens and gives the fragment. Each ruin also hides a relic.

Code: `scripts/ruins/ruins.gd` (places), `scripts/ruins/sanctum.gd` (what they share), one file for each puzzle, `ruin_builder.gd`
(stones). A new ruin needs an entry in `data/ruins.json` and a script that extends `sanctum.gd`. Tests: `test_ruins.gd`; pictures:
`shot_ruins.gd -- --solved`.

## Resonance

Five pairs of islands belong together (`data/resonance.json`). When both are docked and restored and their ruins are open, light runs
between their cores and the pair gives its bonus. The page Resonance of the journal shows the pairs and what is missing.
Code: `scripts/world/resonance.gd`.

## Add your own island

Add an entry to `data/islands.json`:

| Field | Meaning |
|---|---|
| `id`, `name` | A unique short name, and the name on the screen |
| `position` | Where it drifts: right, up, back, in metres from the middle of home |
| `radius`, `depth`, `hills` | The size of its old, small form, whose trees and stones still stand in its middle. The real size is in its `.land` file |
| `seed` | Another number gives another shape |
| `price` | What it costs to pull |
| `grows` | How many of each: `tree`, `boulder`, `crystal`, `bush` (berries), `big_boulder`, `big_crystal` |
| `plants` | Number of flowers, ferns and mushrooms |
| `wild` | How many friendly and how many hostile creatures live there at the same time |
| `level` | The lowest and the highest level of its creatures |
| `cave` | Optional: `true` puts a cave in the middle |
| `waterfall` | Optional: its direction in radians |

Which species live there is in `data/species.json`: add the `id` of the island to their `lives`.

Its land comes from a design in `tools/world/<id>.py`, see [WORLD.md](WORLD.md). Let it drift between two headlands and about
690 m out, so that islands docked beside it have room. Then run `test_seams.gd`, and `test_islands.gd -- --only=room` and
`--only=<id>`: they check that every two islands fit side by side and walk all its roads.

## Files

| File | Content |
|---|---|
| `scripts/world/anchor.gd` | The steps, the rules, the path and the docking place |
| `scripts/world/anchor_view.gd` | Hologram, hook and chain |
| `scripts/world/world_sky_island.gd` | One island: its place, its old middle, when it is completed |
| `scripts/world/land.gd`, `land_field.gd`, `land_flora.gd`, `land_grass.gd` | The large land of an island, its trees and stones, small plants, grass |
| `scripts/world/world.gd` | The home island, and what grows back (`REGROW`) |
| `scripts/world/berry_bush.gd` | Berries that ripen again |

Textures and grass are measured from the middle of each island, so nothing slides while it moves.
