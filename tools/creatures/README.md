# Making a creature

`species/<id>.py` describes one creature and its saddle with the functions of `kit.py`. `species/mossback.py` is
the finished example: read it and the comments in `kit.py` first. All 24 creatures and the six bosses are modelled with `sculpt.py`,
see "Clay and paint". Species borrow helpers from each other (`riftclaw.py`, `ashstalker.py`, `stormshell.py`, `hollowjaw.py`,
`rimehorn.py`, `mycel_matron.py`): search for `from <id> import` before changing one of these.

    python tools/creatures/build.py mossback                      pictures only (concept art beside the model)
    python tools/creatures/build.py mossback --angles 0 90s 180   other views; s = with saddle; at most 3 at once
    python tools/creatures/build.py mossback --guide [0 0s 90]    the light and view of the field guide, beside the drawing
    python tools/creatures/build.py mossback --full               textures and GLB files in assets/creatures/<id>

Look at `tools/creatures/preview/<id>.png` (`<id>_guide.png` with `--guide`) after each build. Afterwards the game must import the new files:
`Godot --headless --path . --import`.

## Rules

- Metres, Z up. The creature looks along +Y, its left is -X, its feet stand on z = 0. Flying and floating ones hang
  above z = 0 at the height at which they hover.
- Follow the concept art in `docs/reference/<id>.png` and `<id>_saddle.png`: silhouette, proportions, colours, and
  every distinctive part. No bare balls and cylinders: melt bodies with `blend`, cover them with plates, feathers,
  leaves, spikes, wool lumps...
- Triangles: creature 14 000 - 24 000 (up to 37 000 where feathers, leaves or wool need it), all saddle layers together under 14 000. Many small leaves: `thin=True`.
- `build(k)` first makes the bones, then the creature (`k.layer` is None), then the saddle layers. Parts that straps
  should lie on need `fit=True` (the trunk; not legs, not loose leaves). Everything must be `add`ed before
  straps are laid.
- `k.view = 'right'` when the concept art looks to the right. `k.zoom` > 1 brings the camera nearer.

## Clay and paint (`sculpt.py`)

`from sculpt import *` also brings everything of `kit.py`. How a species is made with it:

1. `k.guide = dict(size, turn, high, at, wide, lens)`: the camera of the drawing, so that `--guide` shows both from the same side.
   `size` is (720, 598) for the upper row of the field guide and (720, 660) for the lower one. `k.guide_pose = {bone: (x, y, z)}` in
   degrees poses wings and tail for these pictures only.
2. **Clay**: `c = Clay(.02)`, then `c.ball`, `c.limb` (only the left half, x <= 0), `c.floor()` for flat soles, `body = c.mesh(8000)`.
   Shapes flow into each other over `soft` metres. This gives heavy legs, cheeks and shoulders in one skin.
   `c.near('leg', v)` tells how far points are from the shapes with this tag, for colours that follow the anatomy.
3. `skin_of(k, body)`: `on_body`, `hug`, `moss` now lie on this mesh.
4. **Parts**: `plume` (feathers, petals, leaves, ears), `slate` (stone), `plank` (split wood), `moss`, `bloom`, `gemstone`, `fin`, `eye2`, `line` (mouth).
5. **Paint**: the surfaces in `PAINT` (`hide`, `leafscale`, `coat`, `velvet`, `plume`, `quill`, `leaf2`, `timber`, `honey`...).
   `over=(colour, field, soft)` lays a second colour over the first with a border that stays sharp.
6. `k.texture = 2048` for these bodies, and `k.warm = True`: the bake corrects creams and purples for the cool light of the game (`.1` keeps strong purples, as on Sporefang; `k.green = 1` keeps teal from turning blue, as on Prismtail; `k.light = 1.4` keeps cream fur from turning brown, as on Lanternmoth).

7. `PAINT[...] = dict(..., lay=.75)`: skin under a lock or plate that lies on it keeps its colour. Without it the bake makes it dark, and
   that shows when a limb moves and the lock slides (Skyrill).

`--full` builds of several people wait in one line; four run at once (`BUILDS=2` for fewer, when memory is short).

- `group='bare'` (or `k.group = 'bare'` for several parts): what is in the way of the rider. The game hides it while the creature
  wears a saddle (`rig.gd`, `dress()`), for example the crystal of the Mossback or the blanket roll of the Coralstrider.
- `group='membrane'` (wings of the Lanternmoth, bell of the Dewbell): the game draws it see-through, 70 % solid and more where it glows.
  `group='membrane_clear'` (honey of the Honeydrift): glass, 36 % solid, with something that glows inside. The numbers are in `rig.gd`.
- Parts that lie on skin which bends (gills beside a wing) need the bone `'skin'`, else they sink in when it moves.
