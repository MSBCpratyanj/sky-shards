# How the expansion fits in

`main.gd` creates every system and connects them with signals. Systems do not reach into each other: they report
facts to `progress.gd` and ask it for `bonus("key")`.

| File | Job |
|---|---|
| `scripts/progress/progress.gd` | facts, quests, knowledge, technologies, records, bonuses |
| `scripts/world/discovery.gd` | sighting, visiting and surveying islands; `here`, `place_at(at)`, `island(id)`, `title(id)`, `stage(id)` |
| `scripts/world/restoration.gd` | health of the islands; `help(id, kinds, by)` lets something mend a site |
| `scripts/machines/energy.gd` | energy networks and machines |
| `scripts/ruins/ruins.gd` | ruins, puzzles, fragments, resonance |
| `scripts/world/spire.gd` | the monument at home and the Skyheart |
| `scripts/sky/sky.gd` | calendar, weather, events, currents |
| `scripts/creatures/companions.gd` | mastery, expeditions, outposts |
| `scripts/wrecks/wrecks.gd` | what drifts past |
| `scripts/guardians/guardians.gd` | the guardians of the ruins |
| `scripts/world/land.gd` and `assets/world/*.land` | the large islands, WORLD.md |
| `scripts/ruins/ruin_props.gd` | models in the style of the builders: pylon, gem, basin, water |
| `scripts/ui/pages/hud_journal.gd`, `scripts/ui/journal/*.gd` | the journal; each tab extends `journal/page.gd` |

## For a new system

- `main.gd` creates it with `setup(main)`; everything else is reached through `main`: `main.player`, `.world`,
  `.building`, `.creatures`, `.atmosphere`, `.effects`, `.hud`, `.progress`, `.discovery`, `.sky` ...
- Report with `main.progress.note("fact", amount)` (counts), `.mark("fact")` (true once; returns whether it is new),
  `.reach("fact", value)`; pay with `.pay({wood: 3})`, `.have(price)` (what is missing, or ""), `.give(thing, amount)`.
- Rewards that may come only once: `.claim("key")`, `.learn_once("key", knowledge)`, `.find_record(id)`.
- Tell the player: `.message.emit("small line")`, `.notice.emit(kind, title, text)` with kind quest, tech, record,
  fragment or island. `main.hud.show_challenge(title, 0..1, color)` shows a bar, `show_challenge("")` hides it
  (`main.hud` may be null in tests).
- Something the player can use: any StaticBody3D with collision layer 1 and
  `main.building.make_usable(body, text_callable, action_callable)`. The text is what the use key does, "" for nothing,
  "!reason" when it is not possible now.
- Bonuses: `progress.bonus("key")` is the sum over technologies and sources. Keys: gather, regrow, health, keep, trust,
  creature_xp, mastery, work, expeditions (a number), expedition_time, survey, current, forecast (days), flight,
  wind_guard, energy, farm, restore, resonance, visitors, anchor_reach, anchor_speed, anchor_price.
- `save_data()` returns a dictionary that JSON can hold; `load_data(data)` gets it back, or `{}` for an older home, and
  must survive nonsense in it (`Save.number`, `Save.list`, `Save.to_place`).
- Tests extend `tests/support/expansion_test.gd` (own save folder, `use()`, `give()`, `stand()`, pictures with `view()` and
  `save()`).

Saving: `save_game.gd` keeps one versioned file. Version 3 added the expansion, version 4 the large islands (SAVING.md); older homes are brought up to date and
what they already contain counts as done (`progress.gd`, `recognise()`).

Rules: the ground in the old middle of the islands never changes (homes stand on it; WORLD.md). No new per-instance shader
values (OpenGL allows about 256). Lights only in the Vulkan renderer and at night. Pools instead of new nodes in play.
