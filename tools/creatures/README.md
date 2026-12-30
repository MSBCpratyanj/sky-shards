# Making a creature

`species/<id>.py` describes one creature and its saddle with the functions of `kit.py`. `species/mossback.py` is
the finished example: read it and the comments in `kit.py` first.

    python tools/creatures/build.py mossback                      pictures only (concept art beside the model)
    python tools/creatures/build.py mossback --angles 0 90s 180   other views; s = with saddle; at most 3 at once
    python tools/creatures/build.py mossback --full               textures and GLB files in assets/creatures

Look at `tools/creatures/preview/<id>.png` after each build. Afterwards the game must import the new files:
`Godot --headless --path . --import`.

## Rules

- Metres, Z up. The creature looks along +Y, its left is -X, its feet stand on z = 0. Flying and floating ones hang
  above z = 0 at the height at which they hover.
- Follow the concept art in `docs/reference/<id>.png` and `<id>_saddle.png`: silhouette, proportions, colours, and
  every distinctive part. No bare balls and cylinders: melt bodies with `blend`, cover them with plates, feathers,
  leaves, spikes, wool lumps...
- Triangles: creature 14 000 - 24 000, all saddle layers together under 14 000. Many small leaves: `thin=True`.
- `build(k)` first makes the bones, then the creature (`k.layer` is None), then the saddle layers. Parts that straps
  should lie on need `fit=True` (the trunk; not legs, not loose leaves). Everything must be `add`ed before
  straps are laid.
- `k.view = 'right'` when the concept art looks to the right. `k.zoom` > 1 brings the camera nearer.

## Bones

| Name | What |
|---|---|
| `root` | at 0, 0, 0. Parent of `body` only |
| `body` | middle of the trunk; everything hangs on it |
| `chest` | optional, front of a long trunk, child of `body` |
| `neck1`..`neckN`, `head`, `jaw` | in a row. Long serpents: neck bones forward and tail bones backward from `body` |
| `eye_l` | exactly at the eye ball, child of `head`. Blinking squashes it |
| `ear_l` | child of `head` |
| `leg1_l_a`, `_b`, `_c` | hip, knee, foot (the ankle, close above the ground, with `tail` at the toes). `leg1` is the front pair, then `leg2`... The knee must be a little bent. Two-legged: only `leg1` |
| `arm_l_a`, `_b`, `_c` | shoulder, elbow, hand: arms and scythes |
| `wing_l_a`, `_b`, `_c`; `wing2_l_a`... | shoulder, elbow, wrist. Rest pose: spread out to the sides, nearly level (the game raises, beats and folds them) |
| `tail1`..`tailN`; two tails: `tail_l_1`..`tail_l_N` | |
| `ant_l_1`..`ant_l_N` | feelers, eye stalks |
| `tent1_1`..`tent1_N`, `tent2_1`... | hanging arms, numbered around the body |
| `petal1`..`petalN` | around the head or bell, the bone at the foot of the petal, `tail` at its tip |
| `crest1`..., `fin1`... | anything else that may sway, child of what it grows on |

Only names ending in `_l` or containing `_l_` are written; the right side is made automatically (also for parts
with `mirror=True`). Soft parts get a list of bones, hard parts one bone.

`k.sockets(seat, hand, foot, parent, mouth, 'head', top)`: `seat` is the middle of the cushion's upper side,
`hand` the left end of the grip, `foot` the left stirrup step, `mouth` in front of the mouth, `top` a little above the
head (or the highest point). The rider is 1.8 m tall. So that arms and legs can reach, the hand is at most 0.48 m in front
of the seat and 0.15 - 0.35 m above it, 0.14 - 0.25 m to the side; the foot is at most 0.70 m from the seat, below it.

## Saddle layers

`k.layer = ...` before the parts. Each saddle needs all six, and each must add something visible:

| Layer | What |
|---|---|
| `saddle` | the basic saddle alone: seat, grip, straps with buckles, stirrups. Complete and well fastened |
| `reinforced` | metal rims, plates and fittings added at the first upgrade |
| `advanced` | glowing crystals and the finest details, added at the second |
| `armor` | protective plates for the creature |
| `bags` | satchels, rolls, crates |
| `decor` | banners, lanterns, reins |

All together look like the concept art. The seat faces forward, nothing covers the mouth, eyes, wings or joints, straps lie on
the body (use `k.girth`, `k.loop`, `k.on_body`), and nothing sticks through the place of the rider: 0.5 m wide and
1.1 m high above the seat.

## Bosses

As a creature, without saddle and `sockets`. What helps with a body of 5 to 9 m (see `species/sandmaw.py`):

| Call | Does |
|---|---|
| `large(2.5)` at the start | Coarser pieces of all kinds, so that the size does not cost triangles |
| `k.add(..., group='plate1')` | A mesh of its own with this name: it can be hidden or lit in the game |
| `k.preview`, `k.preview_hide`, `k.preview_box`, `k.preview_low`, `k.preview_from` | Pose, hidden meshes and view of the pictures only |
