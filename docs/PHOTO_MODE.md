# Photo mode

**F9** (can be changed under Controls). The display goes away, the world stands still, and the camera is free.

| Key | |
|---|---|
| W A S D, Space, C | Move, up, down. Shift: faster |
| Mouse button held | Look around |
| Mouse wheel | Zoom |
| Enter | Take the picture |
| Tab | Hide or show the panel |
| Esc or F9 | Leave |

The panel has zoom, tilt, time of day, soft focus, poses, "Show the player" and "The world goes on". The camera stays within 25 m
of you and does not go through the ground or walls. While the world goes on, you stand still and cannot be hurt.

Pictures are PNG files in `Pictures\Sky Shards`, in the size of the window. A message names the file.

Not possible while a page is open, asleep, in the overview for building, or while an island is being chosen. In the
saddle there are no poses, and the world stands still.

## For changes

`scripts/ui/photo_mode.gd` does the work, `scripts/ui/pages/hud_photo.gd` is the panel.

- **Nothing of the game is changed.** The hour is only shown (`atmosphere.show_hour()`); the clock stays, so saving meanwhile is right.
  What looks at the light asks `night_shown()`, what decides about the game asks `night_amount()`.
- `enter()` remembers what it takes (mouse, camera, pause, the pose of the player bone by bone) and `leave()` gives it back.
- Signs that are not part of the world (health bars, the part in the hand, the beam of the map) are on the render layer
  `Gfx.AIDS`, which this camera and that of the small home pictures leave out. Put new ones there too.
- What is laid out around the camera must also run while the game is paused, as `land_grass.gd` and `land_flora.gd` do.
- Soft focus needs the Forward+ renderer. With OpenGL its two rows are not there.
- Tests set `photo_mode.gd`'s `folder`; runs with `--script` never write into the pictures of the user.

Test: `test_photo.gd`. Pictures: `shot_photo.gd -- --out=<folder>`.
