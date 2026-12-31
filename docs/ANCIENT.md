# Ancient architecture

The five ruins and the anchor sanctuary at home are built from one kit of stone modules, all in code.
Reference picture: `docs/reference/overhaul/ancient_architecture.webp`.

| File | What is in it |
|---|---|
| `scripts/ancient/looks.gd` | the looks (stone, bronze, energy, leaf ...) and the colours of each place (`PLACES`) |
| `scripts/ancient/stonework.gd` | makes blocks, rings, vaults, bands, roots and leaves into one mesh, and the solids one walks on |
| `scripts/ancient/kit.gd` | the modules below |
| `scripts/ruins/ruin_builder.gd` | what every ruin has: court, dais, core with claws, way in, relic niche, reset stone |
| `scripts/ruins/<id>.gd` | the ruin itself: its modules and its puzzle |
| `scripts/world/spire.gd` | the anchor sanctuary on the home island |
| `scripts/ancient/tower.gd` | the anchor tower that players build, a small sanctuary; its solids are in `scripts/building/part_shapes.gd` |
| `shaders/world/ancient.gdshader` | one shader for all of it, one material per place |

## Modules (`kit.gd`)

| Module | What it is |
|---|---|
| `pillar`, `obelisk` | tapered pillars with lit slots, whole or broken, with buttresses |
| `arch`, `arch_rims`, `coping`, `lintel` | arches and beams, whole or fallen |
| `wall` | a wall in courses, with a door if wanted |
| `tile`, `socket`, `channel` | floor tiles, eyes of energy, channels between two places |
| `stairs`, `tier`, `pedestal` | steps with a smooth ramp to walk on, platforms, pedestals |
| `halo`, `dial` | pieces of a floating ring, toothed rings of the machines |
| `diamond` | a lit sign on a wall or a beam |
| `rubble`, `ivy`, `tuft`, `root`, `chain` | fallen stones, plants, cables |

`enter(at, turn)` ... `leave(before)` builds something in a space of its own. A module looks to -Z of its `turn`.

## Character of the places

| Place | Built as |
|---|---|
| Grove | garden temple, roots and ivy over a broken round gate |
| Quarry | mining works with machines and dials |
| Marsh | temple of purification, arcade and basins |
| Hollow | relay complex in the dark, its channels and four lamps give the light |
| Storm | temple of conductors, broken arc, spikes and cables |
| Home | sanctuary: two tiers, four pillars, cradle, floating ring |

## Rules

- The energy of a place follows its state: `strength()` gives 0..1 and goes to the uniform `power`.
- One mesh and one material per ruin, plus a second mesh for leaves that ends at 55 m. Moving parts are separate.
- Each mesh carries two simpler versions of its triangles (without chamfers, then without thin trim).
- Solids: a pillar is one tapered piece from the ground up. Nothing is wider than what is below it, there are no
  grooves a walker fits into half, and no face stands exactly upright on flat ground, because a capsule can stick there.
- The court is flat and free up to 8.6 m, because the guardians wake there.

Pictures: `tests/pictures/shot_ruins.gd` (`--only=`, `--views=`, `--solved`, `--night`, `--kit`) and `tests/pictures/shot_spire.gd`.
The first one also prints draw calls and triangles for each ruin.
