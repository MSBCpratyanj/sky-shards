# Speed before the expansion

Measured with `tests/speed/bench.gd` (`-- --bench --creatures --runs=low;medium`) at 1920x1080, nothing else running.
PC: Core i5-12500, 16 GB. Average frames per second / lowest 1 %.

| Graphics card | Preset | Normal view | 12 creatures in view |
|---|---|---|---|
| Intel UHD 770, Vulkan | low | 96-102 | 64 |
| Intel UHD 770, Vulkan | medium | 72 / 64 | 49.7 / 42.9 |
| Intel UHD 770, Vulkan | high | 22 | not measured |
| GT 730, OpenGL | low | 55-57 | 34 |
| GT 730, OpenGL | medium | 31.6 | 21.8 |

Medium on the UHD 770: 268 draw calls and 465,000 triangles normally (323 MB video memory);
341 draw calls and 989,000 triangles with 12 creatures (333 MB).
Per creature and frame: thinking 18 us, moving 97 us, pose 53 us.

Rule for the expansion: medium on the UHD 770 stays above 60 in the normal view; a loss of more than
about a tenth gets fixed before the next phase. Results after each phase are added below.

## After the expansion and the large islands

29 December 2026, same PC, 1280x720 window, nothing else running, `bench.gd` (`--places`, `--creatures`, `--village`, `--islands`).
The old version was measured again on the same evening, so that both had the same conditions.

| Intel UHD 770, Vulkan, medium | Before | Now |
|---|---|---|
| Normal view | 71-73 | 62-65 |
| Meadow, forest, lake, ridge, shore of the large home | - | 67, 62, 79, 73, 63 |
| 12 creatures with saddles close to the camera | 49.8 | 48.6 |
| Five houses in view | not measured | 65 |
| All five islands docked | - | 59 |
| Low preset, normal view | 96-102 | 96 |

| GT 730, OpenGL | Before | Now |
|---|---|---|
| Low | 51 | 37 |
| Medium | 28 | 24 |

Medium: about 600 draw calls and 1.0 to 1.1 million triangles (before: 270 and 465,000), 240 MB video memory.

What made it possible: medium has no SSAO any more (about 8 fps, hardly visible because the ground has its shade baked in) and
draws 3D at 85 % instead of 90 %; trees change to simpler models at 62 and 170 m; the trees of an island far away are one group
for each kind; the low preset changes models at 55 % of these distances.

After the bugs of issue 1 (30 December 2026; new trees, thicker water, swimming), UHD 770, normal view: medium 59 to 62 fps with
other programs open on the PC, High 16.5 (its better trees reach further now). Nothing was measured on an RTX card. With the
inventory and the stamina bar: medium 58.8 and 57.5.

12 creatures close to the camera stay below 60, as before. High and Ultra still need a dedicated graphics card.

## After round 1 of issue 1 (30 December 2026)

`bench.gd` with medium on the UHD 770, two launches of each version one after the other; each launch measures twice:

| | First measurement | Second measurement |
|---|---|---|
| before | 61.8 and 60.4 fps | 62.1 and 60.9 fps |
| after | 58.1 and 57.6 fps | 60.8 and 61.0 fps |

The first seconds after the start are about 3 fps slower, the reason was not looked for. Later there is no clear difference. Switched off one at a
time in the running game, the compass, the fruit, the hunger bar and the new systems each make less than 0.3 ms of a frame of 16 ms, which is no more
than two equal measurements differ.

## After round 2 of issue 1 (30 December 2026)

The same, two launches of each version in turn. The first two were disturbed by other programs on the computer (52 to 60 fps for both versions); the last:

| | First measurement | Second measurement | Draw calls |
|---|---|---|---|
| before | 60.0 fps | 61.8 fps | 701 |
| after | 60.3 fps | 61.7 fps | 715 |

## After the weapon models, diving and round 3 of issue 1 (30 December 2026)

UHD 770, medium, Vulkan, without vsync, in a hidden window, versions in turn, nothing else of the project running. Middle time of a frame with the
weapon in the hand (`shot_arms.gd --show=speed`), old model and new model, the better of two launches of each:

