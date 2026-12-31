# Menus

All pages and windows share one frame, `scripts/ui/hud_frame.gd`, and one look, `scripts/ui/hud_style.gd`.

## The frame

A dark navy panel with a thin edge, the crystal emblem at the left of the head and a close button at the right.

- **Main pages** (`build_page(id)`): Inventory, Friends, Journal and Crafting. Tabs in the head instead of a title, a golden
  line below the open one, always 1216 x 668 points. The tabs change the page without closing (`show_tab()` in `hud.gd`).
- **Windows** (`build_window(title, area)`): Build, Campfire, Crate. A title in the head and their own size.
- The map fills the picture; it only uses the emblem, the panels and the close button.

`body` is the room for the content, `note` the text at the right in the head. In a window too small for it the frame is
scaled down as a whole. The UI scale of the settings only changes the display during play, not the pages.

| Key | Page |
|---|---|
| Inventory key, Tab | Inventory |
| Creature page key | Friends |
| Journal key | Journal |
| Use, at a workbench | Crafting |
| Build key | Build |
| Map key | Map |

Using a gate that is awake opens a small window of its own ("Gate of the ancients", `scripts/outer/travel_page.gd`): goals at the left, the chosen one at the right.

The same key, Esc, the close button or a click beside the page closes it. While a main page is open, the key of another one
goes there. Away from a workbench the Crafting tab only shows the recipes and says so; mending works everywhere, as before.

## The look

From the top: one large title, what it is, a line, the text, and at the bottom one golden button for the main action.
Lists stand at the left, the picture and the details of what is chosen at the right.

| Helper in `Style` | For |
|---|---|
| `chip()` | tabs inside a page; the chosen one is golden |
| `mark_chosen()` | cells, cards and rows that can be chosen: golden edge |
| `golden()`, `gild()` | the main button |
| `button()` | every other button |
| `card()`, `flat()` | a box for things that belong together |
| `divider()` | a thin line, also upright between left and right |
| `words()` | text that wraps |
| `scene(name, high)` | a wide picture of `assets/pictures/` with round corners, loaded once |

The wide pictures are views of the game itself. `tests/pictures/make_pictures.gd` makes them again after the look of the islands
changed (needs a window: `tools/run_hidden.ps1`), then `godot --headless --path . --import`.

## Adding things

**A page of a system:** extend `hud_frame.gd`, call `build_window()` in `_ready()`, fill `body`, give it `open()` with
`appear()` and `close()` with `vanish()`, and hand it to `hud.add_page(title, page, key)`. The frame has the signal `closed`.

**A main tab:** a line in `TABS` of `hud_frame.gd`, a page that calls `build_page(id)`, and its case in `tab()` and `show_tab()`
of `hud.gd`.

**A part of the journal:** a line in `PAGES` of `hud_journal.gd` and a script of that name in `scripts/ui/journal/` that extends
`page.gd`. It is made when it is first opened. Use `title()`, `entry()`, `main_button()`, `framed()` and `bar()` from there.

**A tab of a friend:** a line in `PAGES` of `hud_friend.gd` and a function for it, see `refresh()` there.

## Tests

- `tests/test_menus.gd`: keys and tabs, whether everything can be reached, and whether texts or buttons leave the frame or
  lie over each other, with empty and very full pages. Headless; parts with `--only=ways,reach,layout`.
- `tests/pictures/shot_menus.gd`: pictures of all pages, with `--size=`, `--ui=` and `--only=`.
