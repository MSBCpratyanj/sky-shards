# The Mycel Matron, Tidecrown, Facet

Three of the six bosses. What all have in common (court, warnings, weak point, phases, data) is in `BOSSES.md`.

## For the player

### The Mycel Matron, Queen of the Sleepers (level 8)

A walking queen of fungus. Her heart glows under a gown of shelves; she lifts it after her large attacks.

| Attack | Phase | What to do |
|---|---|---|
| Her arms, left and right | all | Step back, or close in behind her |
| Roots along lines | all | Stand between the lines. Her hands are in the ground then: the gown opens |
| Caps full of spores | all | Leave the marked places; a cloud stays there for some seconds |
| Sporelings | all | They walk to her and heal her. Beat all of them in time and she is close to falling |
| The whole floor | 2, 3 | Jump on one of the large caps just before the floor is full: it throws you over the roots |
| Sleep | 2, 3 | The picture grows dark and there are two of her. Strike the one whose lights still burn: that ends the dream |
| Waltz | 3 | She whirls through the court. Leave her line, then jump over the ring |

Leaves **Gill of the Matron** (trophy, 4 % more health while it stands) and once the charm **Dreamer's Gill**: standing still
heals four times as fast, and no poison, burn or root holds.

### Tidecrown, the Reef That Walks (level 10)

A crab as large as a house. A drowned palace stands on its back, a pearl lies under its shell.

| Attack | Phase | What to do |
|---|---|---|
| Claws from the side | all | Step back |
| The crusher from above | all | Leave the circle. The last time it stays stuck in the floor: the shell gapes |
| Rush, always sideways | all | Leave its line. After the last one the shell gapes |
| Bubbles | all | Shoot them. Whoever is caught breaks free by jumping or striking, else it hurts when it bursts |
| Geysers | all | Keep moving |
| Walls of water | 2, 3 | They are too high to jump. Stand where the floor stays dry |
| Spinning in its shell | 3 | Leave its lines and jump over the ring; nothing gets through the closed shell. Then it is dizzy |

Leaves **Pearl of the Reef** (trophy, 5 % more from gathering) and once the **Coral Edge**: all weapons do 12 % more harm.

### Facet, the Splitting Light (level 12)

Prisms that touch nothing float around a core. A guardian in the first phase, a spider in the second, a ring in the third.

| Attack | Phase | What to do |
|---|---|---|
| Fists | 1 | Leave the circle, then jump over the ring of light |
| A beam that splits in a prism | all | Walk along between the turning beams, or break the prism. Then the core is open |
| Mirrors | all | Stand behind one when Facet aims at you: the beam goes back and opens the core. Mirrors that still stand at the end shine themselves |
| Crystal rain | all | Keep moving |
| Images | 2, 3 | Three of them. Only the real one throws a shadow and has a burning core. Hit it and the images break |
| Leap | 2 | Leave the circle, jump over the ring |
| Wheel | 3 | It rolls through the court on a line; splinters fall where it stops |

Leaves **Heart of a Prism** (trophy, 5 % more energy) and once the charm **Splinter of Facet**: a second jump in the air, and light in the dark.

## Files

| File | Content |
|---|---|
| `scripts/bosses/mycel_matron.gd`, `tidecrown.gd`, `facet.gd` | The fights |
| `scripts/bosses/facet_rig.gd`, `data/facet.json` | Where each prism of Facet is, in three shapes and on the way between them; its poses |
| `scripts/bosses/double.gd` | A second body of a boss: the dream of the Matron, the images of Facet |
| `scripts/bosses/things.gd` | Meshes of `court_things.glb`, clouds, the dark veil, beams |
| `shaders/boss_prism`, `boss_tide`, `boss_bubble`, `boss_dream` | Glass of Facet, water, bubbles, sleep |
| `tools/creatures/colossus.py` | Helpers for models of 5 to 9 m |
| `tools/creatures/species/{mycel_matron,tidecrown,facet,court_things,boss_trophies}.py` | The models |
| `tests/shot_boss_b.gd` | Pictures of every phase and attack; `--bench` measures the fights |

## Changes

- **Facet's body**: the places of the prisms stand in `data/facet.json`, which both the model and the rig read. After changing a
  prism there build the model again (`python tools/creatures/build.py facet --full`). Poses there need no new model.
  A new shape is a function like `_in_ring()` in `facet_rig.gd` that returns both ends of a prism.
- **The Matron's gown** is moved in `pose_more()`: `petal1..8`, `lap1..7`, `tent1..8` turn around their own outward axes.
- **Tidecrown's shell** is the bone `crest1`; its hinge is at the back.
- **Things of a fight** (bubbles, sporelings, mirrors) are targets of the court. `court.clear()` removes them when a phase ends, so
  every list in a script checks whether its target is still in `court.targets`.
- A double must never be harder to tell than by light: the real one has its glow (`weak`) and, for Facet, its shadow.

## Speed

`shot_boss_b.gd --bench` on an Intel UHD 770, medium preset, 20 s in each phase, in the court made for the pictures. Other
programs ran at the same time, and single runs fell to 33 to 59 fps, the empty court too. The best run of each phase:

| Boss | Phase 1 | Phase 2 | Phase 3 |
|---|---|---|---|
| The Mycel Matron | 14.2 ms (70 fps) | 14.9 ms (67 fps) | 12.7 ms (79 fps) |
| Tidecrown | 14.0 ms (71 fps) | 13.3 ms (75 fps) | 13.1 ms (77 fps) |
| Facet | 14.3 ms (70 fps) | 14.7 ms (68 fps) | 13.6 ms (73 fps) |

Needs verification: the same on a quiet machine, and in the real dungeons.