| | Old | New | Draw calls old, new |
|---|---|---|---|
| Crystal Blade | 15.1 ms | 15.1 ms | 641, 633 |
| Crystal Spear | 15.1 ms | 15.4 ms | 641, 631 |
| Dawn Blade | 16.4 ms | 17.1 ms (while striking 15.8 and 15.5) | 641, 631 |
| Crystal Crossbow | 15.6 ms | 15.3 ms | 643, 636 |

Five of the 16 launches were disturbed by other programs: they were slow with an empty hand too (both versions, down to 28 fps). Two equal
launches differ by up to 0.6 ms, so there is no difference that one could measure.

Everything together against round 2, two launches each: weapon in the hand 62.0 and 63.2 fps, before 62.9 and 62.4; shooting 59.0 and 60.8, before
63.1 and 62.4 (Crystal Crossbow).

At the lake of the home island (`shot_water.gd --show=speed`), two measurements: camera above the water 76.5 and 76.5 fps, below it 62.0 and
62.3 fps, 386 and 388 draw calls.

The packed game: with Vulkan on the UHD 770 one hitch of about 0.15 s at the very first dive, then 54 fps under water. With OpenGL on the
GT 730 1.9 s once, then 36 fps (45 above the lake).

## The outer sky, dungeons and bosses (31 December 2026)

UHD 770, medium, Vulkan, without vsync, in a hidden window. Each isle in 6 to 9 places, four rounds each (`bench_isles.gd`). Fastest and slowest place
and the lowest 1 % are from the best round of a place, the last column is the slowest round of all. Headless tests ran at the same time during frost,
ember and bones, so these three may be faster on a quiet computer:

| Isle | Fastest place, fps | Slowest place, fps | Lowest 1 % of all places, fps | Slowest round, fps |
|---|---|---|---|---|
| dunes | 115 (camp) | 80.8 (oasis) | 69 | 66.6 |
| frost | 115 (camp) | 80.6 (blue_hall) | 69 | 78.3 |
| ember | 95 (landing) | 79.7 (dungeon) | 61 | 71.1 |
| bones | 85 (pool) | 72.6 (cage) | 62 | 65.1 |
| salt | 106 (prisms) | 87.8 (terraces) | 74 | 75.9 |
| jungle | 76 (dungeon) | 65.3 (overlook) | 53 | 64.2 |
| mushroom | 84 (mere) | 69.0 (halfway) | 60 | 67.4 |
| coral | 102 (lagoon) | 76.4 (arches) | 66 | 65.6 |
| blossom | 74 (dungeon) | 61.5 (grove) | 46 | 60.5 |

Dungeons (`shot_dungeons.gd --bench`, frost and jungle halls): middle frame 7.7 to 10.4 ms in the halls and the court, 10.7 ms at the entrance of
the frozen isle, 14.5 ms at that of the jungle isle.

Bosses (`shot_boss_b.gd --bench`, Facet, Mycel Matron and Tidecrown in all three phases): 72 to 89 fps on average, the slowest 1 % of the frames 15 to 27 ms.
The other three bosses were not measured with this method. The hall and boss numbers come from one launch each.

The packed game: with Vulkan on the UHD 770 73 fps at the lake, 65 at the first dive (longest frame 21 ms), 92 in the fight with Sandmaw. With OpenGL on
the GT 730 42 fps at the lake, 35 at the first dive, 53 in the fight.

Nothing was measured on an RTX card.

## After the new creatures and bosses (31 December 2026)

UHD 770, medium, bakes finished, nothing else started by us. `bench.gd --creatures --runs=medium`, one launch:

| View | Average | Lowest 1 % |
|---|---|---|
| Normal, first measurement | 53.0 fps | 16.2 (start of the game) |
| 12 creatures close to the camera | 48.5 fps (48.6 before) | 42.9 |
| Normal, second measurement | 63.2 fps | 59.6 |

With 12 creatures 1.62 million triangles are drawn and 588 MB of video memory are used (361 MB before they came): the new textures are larger.
`creature_frame.gd`: 12 creatures cost about 3.6 ms per frame (19.2 instead of 15.6 ms). Bosses: [BOSSES_OF_CAP_REEF_LIGHT.md](BOSSES_OF_CAP_REEF_LIGHT.md),
"Speed". Not measured: the GT 730 with OpenGL, and Rimehorn, Cinderjaw and Sandmaw with their new models.
