# Dungeons

Below every isle of the outer sky lie halls of the ancients: three to five rooms to solve, a great door, the court of a boss and a treasure.
What the isles and bosses are: [OUTER_SKY.md](OUTER_SKY.md). The kit of stones: [ANCIENT.md](ANCIENT.md).

## For the player

- The entrance stands at the place `dungeon` of an isle. Walk up the steps and use the dark way down. Mounts stay outside; up to three friends that follow come along (not the very large ones). The others wait at the entrance.
- Each room has a tablet with a hint. Read it again after a while and it says more.
- A solved room lights its sign over the great door. When all of them shine, the door can be opened.
- Solved rooms stay solved. After a knock-out or a flight one comes to at the entrance, and the stone of light in the first hall brings one back to where one left off.
- Somewhere at the side of a way is a hidden chamber with a chest: behind a cracked wall (three strikes) or a loose stone.
- After the boss: the great chest, and a light that brings one back up. Three days later the dungeon wakes again with other rooms, stronger guards and better loot.
- The map shows a plan of the halls. Nothing can be built in there. Who saves inside wakes at the entrance.

| Room | What to do |
|---|---|
| Hall of light | Turn mirrors, and push one along its rail, until the beam opens every flower |
| Hall of weights | Heavy stones on plates open cages; the right weight on the pan makes the lift go up |
| Flooded hall | Wheels raise and lower the water. At the marked height the grating at the bottom opens: dive through, pull the lever, then fill the hall to cross it |
| Chasm | Stones come and go in a rhythm, every third one stays. A lever slows them. The rings above hold the grappling hook |
| Hall of chimes | Repeat the song. It is seen as well as heard |
| Hall of guards | Two or three waves. Light the bowls, or break the totems, or they hardly feel a blow |

## How it is made

| File | What it does |
|---|---|
| `scripts/dungeons/dungeons.gd` | The system `main.dungeons`: entrances, going in and out, friends, chests, days of rest, saving |
| `scripts/dungeons/plan.gd` | Which rooms, in which order and where: a pure function of `dice`, number of clears and level |
| `scripts/dungeons/run.gd` | The dungeon one is in: makes the rooms, shows the near ones, moves the lights, keeps the player inside |
| `scripts/dungeons/room.gd`, `rooms/*.gd` | Base of all rooms, and one script for each kind |
| `scripts/dungeons/mason.gd`, `dressing.gd` | Halls, vaults, lamps from the ancient kit, and what each biome brings in. They run on another thread |
| `scripts/dungeons/entrance.gd`, `gate.gd`, `chest.gd`, `plan_page.gd` | The portal on the isle, doors, chests, the page of the map |
| `scripts/dungeons/foe.gd`, `stand_in.gd` | Guards, and a simple boss for as long as `main.bosses` is missing |
| `data/dungeons.json` | Biomes (colours, fire, water, guards), hints, loot, days, tiers |
| `shaders/dungeons/deep_*.gdshader` | Flames, dust and petals, shafts of light, falling sand or lava, water, the beam |

**Light.** The rooms are far above the isle (`ABOVE`), where the shadows of the sun do not reach. So sun, moon, sky and weather are off while one is
inside (`atmosphere.indoors`). The light of all lamps is worked out once for each point of the mesh (`Mason.bake`, CUSTOM1, the shader `ancient` with
`LAMPLIT`); only the three nearest lamps and one at the player are real lights, for what moves.

**Making the rooms.** `build()` and the light run on a thread, `jobs()` makes the nodes in pieces of a few milliseconds. The first two cells are made during the fade, the
others while one plays. A wall of darkness stands before a room that is not ready.

**Speed.** Medium preset, Intel UHD 770, 1280 x 720 in a hidden window, look of the dunes, middle of 200 frames, while other tests ran on the same computer:
all halls, ways, court and treasure 9.5 to 14 ms with 8 to 31 draws. With a second game window on the same graphics chip the same rooms took 20 to 25 ms.
The entrance costs 6 draws and about 5 % of the frame of its isle.

## Changing something

- **A new room:** a script in `rooms/` that extends `room.gd` with `static design()` (pure, only what can be solved), `build()`, `furnish()`, `step()`, `settle()`, `clue()`; then `KINDS` and `PUZZLES` in `plan.gd`, `words` in the data, a sign in `goal.gd`, a name in `plan_page.gd`, a solver in the test.
- **A new biome:** a row in `biomes` of the data, one in `PLACES` of `scripts/ancient/looks.gd`, a function in `scripts/dungeons/dressing.gd`. Without them the look of `dunes` is used.
- Changing `design()`, `plan.gd` or the order of random calls gives a half solved dungeon other rooms: old numbers of solved rooms then belong to others. Nothing breaks, but do it seldom.
- Steps higher than about 0.1 m stop the player: give edges a slope (`solid_taper`).

Tests: `tests/test_dungeons.gd` (see its head), pictures and frame times: `tests/pictures/shot_dungeons.gd`.
