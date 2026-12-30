# Next tasks

Everything in `docs/reference/EXPANSION_SPEC.md` and `docs/reference/OVERHAUL_SPEC.md` is built. State:
[current_progress.md](current_progress.md).

## Next

The user's list is issue 1 of the repository on GitHub. Bugs, stamina, inventory, hotbar, size of the display and round 1 (gathering,
weapons, survival, map) are done. The rest is divided into rounds; in a round each part is made in its own worktree and added one at a time:

- **Round 2:** levels of the player, which give the **existing knowledge points** (decided by the user: no second kind of points);
  creature menu like in ARK and a cleaner target card (retest [QA-01 to QA-05](../docs/qa/c281223/README.md) before changes); building (craft from crates nearby, upgrade wood to stone in place, camera from
  above); sky (better glider, grappling hook, weather effects, rewards of guardians and ruins).
- **Round 3:** new look of all menus. Pictures of every menu are in `docs/showcase/menus`. `docs/showcase/menu_concept.png` lies there
  uncommitted; ask the user whether it is their design. Sound and music (ask before downloading any file). Several homes, game modes
  (Cozy, Standard, Hard), photo mode.
- Then look again at the issue: jobs of creatures, breeding, abilities of mounts, wrecks.

Later: balance after real play (prices, damage, knowledge, how far one walks).

## Suggestions, not requested

| Task | Why |
|---|---|
| Give the crate a function, or remove it from the menu | it does nothing; round 2 can use it as storage |
| More wild creatures on the large islands | numbers are as before, for speed |
| Make 12 creatures at once faster | 49 fps, below 60 |
| Host packages outside git (release page, shared drive) | each one adds about 260 MB for good |

## Not planned

Spacecraft, multiplayer, talking characters (`docs/EXPANSION_ROADMAP.md`).
