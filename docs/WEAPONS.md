# Weapon models

What the weapons do (harm, reach, price) is in [SURVIVAL.md](SURVIVAL.md). This is how they look, are held and move.

| Weapon | id | Model in `assets/weapons` | Triangles | Parts and materials in the file | In the game |
|---|---|---|---|---|---|
| Crystal Blade | `blade` | `crystal_blade.glb` | 5,584 | 66 meshes, 10 materials | 1 surface, 1 material |
| Dawn Blade | `star_blade` | `dawn_blade.glb` | 6,960 | 71 meshes, 15 materials | 1 surface, 1 material |
| Crystal Spear | `spear` | `crystal_spear.glb` | 7,724 | 38 meshes, 15 materials | 1 surface, 1 material |
| Crystal Crossbow | `crossbow` | `crystal_crossbow.glb` | 6,160 | 39 meshes, 11 materials | 1 surface, 1 material |
| Sunskipper | `sunskipper` | `sunskipper.glb` | 4,304 | 50 parts, 10 materials | 1 surface, 1 material |

The files are unchanged copies of the approved designs. The game does not need anything from `build/`.

## How a model gets into the hand

`scripts/weapons/weapon_shapes.gd` reads the entry `model` of the weapon in `data/weapons.json`:

| Value | Meaning |
|---|---|
| `file`, `size` | name in `assets/weapons`; size in the hand, 1 = as in the file |
| `grip` | the place that the fist closes around, in the file (x = to the tip, y = up) |
| `hold` | `blade`, `spear`, `crossbow` or `pistol`: how it lies in the hand and which poses it has |
| `front`, `support` | where shots begin; where the left hand carries it |
| `crystal`, `solid`, `edge` | materials with energy inside; parts of them that have none; parts that glow softly |
| `ribbon`, `string`, `bolt`, `pull` | parts that move, and how far the string is drawn |
| `energy`, `flow`, `flow_speed`, `lens`, `lamp` | colour, strength and pace of the energy; side crystals of a barrel; light at night |

All parts are put into one mesh once, when the weapon is needed for the first time. The colour of a part goes into `COLOR`, metallic and
roughness into `UV`, glow and kind into `UV2`. So a weapon is one draw call (and one for its shadow), and one shader,
`shaders/player/weapon.gdshader`, draws all of them: waves of energy inside the crystals, edges that catch the light, ribbons that swing,
the string and the bolt of the crossbow. It works the same with Vulkan and OpenGL.

Attachment to the right hand (`HOLDS` in `weapon_shapes.gd`; the arm hangs along -y, the palm looks to -x):

| Hold | Place in the hand (m) | Turn |
|---|---|---|
| `blade` | -0.050, -0.056, -0.006 | 0.25 rad around x: across the palm |
| `spear` | -0.044, -0.062, -0.006 | 0.25 rad around x |
| `crossbow` | -0.054, -0.056, 0.004 | -1.36 rad around x: on from the forearm |
| `pistol` | -0.056, -0.056, 0.004 | -1.36 rad around x |

## Poses

In `scripts/player/player_model.gd`, section "Weapons in the hand", all made in code:

- The fingers of both hands have bones of their own (`INDEX_R` to `THUMB_L` in `player_mesh.gd`) and close around the grip.
- Blades hang low beside the body and point up while running. The Crystal Blade strikes fast and level (`slash`), the Dawn Blade
  diagonally with the whole body (`cleave`); the hand turns so that the edge leads.
- The spear is carried in one hand with the tip up. For a thrust both hands take it: the right one pushes, the left one guides.
- The crossbow is carried upright beside the shoulder. For a shot the stock comes to the shoulder, the left hand goes under the rail,
  and it points exactly at the crosshair (`aim_at()`).
- `_keep_clear()` moves the hand aside when a knee would go through the weapon.
- While riding nothing is in the hand. While swimming the weapon trails along the forearm.

How long a blow takes and when it hits did not change: `pause` and `wait` in `data/weapons.json`.

## Effects

In `scripts/weapons/weapons.gd`, section "The weapon in the hand", and `scripts/core/effects.gd`. All of them come from pools.

| Weapon | Effect |
|---|---|
| Crystal Blade | cyan trail and sparks; the crystal flares when it hits |
| Dawn Blade | slow molten energy, golden trail, embers and a warm flash when it hits; a small lamp without shadow at night, not with the low graphics |
| Crystal Spear | short cyan trail, crystals that fly on in the direction of the thrust, ribbons that stay behind when it moves |
| Crystal Crossbow | flash and recoil, the string snaps forward and is drawn again, the bolt leaves with a cyan trail and sticks for 3 s. It lies in the weapon again when the next shot is possible, and not at all without ammunition |
| Sunskipper | the crystal is dim after a shot and fills up; a bolt of light that bursts where it hits; dark without ammunition |

## Icons

`tests/pictures/make_weapon_icons.gd` renders `assets/icons/<id>.png` (512 x 512, transparent) from the models, all with the same light and
distance to the border. Mipmaps must stay on in the `.import` files, else they flicker when they are small.

## Changing or adding a model

1. Put the `.glb` into `assets/weapons` (tip along +x, up +y, no textures needed) and run `godot --headless --path . --import`.
2. Set `file`, `size`, `grip` and `hold` in `data/weapons.json`. Names of parts and materials are those in the file.
3. Run `tests/pictures/make_weapon_icons.gd` with `tools/run_hidden.ps1` and import again.
4. `test_weapons.gd --part=4` checks triangles, values, aim, clearance from the body, effects and leaks; add the weapon to `MODELS`
   and `VALUES` there. `tests/pictures/shot_arms.gd -- --weapon=<id>` takes pictures of every pose.

A weapon that is new in the game also needs an entry in `items.json` (`hand: true`) and `recipes.json`.
