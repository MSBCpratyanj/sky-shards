# Sky Shards playtest handoff

**Tested commit** `c281223` · Godot 4.7.2 · Windows · 30 December 2026

**All five were reproduced after round 1 and are fixed** (see the table). The branch had changed after this test, including large HUD layouts, survival and the map. These images show actual game frames from the earlier run. The menu concept is design art.

## How to continue

When asked to address these findings, start with QA-01 and QA-02 together. Inspect the original PNGs at full size. Reproduce before editing and check the latest scripts. If the issue no longer occurs, record the tested conditions and skip the change. Preserve these originals and link new evidence separately. Use the hidden desktop and test profiles per [CLAUDE.md](../../../CLAUDE.md).

| ID | Suggested priority | Current status | Verification commit and evidence |
|---|---|---|---|
| [QA-01](#qa-01) | High | Fixed | "Fix the five findings of the playtest" · [140%](fixed/help_140.jpg) · [1024×576 tamed](fixed/help_1024.jpg), [wild](fixed/help_1024_wild.jpg). Beside the list if there is room; else the list is opaque and card and prompts wait. The list that opens by itself at the start goes when a creature is looked at |
| [QA-02](#qa-02) | Medium | Fixed | "Fix the five findings of the playtest" · [After pause and resume](fixed/after_pause_140.jpg) · [OpenGL](fixed/opengl_140.jpg). The quest moves away while the card needs its place |
| [QA-03](#qa-03) | Medium | Fixed | "Fix the five findings of the playtest" · [140%](fixed/gains_140.jpg) · [100%](fixed/gains_100.jpg). The gain stands in the counter instead of the name; one line for each resource above the crosshair |
| [QA-04](#qa-04) | Low | Fixed | "Fix the five findings of the playtest" · [317 and 170 in both](fixed/page_friends.jpg). `Record.whole()` is used everywhere |
| [QA-05](#qa-05) | High | Fixed | "Fix the five findings of the playtest" · [Same place and moment](fixed/house_on_grove.jpg). It was the tree just felled: its opened leaves closed while it sank away (20 of 20 measured, now 0) |

Checked by `tests/test_inventory.gd` (no overlap at 70, 100 and 140%, wild and tamed, list open and closed) and `tests/test_gathering.gd` (leaves).

## QA-01

**Help obscures creature prompts.** At 1280×720 set HUD size to 140%, approach a tamed Mossback, look at it and open F1. Help covers stats and key prompts. Repeat at 1024×576 with default scaling.

Inspect `scripts/hud.gd` (`_fit`, `_layout`, `_set_help`) and `scripts/hud_creature.gd`. Pass when the actions and card are readable without overlapping help. Check both wild and tamed targets.

![Help and Mossback overlap at 140%](keys-large.png)
[Compact window with dimmed action keys](compact-card_tame.png)

## QA-02

**Quest tracker covers creature identity.** In the same scene, track Awakening, hide F1, then pause and resume. The tracker still covers the species line. Inspect tracker positioning alongside the creature card. Pass when name, level, species and quest remain readable, including after resume.

![Tracker overlaps Mossback after hiding help](keys-no_help.png)
[After resume](keys-return.png)

## QA-03

**Pickup amounts cover other totals.** Gather several items with enough active counters to wrap onto a second row. Watch the orange gain over Fiber and the white gains near the crosshair. The bulk inventory fixture exaggerates this, but the Grove harvest reproduced it too.

Inspect `scripts/hud.gd` (`_refresh_counters`, `_pop_gain`) and harvest feedback. Pass when multiple gains and totals stay legible throughout the animation, including at 70%, 100% and 140%.

![Bulk pickup numbers overlapping](friends-card_wild.png)
[Grove harvest](anchor-house_on_grove.png) · [Single pickup control](hud-picked_up.png)

## QA-04

**Condition and Skills disagree.** Open K → Friends and select Rosa. Compare maximum health (278 vs 277) and stamina (183 vs 182). The smaller capture shows 167 vs 166 stamina. Values depend on the creature.

Inspect `scripts/hud_creatures.gd` for rounding versus integer formatting. Pass when both sections show identical maxima for the same creature before and after equipment and skill changes. No lost stats were demonstrated.

![Rosa's condition and skill totals](friends-page_friends.png)
[Second example at 1024×576](compact-page_friends.png)

## QA-05

**Pink foliage blocks the camera on Grove.** Dock Grove, build near the center and harvest as in `tests/test_anchor.gd` at `house_on_grove.png`. Both runs showed leaves filling most of the view. The test places the player directly. Also approach on foot and rotate the camera to distinguish sustained obstruction from a transient frame.

Inspect `scripts/player_camera.gd` and foliage visibility. Preserve terrain and prop placement. Pass when the player and work area remain visible under the canopy and the camera recovers when leaving it.

![Grove camera inside foliage](anchor-house_on_grove.png)
[Second run](anchor2-house_on_grove.png)

## Reproduction from project root

Use fresh output folders. The interface test prepares the roster and pickups. The anchor test produces the Grove shot. For the 140% case, the original temporary test is preserved as [a text fixture](keys.gd.txt). Review compatibility with the current test base before running it.

```powershell
$dir = Join-Path $PWD ("build/qa-recheck-" + (Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path "$dir/compact","$dir/grove","$dir/large" | Out-Null
$out = $dir.Replace('\','/')
Copy-Item docs/qa/c281223/keys.gd.txt "$dir/keys.gd"
powershell -ExecutionPolicy Bypass -File tools/run_hidden.ps1 -Limit 180 -GodotArgs "--fixed-fps 60 --script $out/keys.gd -- --preset=medium --out=$out/large"
powershell -ExecutionPolicy Bypass -File tools/run_hidden.ps1 -Limit 180 -Width 1024 -Height 576 -GodotArgs "--fixed-fps 60 --script res://tests/shot_interface.gd -- --preset=low --out=$out/compact"
powershell -ExecutionPolicy Bypass -File tools/run_hidden.ps1 -Limit 230 -GodotArgs "--script res://tests/test_anchor.gd -- --preset=medium --out=$out/grove"
```

Check the PNGs manually. Test exit codes alone missed these problems. After a verified change, update this table and [known issues](../../../memory/known_issues.md).

## Other evidence and limits

- Inventory passed 52 checks, menu navigation passed 10 and all eight journal tabs rendered. Taming and riding covered 24 species. This was scripted play with prepared states. The packaged executable and performance targets were not evaluated.
- Forward+ ran on Intel UHD 770 and OpenGL on GeForce GT 730. The five findings above were captured on Forward+. Cross-check OpenGL after changes.
- One launch crashed before reporting a GPU. The trace included Vulkan and NVIDIA libraries. The retry passed 81 energy checks. A headless null-material error did not recur with graphics enabled. Some shutdown logs reported resources still in use. Root causes remain unknown.
- Sky and wreck checks failed in combined runs but passed separately. Guardian tests needed split runs. Investigate shared state and timing before treating these as gameplay defects.
- Local archive, if retained, is `build/qa-c281223/report.html` with 146 images and logs including `powered.log`, `powered2.log`, `test_sky.log` and `test_wrecks.log`. The ten PNGs here are independent of that ignored folder.
