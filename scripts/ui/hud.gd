extends CanvasLayer
## Heads-up display, pause menu and the game's function keys.
##
## Listens to building.gd's signals and never asks for anything per frame. During play no
## element takes mouse input. Esc pauses the tree; this node keeps running.

const Gfx = preload("res://scripts/core/gfx.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Widgets = preload("res://scripts/ui/hud_widgets.gd")
const Menu = preload("res://scripts/ui/pages/hud_menu.gd")
const PartIcons = preload("res://scripts/ui/hud_part_icons.gd")
const BuildMenu = preload("res://scripts/ui/pages/hud_build.gd")
const CraftMenu = preload("res://scripts/ui/pages/hud_craft.gd")
const Controls = preload("res://scripts/core/controls.gd")
const Keys = preload("res://scripts/core/keys.gd")
const CreatureParts = preload("res://scripts/ui/hud_creature.gd")
const CreaturePage = preload("res://scripts/ui/pages/hud_creatures.gd")
const Journal = preload("res://scripts/ui/pages/hud_journal.gd")
const Bag = preload("res://scripts/ui/pages/hud_inventory.gd")
const Story = preload("res://scripts/ui/journal/story.gd")

const EDGE := 18.0
const MIN_UI_SCALE := 0.82 # small windows enlarge the interface so that text stays readable
const HELP_SECONDS := 8.0
const GAIN_SECONDS := 1.2 ## how long "+3" stays in a counter
const MAX_TOASTS := 3
const ALWAYS_SHOWN := ["wood", "stone", "crystal", "berry"] # with that setting; other things only when there are some
const RECENT := 5000 # ms that a counter stays after it changed

var main: Node ## for the pages of the journal

var _player: Node
var _building: Node
var _atmosphere: Node
var _anchor: Node
var _saver: Node
var _creatures: Node

var _base: Control # as large as the window
var _root: Control # hidden while the menu is open
var _overlay: Control # toasts and FPS, above everything
var _menu: Menu
var _build: BuildMenu
var _craft: CraftMenu
var _health: Widgets.HealthBar
var _stamina: Widgets.StaminaBar
var _hurt: ColorRect
var _hurt_flash := 0.0
var _crosshair: Widgets.Crosshair
var _counters := {} # resource -> { box, icon, label, value, shown, tween, until, on, fade }
var _counter_row: HFlowContainer
var _slots: Array[Widgets.BlockSlot] = []
var _hotbar: HBoxContainer
var _part_name: Label
var _name_tween: Tween
var _prompt: VBoxContainer
var _prompt_text := ""
var _prompt_tween: Tween
var _dive_hint: Control # while the player swims
var _rise_hint: Control
var _stop_hint: Control # how to put the part away, while one is held
var _anchor_rows: Array = [] # replaces the usual hints while an island is chosen
var _creature_rows: Array = [] # comes before the other hints
var _card: CreatureParts.Card
var _mount: CreatureParts.MountPanel
var _page: CreaturePage
var _page_open := false
var _riding := false
var _aim := { "kind": "none" }
var _toasts: VBoxContainer
var _dial: Widgets.DayDial
var _dial_box: Control
var _clock: Label
var _fps_box: PanelContainer
var _fps: Label
var _help: PanelContainer
var _help_open := false
var _help_auto := false # opened by itself at the start: it makes room for a creature
var _gains: VBoxContainer
var choosing_island := Callable() ## whether the anchor is in use, see main.gd
var _resume_ticket := 0
var _build_open := false
var _craft_open := false
var _bag: Bag
var _bag_open := false
var _pages := {} # what systems added: name -> { page, key, covers }
var _open_page := ""
var _more_rows := {} # owner -> hints of a system
var _bars: Array[Control] = [] # they share the width of the hotbar
var _journal: Journal
var _journal_open := false
var _tracker: PanelContainer
var _tracked := ""
var _notices: Array = [] # large cards that wait: [kind, title, text]
var _notice: Control
var _challenge: PanelContainer
var _news: Label # the weather, under the clock
var _craft_closed := 0 # ticks; the key that closes the menu must not open it again
var _switching := false # from one tab of the pages to another


func setup(player: Node, building: Node, atmosphere: Node, anchor: Node = null, saver: Node = null, creatures: Node = null) -> void:
	_player = player
	_building = building
	_atmosphere = atmosphere
	_anchor = anchor
	_saver = saver
	_creatures = creatures


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var base := Control.new()
	_base = base
	base.theme = Style.theme()
	base.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_hurt = ColorRect.new()
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edges := ShaderMaterial.new()
	edges.shader = load("res://shaders/ui/hud_hurt.gdshader")
	_hurt.material = edges
	_hurt.visible = false
	base.add_child(_hurt)
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root = _layer(base)
	_build_counters()
	_build_dial()
	_build_hotbar()
	_build_aim()
	_build_help()
	_build = BuildMenu.new()
	_build.setup(_building, _resource_icon)
	base.add_child(_build)
	_build.closed.connect(close_build_menu)
	var tabs := PackedStringArray(["inventory"]) # those of the frame of the main pages
	if _creatures:
		tabs.append("friends")
	if main and main.get("discovery"):
		tabs.append("journal")
	tabs.append("craft")
	_build.chosen.connect(func(id: String, style: String) -> void:
		_building.choose(id, style)
		close_build_menu())
	_craft = CraftMenu.new()
	_craft.setup(_building, _creatures)
	_craft.tabs = tabs
	base.add_child(_craft)
	_craft.closed.connect(close_craft_menu)
	_building.bench_used.connect(open_craft_menu)
	_bag = Bag.new()
	_bag.setup(_building, _creatures, _build.icons)
	_bag.tabs = tabs
	base.add_child(_bag)
	_bag.closed.connect(close_inventory)
	if _creatures:
		_page = CreaturePage.new()
		_page.setup(_creatures, _building)
		_page.tabs = tabs
		base.add_child(_page)
		_page.closed.connect(close_creature_page)
		_page.ride_wanted.connect(func(creature: Node3D) -> void:
			close_creature_page()
			_creatures.ride(creature))
	if main and main.get("discovery"):
		_journal = Journal.new()
		_journal.setup(main)
		_journal.tabs = tabs
		base.add_child(_journal)
		_journal.closed.connect(close_journal)
	for page: Control in [_bag, _page, _journal, _craft]:
		if page:
			page.tab_wanted.connect(show_tab)
	_menu = Menu.new()
	_menu.controls = _controls()
	_menu.saving = not _automated()
	_menu.saver = _saver
	base.add_child(_menu)
	_menu.resumed.connect(close_menu)
	_overlay = _layer(base)
	_build_overlay()
	if _journal:
		_build_tracker()
		main.progress.message.connect(show_toast)
		main.progress.notice.connect(show_notice)
		main.progress.changed.connect(_refresh_tracker)

	_building.inventory_changed.connect(_on_inventory_changed)
	_building.selection_changed.connect(_on_selection_changed)
	_building.aim_changed.connect(_on_aim_changed)
	_building.harvested.connect(_on_harvested)
	_building.hotbar_changed.connect(_on_hotbar_changed)
	_building.part_placed.connect(_on_part_placed)
	_building.part_removed.connect(func(_at: Vector3, _kind: String) -> void: _crosshair.kick())
	_building.part_loosened.connect(func(_at: Vector3, _kind: String) -> void: _crosshair.kick())
	_building.taking_down.connect(_crosshair.set_share)
	_building.message.connect(show_toast)
	if _saver:
		_saver.message.connect(show_toast)
	if _anchor:
		_anchor.message.connect(show_toast)
		_anchor.prompt_changed.connect(func(rows: Array) -> void:
			_anchor_rows = rows
			_refresh_prompt())
	if _creatures:
		_creatures.message.connect(show_toast)
		_creatures.prompt_changed.connect(func(rows: Array) -> void:
			_creature_rows = rows
			_refresh_prompt())
		_creatures.card_changed.connect(func(card: Dictionary) -> void:
			var shown := _card.visible
			_card.show_card(card)
			if shown != _card.visible:
				_refresh_prompt()
			_place_prompt())
		_creatures.mount_changed.connect(_on_mount)
		_creatures.page_wanted.connect(open_creature_page)
		_creatures.bonded.connect(func(creature: Node3D) -> void:
			if not _automated(): # time to give it a name
				open_creature_page(creature))
	_player.health_changed.connect(_on_health_changed)
	_on_health_changed(_player.health, 0.0)
	_player.stamina_changed.connect(_stamina.set_stamina)
	_stamina.most = _player.MAX_STAMINA
	_stamina.set_stamina(_player.stamina, _player.tired)
	if Gfx.instance:
		Gfx.instance.changed.connect(_on_gfx_changed)
	get_window().size_changed.connect(_update_scale)
	base.resized.connect(_fit)
	_root.resized.connect(_layout)
	_update_scale()
	_fit()
	_layout()
	_on_inventory_changed()
	_on_gfx_changed()
	_select_slot(_building.selected, false)
	_crosshair.set_state("idle")

	var ticker := Timer.new()
	ticker.wait_time = 0.5
	ticker.autostart = true
	ticker.timeout.connect(_tick)
	add_child(ticker)
	_tick()
	_set_help(true)
	_help_auto = true
	get_tree().create_timer(HELP_SECONDS, false).timeout.connect(_set_help.bind(false))
	PartIcons.render(self, _building.parts, _on_icon)


func _layer(parent: Control) -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node # _fit() gives it its size


## The player can make everything that is shown during play smaller or larger. Pages keep their size.
func _fit() -> void:
	var share := clampf(float(_setting("ui_scale", 1.0)), 0.5, 2.0)
	for layer: Control in [_root, _overlay]:
		layer.scale = Vector2.ONE * share
		layer.size = _base.size / share
	Style.sharpen(get_viewport().get_oversampling() * share if share > 1.0 else 0.0)


func _setting(key: String, fallback: Variant) -> Variant:
	return Gfx.instance.value(key) if Gfx.instance else fallback


# --- Keys, pause ------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if _menu and _menu.waits_for_key():
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code == Keys.code("build_menu") and not get_viewport().gui_get_focus_owner() is LineEdit:
		if _build_open:
			close_build_menu()
		elif not _covered() and not _riding:
			open_build_menu()
		get_viewport().set_input_as_handled()
		return
	if tab() != "" and _page and code == Keys.code("creature_page") and not _typing():
		if _page_open:
			close_creature_page()
		else:
			show_tab("friends")
		get_viewport().set_input_as_handled()
		return
	if (code == Keys.code("inventory") or code == KEY_TAB) and (tab() != "" or not _covered()) and not _typing():
		if _bag_open:
			close_inventory()
		elif tab() != "":
			show_tab("inventory")
		else:
			open_inventory()
		get_viewport().set_input_as_handled()
		return
	for title: String in _pages:
		if _pages[title]["key"] != "" and code == Keys.code(_pages[title]["key"]) and not get_viewport().gui_get_focus_owner() is LineEdit:
			if _open_page == title:
				close_page()
			else:
				open_page(title)
			get_viewport().set_input_as_handled()
			return
	if _open_page != "" and code == Keys.code("use") and not get_viewport().gui_get_focus_owner() is LineEdit:
		close_page()
		get_viewport().set_input_as_handled()
		return
	if _journal and code == Keys.code("journal") and not get_viewport().gui_get_focus_owner() is LineEdit:
		if _journal_open:
			close_journal()
		elif tab() != "":
			show_tab("journal")
		else:
			open_journal()
		get_viewport().set_input_as_handled()
		return
	if _craft_open and code == Keys.code("use"):
		close_craft_menu()
		get_viewport().set_input_as_handled()
		return
	match code:
		KEY_ESCAPE:
			if _build_open:
				close_build_menu()
			elif _craft_open:
				close_craft_menu()
			elif _page_open:
				close_creature_page()
			elif _journal_open:
				close_journal()
			elif _bag_open:
				close_inventory()
			elif _open_page != "":
				close_page()
			elif _menu_open():
				_menu.back()
			else:
				open_menu()
		KEY_F1:
			if not _menu_open():
				_set_help(not _help_open)
		KEY_F2:
			_flip("shadows", "Shadows")
		KEY_F3:
			_flip("show_fps", "")
		KEY_F11:
			_flip("fullscreen", "")
		_:
			return
	get_viewport().set_input_as_handled()


## Letters go into a text field, such as the name of a friend.
func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


func _flip(key: String, title: String) -> void:
	if Gfx.instance == null:
		return
	var on: bool = not Gfx.instance.value(key)
	Gfx.instance.set_value(key, on)
	_menu.queue_save()
	if title != "":
		show_toast("%s %s" % [title, "on" if on else "off"])


func _menu_open() -> bool:
	return _resume_ticket % 2 == 1


# --- The main pages ---------------------------------------------------------

## Which tab of the frame is open, "" for none.
func tab() -> String:
	return "inventory" if _bag_open else ("friends" if _page_open else ("journal" if _journal_open else ("craft" if _craft_open else "")))


## Goes from the open page to another one of the frame, without a gap in between. A workbench that was used stays in use
## until the last page is closed.
func show_tab(id: String) -> void:
	var from := tab()
	if from == "" or from == id or id == "journal" and _journal == null or id == "friends" and _page == null:
		return
	if choosing_island.is_valid() and choosing_island.call():
		return
	var pages := { "inventory": _bag, "friends": _page, "journal": _journal, "craft": _craft }
	var bench: Variant = _building.bench
	_switching = true
	pages[from].swift = true
	pages[id].swift = true
	match from:
		"inventory": close_inventory()
		"friends": close_creature_page()
		"journal": close_journal()
		"craft": close_craft_menu()
	_craft_closed = 0
	_building.bench = bench if is_instance_valid(bench) else null
	match id:
		"inventory": open_inventory()
		"friends": open_creature_page()
		"journal": open_journal()
		"craft": open_craft_menu()
	pages[from].swift = false
	pages[id].swift = false
	_switching = false


## After a page: back to the game, unless another page or the menu follows.
func _back_to_game() -> void:
	_root.visible = true
	if not _switching:
		_building.bench = null
	if not _menu_open() and not _switching:
		Controls.capture()


func open_build_menu() -> void:
	_build_open = true
	_root.visible = false
	_set_help(false)
	_clear_toasts()
	Controls.release()
	_build.refresh()
	_build.open()


func close_build_menu() -> void:
	if not _build_open:
		return
	_build_open = false
	_build.close()
	_back_to_game()


func open_craft_menu() -> void:
	if _craft_open or _bag_open or _journal_open or _menu_open() or Time.get_ticks_msec() - _craft_closed < 250:
		return
	_craft_open = true
	_root.visible = false
	_set_help(false)
	_clear_toasts()
	_building.busy = true
	Controls.release()
	_craft.open()


func close_craft_menu() -> void:
	if not _craft_open:
		return
	_craft_open = false
	_craft_closed = Time.get_ticks_msec()
	_building.busy = false
	_craft.close()
	_back_to_game()


func open_creature_page(creature: Node3D = null) -> void:
	if _covered() or Time.get_ticks_msec() - _craft_closed < 250:
		return
	_page_open = true
	_root.visible = false
	_set_help(false)
	_clear_toasts()
	_building.busy = true
	Controls.release()
	_page.open(creature)


## Messages would cover the top of a page.
func _clear_toasts() -> void:
	_fps_box.visible = false # until _tick()
	for toast in _toasts.get_children():
		toast.queue_free()


func close_creature_page() -> void:
	if not _page_open:
		return
	_page_open = false
	_craft_closed = Time.get_ticks_msec()
	_building.busy = _player.mount != null or choosing_island.is_valid() and choosing_island.call()
	_page.close()
	_back_to_game()


func open_journal(tab := "") -> void:
	if _journal == null or _covered() or choosing_island.is_valid() and choosing_island.call():
		return
	_journal_open = true
	_notices.clear()
	if _notice:
		_notice.queue_free()
		_notice = null
	_set_help(false)
	_clear_toasts()
	_building.busy = true
	_root.visible = false
	Controls.release()
	_journal.open(tab)


func close_journal() -> void:
	if not _journal_open:
		return
	_journal_open = false
	_craft_closed = Time.get_ticks_msec()
	_building.busy = _player.mount != null or choosing_island.is_valid() and choosing_island.call()
	_journal.close()
	_back_to_game()


func open_inventory() -> void:
	if _covered() or choosing_island.is_valid() and choosing_island.call():
		return
	_bag_open = true
	_set_help(false)
	_clear_toasts()
	_building.busy = true
	_root.visible = false
	Controls.release()
	_bag.open()


func close_inventory() -> void:
	if not _bag_open:
		return
	_bag_open = false
	_craft_closed = Time.get_ticks_msec()
	_building.busy = _player.mount != null or choosing_island.is_valid() and choosing_island.call()
	_bag.close()
	_back_to_game()


# --- What systems add -------------------------------------------------------

## A page with open(), close() and `signal closed`, such as the map. With a `key` (an action of keys.gd) that key opens and
## closes it. `covers` hides the display behind it.
func add_page(title: String, page: Control, key := "", covers := true) -> void:
	_pages[title] = { "page": page, "key": key, "covers": covers }
	_base.add_child(page)
	_base.move_child(page, _menu.get_index())
	page.connect("closed", close_page)


## Returns whether it could be opened.
func open_page(title: String) -> bool:
	if not _pages.has(title) or _covered() or Time.get_ticks_msec() - _craft_closed < 250 or choosing_island.is_valid() and choosing_island.call():
		return false
	_open_page = title
	_set_help(false)
	_clear_toasts()
	_building.busy = true
	_root.visible = not _pages[title]["covers"]
	Controls.release()
	_pages[title]["page"].open()
	return true


func close_page() -> void:
	if _open_page == "":
		return
	var page: Control = _pages[_open_page]["page"]
	_open_page = ""
	_craft_closed = Time.get_ticks_msec()
	_building.busy = _player.mount != null or choosing_island.is_valid() and choosing_island.call()
	_root.visible = true
	page.close()
	if not _menu_open():
		Controls.capture()


## Another bar beside health and stamina.
func add_bar(bar: Control) -> void:
	_bars.append(bar)
	_root.add_child(bar)
	_root.move_child(bar, _stamina.get_index() + 1)
	_layout()
	_show_less()


## Takes such a bar away for as long as nobody needs it; the others share its place.
func leave_out(bar: Control, off: bool) -> void:
	if bar.get_meta("off", false) != off:
		bar.set_meta("off", off)
		_layout()
		_show_less()


## Something that is seen during play. If it has place(area: Vector2), it is told how large the display is.
func add_display(node: Control) -> void:
	_root.add_child(node)
	_root.move_child(node, _prompt.get_index())
	_layout()


## Hints of a system beside the crosshair, each [key glyph, text, amount, resource, whether it is a warning]. [] takes
## them away.
func set_rows(owner_name: String, rows: Array) -> void:
	if _more_rows.get(owner_name, []) == rows:
		return
	_more_rows[owner_name] = rows
	_refresh_prompt()


# --- Quest tracker and large notices ----------------------------------------

func _build_tracker() -> void:
	_tracker = PanelContainer.new()
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(12, 9)))
	_root.add_child(_tracker)
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(EDGE))
	_tracker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_refresh_tracker()


func _covered() -> bool:
	return _open_page != "" or _journal_open or _bag_open or _menu_open() or _build_open or _craft_open or _page_open


## A bar in the upper middle for races, storms and guardians. `value` from 0 to 1; "" hides it.
func show_challenge(title: String, value := 1.0, color := Style.ACCENT) -> void:
	if _challenge == null:
		_challenge = PanelContainer.new()
		_challenge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_challenge.add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(14, 7)))
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 5)
		_challenge.add_child(box)
		var label := Style.label("", Style.BODY, Style.TEXT, 700)
		label.name = "Title"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
		var bar := CreatureParts.Bar.new(color, 300.0)
		bar.name = "Bar"
		box.add_child(bar)
		_root.add_child(_challenge)
	_challenge.visible = title != ""
	if title == "":
		return
	_challenge.get_child(0).get_node("Title").text = title
	var bar: Control = _challenge.get_child(0).get_node("Bar")
	bar.color = color
	bar.set_value(value)
	_challenge.reset_size()
	_challenge.position = Vector2((_root.size.x - _challenge.get_combined_minimum_size().x) * 0.5, EDGE).round()


func _refresh_tracker() -> void:
	var quest: Dictionary = main.progress.shown()
	_tracker.visible = not quest.is_empty() and not _setting("hud_less", false) and not _help_reaches(_root.size.x - EDGE - 236.0) # no room for both
	if quest.is_empty():
		return
	var state: String = quest["id"]
	for goal: Dictionary in quest["goals"]:
		state += " %d" % mini(int(main.progress.fact(goal["fact"])), int(goal.get("need", 1)))
	if state == _tracked:
		return
	_tracked = state
	for child in _tracker.get_children():
		_tracker.remove_child(child)
		child.queue_free()
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 5)
	_tracker.add_child(box)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var title := Style.label(quest["title"], Style.BODY, Style.ACCENT, 700)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(Style.glyph(Keys.glyph("journal"), 18.0))
	for goal: Dictionary in quest["goals"]:
		box.add_child(Story.goal_row(main.progress, goal, 210.0, Style.SMALL))
	_tracker.reset_size()
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(EDGE))
	_tracker.offset_bottom += 84.0
	_tracker.offset_top += 84.0
	_place_prompt.call_deferred()


## A card at the left for things that matter: finished quests, technologies, recordings.
func show_notice(kind: String, title: String, text: String) -> void:
	_notices.append([kind, title, text])
	if _notice == null:
		_next_notice()


func _next_notice() -> void:
	if _notices.is_empty() or _notice != null or _covered():
		return # it would cover the page; see _tick()
	var entry: Array = _notices.pop_front()
	var box := PanelContainer.new()
	_notice = box
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color: Color = { "quest": Style.ACCENT, "tech": Style.SECOND, "record": Color("b9a7ff"), "fragment": Color("8dfff2"), "island": Color("9fe8a0"), "level": Style.SECOND }.get(entry[0], Style.ACCENT)
	box.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 14, Color(color, 0.7), Vector2(22, 12)))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	box.add_child(column)
	var small := Style.label({ "quest": "Finished", "tech": "New technology", "record": "Record found", "fragment": "Fragment of the Skyheart", "island": "Island", "level": "New level" }.get(entry[0], ""), Style.SMALL, color, 600)
	column.add_child(small)
	var large := Style.label(entry[1], 22, Style.TEXT, 700)
	column.add_child(large)
	if entry[2] != "":
		var body := Style.label(entry[2], Style.BODY, Style.MUTED)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size.x = 340
		column.add_child(body)
	_overlay.add_child(box)
	box.position = Vector2(EDGE, 96.0 if _overlay.size.x > 1240.0 else 170.0) # below the messages where these reach over it
	box.modulate.a = 0.0
	var stay := 2.2 + String(entry[2]).length() * 0.035
	var tween := box.create_tween()
	tween.tween_property(box, "modulate:a", 1.0, 0.25)
	tween.tween_interval(stay if _notices.size() < 3 else 1.4)
	tween.tween_property(box, "modulate:a", 0.0, 0.35)
	tween.tween_callback(func() -> void:
		box.queue_free()
		_notice = null
		_next_notice())


## In the saddle the hotbar makes room for the panel of the mount.
func _on_mount(info: Dictionary) -> void:
	_mount.show_mount(info)
	if _riding == info.is_empty():
		_riding = not info.is_empty()
		_show_less()
		_part_name.visible = not _riding
		_stop_hint.visible = not _riding and _building.selected >= 0
		_layout()
	elif _riding:
		_place_mount()


func _place_mount() -> void:
	_mount.size = Vector2.ZERO
	var need := _mount.get_combined_minimum_size()
	_mount.position = Vector2((_root.size.x - need.x) * 0.5, _root.size.y - EDGE - need.y).round()
	_health.position = Vector2((_root.size.x - _health.size.x - Widgets.HealthBar.HEART) * 0.5, _mount.position.y - 34.0).round()


func open_menu() -> void:
	if _menu_open() or not visible: # not visible: a picture is being taken
		return
	close_build_menu()
	close_craft_menu()
	close_creature_page()
	close_journal()
	close_inventory()
	close_page()
	_resume_ticket += 1 # odd while open; also cancels a resume that is still waiting
	get_tree().paused = true
	Controls.release()
	create_tween().tween_property(_root, "modulate:a", 0.0, 0.12)
	for toast in _toasts.get_children():
		toast.queue_free()
	_menu.open()
	_tick()


func close_menu() -> void:
	if not _menu_open():
		return
	_resume_ticket += 1
	var ticket := _resume_ticket
	_menu.close()
	_tick()
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.16)
	Controls.capture()
	# Unpause only once the click that closed the menu is over, so it never breaks a block.
	await get_tree().physics_frame
	await get_tree().physics_frame
	while ticket == _resume_ticket and _acting():
		await get_tree().physics_frame
	if ticket == _resume_ticket:
		get_tree().paused = false


func _acting() -> bool:
	for action in ["break_block", "place_block"]:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _menu and is_inside_tree() and not _automated():
		open_menu()


## Tests, screenshots and benchmarks keep the game running and never touch the settings file.
static func _automated() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out") or arg.begins_with("--bench"):
			return true
	return "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args()


# --- Health -----------------------------------------------------------------

func _on_health_changed(value: float, change: float) -> void:
	_health.most = _player.most_health()
	_health.set_health(value, change)
	if change < 0.0:
		_hurt_flash = 1.0
		close_build_menu() # to be able to defend oneself
		close_craft_menu()
		close_creature_page()
		close_journal()
		close_inventory()
		close_page()


func _process(delta: float) -> void:
	_hurt_flash = move_toward(_hurt_flash, 0.0, delta * 1.6)
	var low := 0.0
	if _health.value < _health.most * 0.3:
		low = 0.38 + 0.14 * sin(Time.get_ticks_msec() * 0.005)
	var swims: bool = _player.swimming and (not _riding or _player.riding.dives())
	_stop_hint.visible = _building.selected >= 0 and not _riding and not swims
	_dive_hint.visible = swims and not _player.diving
	_rise_hint.visible = swims and _player.diving
	var strength := maxf(_hurt_flash * 0.85, low)
	_hurt.visible = strength > 0.0
	if _hurt.visible:
		(_hurt.material as ShaderMaterial).set_shader_parameter("strength", strength)


# --- Layout -----------------------------------------------------------------

func _update_scale() -> void:
	var window := get_window()
	var stretch := minf(window.size.x / 1280.0, window.size.y / 720.0)
	var factor := clampf(MIN_UI_SCALE / maxf(stretch, 0.01), 1.0, 1.6)
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_factor = factor


func _layout() -> void:
	var area := _root.size
	# The hotbar shrinks when there are many block types.
	var count := maxi(_slots.size(), 1)
	var room := area.x - 2.0 * EDGE - 2.0 * 130.0
	var gap := 8.0
	var side := clampf((room - gap * (count - 1)) / count, 34.0, 68.0)
	for slot in _slots:
		slot.set_side(side)
	var width := side * count + gap * (count - 1)
	_hotbar.size = Vector2(width, side + Widgets.BlockSlot.LIFT)
	_hotbar.position = Vector2((area.x - width) * 0.5, area.y - EDGE - side - Widgets.BlockSlot.LIFT).round()
	_part_name.position = Vector2(area.x * 0.5 - 200.0, _hotbar.position.y - 52.0)
	for hint: Control in [_dive_hint, _rise_hint]:
		hint.position = Vector2(_hotbar.position.x + width - hint.get_combined_minimum_size().x, _hotbar.position.y - 54.0).round()
	_stop_hint.position = Vector2(_hotbar.position.x + width - _stop_hint.get_combined_minimum_size().x, _hotbar.position.y - 54.0).round()
	# Health, stamina and what systems added share the width of the hotbar.
	var bars := _bars.filter(func(bar: Control) -> bool: return not bar.get_meta("off", false))
	var half := floorf((width - 18.0 * (bars.size() + 1)) / (bars.size() + 2))
	_health.size.x = 250.0 if _riding else half
	_stamina.size.x = half
	for i in bars.size():
		bars[i].size.x = half
		bars[i].position = Vector2(_hotbar.position.x + (half + 18.0) * (i + 2), _hotbar.position.y - 20.0).round()
		bars[i].queue_redraw()
	_health.position = Vector2(_hotbar.position.x, _hotbar.position.y - 20.0).round()
	_stamina.position = Vector2(_hotbar.position.x + half + 18.0, _hotbar.position.y - 20.0).round()
	_health.queue_redraw()
	_stamina.queue_redraw()
	_counter_row.size.x = maxf(minf(area.x * 0.4, area.x * 0.5 - 140.0), 280.0) # the messages are in the middle
	if _riding:
		_place_mount()
	_crosshair.position = area * 0.5
	_gains.size = Vector2(120.0, 120.0)
	_gains.position = area * 0.5 - Vector2(60.0, 148.0)
	for node in _root.get_children():
		if node.has_method("place"):
			node.call("place", area)
	# Closer together where the list would not fit, and lifted over a hotbar that reaches it.
	var lines: GridContainer = _help.get_child(0)
	lines.add_theme_constant_override("v_separation", 5)
	if _help.get_combined_minimum_size().y > _hotbar.position.y - 28.0 - 64.0:
		lines.add_theme_constant_override("v_separation", 1)
	var help_right := EDGE + _help.get_combined_minimum_size().x + 8.0
	_help.offset_bottom = -EDGE if _hotbar.position.x > help_right else _hotbar.position.y - area.y - 28.0
	_help.offset_top = _help.offset_bottom
	_place_prompt()


# --- Resources --------------------------------------------------------------

func _build_counters() -> void:
	_counter_row = HFlowContainer.new()
	_counter_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_row.add_theme_constant_override("h_separation", 8)
	_counter_row.add_theme_constant_override("v_separation", 8)
	_counter_row.position = Vector2(EDGE, EDGE)
	_root.add_child(_counter_row)


func _add_counter(resource: String, amount: int) -> void:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(8, 5)))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 7)
	box.add_child(line)
	var icon := Style.picture(_resource_icon(resource), 30.0)
	icon.pivot_offset = Vector2(15, 15)
	line.add_child(icon)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -4)
	texts.custom_minimum_size.x = 44
	line.add_child(texts)
	var label := Style.label(str(amount), Style.LARGE, Style.TEXT, 700)
	texts.add_child(label)
	var title := Style.label(_building.item(resource)["name"], 12, Style.MUTED)
	texts.add_child(title)
	_counter_row.add_child(box)
	box.visible = false
	_counters[resource] = { "title": title, "gain": 0, "pop": null, "box": box, "icon": icon, "label": label, "value": amount, "shown": amount, "tween": null, "until": 0, "on": false, "fade": null }


## By default a counter is only there for a moment after it changed, or while the part in the hands needs it.
func _refresh_counters() -> void:
	var mode: String = _setting("hud_items", "recent")
	var held: Dictionary = _building.held()
	var needed: Dictionary = {} if held.is_empty() else _building.cost(held["id"], held["style"])
	var now := Time.get_ticks_msec()
	for resource: String in _counters:
		var counter: Dictionary = _counters[resource]
		var on: bool = mode == "always" and (counter["value"] > 0 or resource in ALWAYS_SHOWN) or mode == "recent" and (needed.has(resource) or now < counter["until"])
		if on == counter["on"]:
			continue
		counter["on"] = on
		var box: Control = counter["box"]
		if counter["fade"]:
			counter["fade"].kill()
		counter["fade"] = create_tween()
		if on:
			box.modulate.a = box.modulate.a if box.visible else 0.0
			box.visible = true
			counter["fade"].tween_property(box, "modulate:a", 1.0, 0.12)
		else:
			counter["fade"].tween_property(box, "modulate:a", 0.0, 0.3)
			counter["fade"].tween_callback(box.hide)


func _resource_icon(resource: String) -> Texture2D:
	return Style.resource_icon(resource)


func _on_inventory_changed() -> void:
	for resource: String in _building.inventory:
		var amount := int(_building.inventory[resource])
		if not _counters.has(resource):
			_add_counter(resource, 0 if is_node_ready() else amount)
			if not is_node_ready():
				continue
		var counter: Dictionary = _counters[resource]
		var change: int = amount - counter["value"]
		if change == 0:
			continue
		counter["value"] = amount
		counter["until"] = Time.get_ticks_msec() + RECENT
		_animate_count(counter, amount, change)
		if change > 0 and _setting("hud_items", "recent") != "never":
			_pop_gain(resource, change)
	_refresh_counters()
	_refresh_counts()
	_refresh_prompt()


func _animate_count(counter: Dictionary, amount: int, change: int) -> void:
	if counter["tween"]:
		counter["tween"].kill()
	var label: Label = counter["label"]
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	counter["tween"] = tween
	tween.tween_method(func(v: float) -> void:
		counter["shown"] = v
		label.text = str(roundi(v)), float(counter["shown"]), float(amount), clampf(absf(change) * 0.08, 0.1, 0.5))
	var flash := Style.ACCENT if change > 0 else Style.DANGER
	tween.tween_method(func(c: Color) -> void: label.add_theme_color_override("font_color", c), flash, Style.TEXT, 0.7)
	if change > 0:
		tween.tween_property(counter["icon"], "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 1.3).set_trans(Tween.TRANS_BACK)


## "+3" instead of the name for a moment, so that it covers nothing. What comes in meanwhile is added.
func _pop_gain(resource: String, amount: int) -> void:
	var counter: Dictionary = _counters[resource]
	var title: Label = counter["title"]
	if counter["pop"]:
		counter["pop"].kill()
	counter["gain"] += amount
	title.custom_minimum_size.x = maxf(title.custom_minimum_size.x, title.get_minimum_size().x) # the counter keeps its width
	title.text = "+%d" % counter["gain"]
	title.add_theme_font_override("font", Style.font(700))
	title.add_theme_color_override("font_color", Style.ACCENT)
	var tween := title.create_tween()
	counter["pop"] = tween
	tween.tween_property(title, "modulate:a", 1.0, 0.12).from(0.3)
	tween.tween_interval(GAIN_SECONDS)
	tween.tween_property(title, "modulate:a", 0.0, 0.15)
	tween.tween_callback(func() -> void:
		counter["gain"] = 0
		title.custom_minimum_size.x = 0.0
		title.text = _building.item(resource)["name"]
		title.remove_theme_font_override("font")
		title.add_theme_color_override("font_color", Style.MUTED))
	tween.tween_property(title, "modulate:a", 1.0, 0.15)


## The same gain above the crosshair, where the player is looking: one line for each resource.
func _on_harvested(resource: String, amount: int, _at: Vector3) -> void:
	_crosshair.kick()
	var row: HBoxContainer = _gains.get_node_or_null(NodePath(resource))
	if row == null:
		row = HBoxContainer.new()
		row.name = resource
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		row.add_child(Style.picture(_resource_icon(resource), 28.0))
		row.add_child(Style.outline(Style.label("", 24, Style.TEXT, 700)))
		row.set_meta("amount", 0)
		row.modulate.a = 0.0
		_gains.add_child(row)
	else:
		row.get_meta("tween").kill()
	row.set_meta("amount", int(row.get_meta("amount")) + amount)
	(row.get_child(1) as Label).text = "+%d" % row.get_meta("amount")
	var tween := row.create_tween()
	row.set_meta("tween", tween)
	tween.tween_property(row, "modulate:a", 1.0, 0.1)
	tween.tween_interval(0.8)
	tween.tween_property(row, "modulate:a", 0.0, 0.35)
	tween.tween_callback(row.queue_free)
	tween.tween_callback(row.set_name.bind("gone")) # the next gain gets a line of its own


# --- Hotbar -----------------------------------------------------------------

func _build_hotbar() -> void:
	_hotbar = HBoxContainer.new()
	_hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar.add_theme_constant_override("separation", 8)
	_root.add_child(_hotbar)
	for i in _building.hotbar.size():
		var slot := Widgets.BlockSlot.new()
		slot.key_text = str(i + 1) if InputMap.has_action("slot_%d" % (i + 1)) else ""
		slot.count = _stock(i)
		_hotbar.add_child(slot)
		_slots.append(slot)
	_health = Widgets.HealthBar.new()
	_root.add_child(_health)
	_stamina = Widgets.StaminaBar.new()
	_root.add_child(_stamina)
	_part_name = Style.outline(Style.label("", 18, Style.TEXT, 600))
	_part_name.size = Vector2(400, 26)
	_part_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_part_name.modulate.a = 0.0
	_root.add_child(_part_name)
	_stop_hint = _prompt_row([Keys.glyph("descend"), "Stop building", 0, "", false])
	_stop_hint.visible = false
	_root.add_child(_stop_hint)
	_dive_hint = _prompt_row([Keys.glyph("descend"), "Dive", 0, "", false])
	_rise_hint = _prompt_row([Keys.glyph("jump"), "Up", 0, "", false])
	for hint: Control in [_dive_hint, _rise_hint]:
		hint.visible = false
		_root.add_child(hint)


func _on_icon(key: String, icon: Texture2D) -> void:
	_build.icons[key] = icon
	_build.refresh()
	_show_slot_icons()


func _show_slot_icons() -> void:
	for i in _slots.size():
		var entry: Dictionary = _building.hotbar[i]
		_slots[i].icon = slot_icon(entry, _build.icons)
		_slots[i].queue_redraw()


static func slot_icon(entry: Dictionary, icons: Dictionary) -> Texture2D:
	if entry.is_empty():
		return null
	return Style.resource_icon(entry["id"]) if entry["style"] == "item" else icons.get(entry["id"] + "/" + entry["style"])


func _refresh_counts() -> void:
	for i in _slots.size():
		_slots[i].set_count(_stock(i))
	if _build_open:
		_build.refresh()
	if _craft_open:
		_craft.refresh()
	if _bag_open:
		_bag.refresh()


func _on_hotbar_changed() -> void:
	_show_slot_icons()
	_refresh_counts()


## How often the part in a slot can be built, or how much food there is. -1 for no number.
func _stock(index: int) -> int:
	var entry: Dictionary = _building.hotbar[index]
	if entry.is_empty():
		return -1
	if entry["style"] == "item":
		var amount: int = _building.count(entry["id"])
		return -1 if amount > 0 and _building.item(entry["id"])["group"] == "gear" else amount
	return _building.affordable(entry["id"], entry["style"])


func _held_name() -> String:
	var held: Dictionary = _building.held()
	if _building.held_item() != "":
		return _building.item(_building.held_item())["name"]
	return "" if held.is_empty() else _building.definition(held["id"])["name"]


func _on_selection_changed(index: int) -> void:
	_select_slot(index, true)
	_refresh_counters()
	_refresh_prompt()


func _select_slot(index: int, animate: bool) -> void:
	_stop_hint.visible = index >= 0 and not _riding
	_show_less()
	for i in _slots.size():
		if animate or i == index:
			_slots[i].set_selected(i == index, animate)
	if index < 0:
		_part_name.modulate.a = 0.0
		if _name_tween:
			_name_tween.kill()
		return
	var held: Dictionary = _building.held()
	(_stop_hint.find_child("Text", true, false) as Label).text = "Put away" if held.is_empty() else "Stop building"
	var plural: bool = not held.is_empty() and _building.definition(held["id"])["styles"].size() > 1
	_part_name.text = _held_name() + (" (%s)" % held["style"].capitalize() if plural else "")
	if _name_tween:
		_name_tween.kill()
	_name_tween = create_tween()
	_name_tween.tween_property(_part_name, "modulate:a", 1.0, 0.12)
	_name_tween.tween_interval(1.8)
	_name_tween.tween_property(_part_name, "modulate:a", 0.0, 0.5)


func _on_part_placed(_at: Vector3, _kind: String) -> void:
	_crosshair.kick()
	if _building.selected >= 0 and _building.selected < _slots.size():
		_slots[_building.selected].bump()


# --- Aim --------------------------------------------------------------------

func _build_aim() -> void:
	_prompt = VBoxContainer.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.grow_vertical = Control.GROW_DIRECTION_BOTH
	_prompt.add_theme_constant_override("separation", 5)
	_prompt.modulate.a = 0.0
	_root.add_child(_prompt)
	_card = CreatureParts.Card.new()
	_root.add_child(_card)
	_mount = CreatureParts.MountPanel.new()
	_root.add_child(_mount)
	_crosshair = Widgets.Crosshair.new()
	_root.add_child(_crosshair)
	_gains = VBoxContainer.new()
	_gains.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gains.alignment = BoxContainer.ALIGNMENT_END
	_gains.add_theme_constant_override("separation", 0)
	_root.add_child(_gains)


func _on_aim_changed(info: Dictionary) -> void:
	_aim = info
	_crosshair.hammer = info.get("kind", "none") != "harvestable"
	_refresh_prompt()


## Rebuilds the prompt only when what it says is different.
func _refresh_prompt() -> void:
	var kind: String = _aim.get("kind", "none")
	var can_place: bool = _aim.get("can_place", false)
	var problem: String = _aim.get("problem", "")
	var creature: bool = _card != null and _card.visible or not _creature_rows.is_empty() # then only what is about it
	var building: bool = not _building.held().is_empty() and not creature
	var rows: Array = [] # [glyph, text, amount, resource, warning]
	var state := "idle"
	if not _creature_rows.is_empty():
		rows.append_array(_creature_rows)
		state = "gather"
	if kind == "harvestable" and _aim.get("note", "") != "":
		rows.append(["", _aim["note"], 0, "", true])
	elif kind == "harvestable":
		state = "gather"
		rows.append(["mouse_left", "%s %s" % [_aim.get("verb", "Gather"), _aim.get("name", "")], int(_aim.get("amount", 0)), _aim.get("resource", ""), false])
	elif kind == "part":
		state = "block"
		if _aim.get("door", "") != "":
			rows.append([Keys.glyph("use"), "%s door" % _aim["door"], 0, "", false])
		if _aim.get("tower", false):
			rows.append([Keys.glyph("use"), "Pull an island", 0, "", false])
		if _aim.get("bench", false):
			rows.append([Keys.glyph("use"), "Craft", 0, "", false])
	var use: String = _aim.get("use", "")
	if use != "":
		state = "gather"
		rows.append(["" if use.begins_with("!") else Keys.glyph("use"), use.trim_prefix("!"), 0, "", use.begins_with("!")])
	var thing: String = _building.held_item()
	if thing != "" and not creature and _building.item(thing).has("verb") and _building.count(thing) > 0:
		rows.append(["mouse_right", "%s %s" % [_building.item(thing)["verb"], _held_name()], 0, "", false])
	if building:
		if can_place:
			state = "place" if kind != "harvestable" else state
			rows.append(["mouse_right", "Place %s" % _held_name(), 0, "", false])
			rows.append([Keys.glyph("rotate_part"), "Rotate", 0, "", false])
			if _aim.get("can_raise", false):
				rows.append([Keys.glyph("raise_part"), "Raise", 0, "", false])
		elif problem != "":
			state = "invalid" if kind in ["ground", "none"] else state
			rows.append(["mouse_right", problem, 0, problem.trim_prefix("Not enough ") if problem.begins_with("Not enough ") else "", true])
		if kind == "part":
			rows.append(["mouse_left", "Hold to take down %s" % _aim.get("name", ""), 0, "", false])
	for owner_name: String in _more_rows:
		rows.append_array(_more_rows[owner_name])
	if _riding:
		rows = []
	if not _anchor_rows.is_empty():
		rows = _anchor_rows
		state = "invalid" if rows[0][4] else "place"
	_crosshair.set_state(state)

	var text := str(rows)
	if text == _prompt_text:
		return
	_prompt_text = text
	if _prompt_tween:
		_prompt_tween.kill()
	_prompt_tween = create_tween()
	if rows.is_empty():
		_prompt_tween.tween_property(_prompt, "modulate:a", 0.0, 0.12)
		return
	for child in _prompt.get_children():
		_prompt.remove_child(child)
		child.queue_free()
	for row: Array in rows:
		_prompt.add_child(_prompt_row(row))
	_place_prompt()
	_prompt_tween.tween_property(_prompt, "modulate:a", 1.0, 0.12)
	# A place that fits is the normal case while building, so its hint does not stay.
	if can_place and _anchor_rows.is_empty() and kind != "harvestable" and not _keep_hint(kind):
		_prompt_tween.tween_interval(2.0)
		_prompt_tween.tween_property(_prompt, "modulate:a", 0.0, 0.5)


func _keep_hint(kind: String) -> bool:
	return not _creature_rows.is_empty() or _more_rows.values().any(func(rows: Array) -> bool: return not rows.is_empty()) or _aim.get("use", "") != "" or kind == "part" and (_aim.get("door", "") != "" or _aim.get("tower", false) or _aim.get("bench", false))


## The help list reaches further to the right than this.
func _help_reaches(x: float) -> bool:
	return _help_open and _help != null and EDGE + _help.get_combined_minimum_size().x + 8.0 > x


## The card stands above the prompt, both beside the crosshair and clear of the other parts of the display. What does
## not fit gives way: first the quest, then details of the card. Under the open help list neither is shown.
func _place_prompt() -> void:
	if _card == null or _help == null:
		return # still being built
	var area := _root.size
	var card_shown := _card.visible
	var gap := 90.0 if card_shown else 30.0
	_prompt.size = Vector2.ZERO
	var rows := _prompt.get_combined_minimum_size()
	_card.set_tight(false)
	var card := _card.get_combined_minimum_size() if card_shown else Vector2.ZERO
	var left := area.x * 0.5 + gap
	var width := maxf(card.x, rows.x)
	if _help_reaches(left):
		left = EDGE + _help.get_combined_minimum_size().x + 8.0
		if left + width > area.x - EDGE:
			if _help_auto and card_shown:
				_set_help(false) # comes back here
				return
			_card.modulate.a = 0.0
			_prompt.visible = false
			return
	_card.modulate.a = 1.0
	_prompt.visible = true
	if not card_shown:
		if _tracker:
			_tracker.modulate.a = 1.0
		_prompt.position = Vector2(left, area.y * 0.5 - rows.y * 0.5).round()
		return
	var bottom: float = (_mount.position.y if _riding else _health.position.y) - 8.0
	var top := EDGE + (_dial_box.get_combined_minimum_size().y if _dial_box else 34.0) + 8.0
	var under := top
	if _tracker and _tracker.visible:
		var quest := Rect2(_tracker.position, _tracker.size)
		if left + width > quest.position.x - 8.0:
			under = quest.end.y + 8.0
		var fits := card.y + 8.0 + rows.y <= bottom - under
		_tracker.modulate.a = 1.0 if fits else 0.0
		if fits:
			top = under
		else:
			left = minf(left + 48.0, area.x - EDGE - width) # it reaches up to the messages in the middle
	if card.y + 8.0 + rows.y > bottom - top:
		_card.set_tight(true)
		card = _card.get_combined_minimum_size()
	var high := card.y + 8.0 + rows.y
	_card.size = Vector2.ZERO
	_card.position = Vector2(left, clampf((area.y - high) * 0.5, top, maxf(top, bottom - high))).round()
	_prompt.position = Vector2(left, _card.position.y + card.y + 8.0).round()


func _prompt_row(row: Array) -> Control:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_theme_stylebox_override("panel", Style.panel(Style.INK, 10, Style.EDGE, Vector2(8, 4)))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 7)
	line.custom_minimum_size.y = 24
	box.add_child(line)
	if row[4]:
		line.add_child(Style.picture(_resource_icon(row[3]) if row[3] != "" else Style.blocked_icon(), 20.0))
	else:
		line.add_child(Style.glyph(row[0], 20.0))
	var text := Style.label(row[1], Style.BODY, Style.DANGER.lightened(0.2) if row[4] else Style.TEXT)
	text.name = "Text"
	line.add_child(text)
	if row[2] > 0:
		line.add_child(Style.label("+%d" % row[2], Style.BODY, Style.ACCENT, 700))
		line.add_child(Style.picture(_resource_icon(row[3]), 20.0))
	return box


# --- Clock, FPS, messages ---------------------------------------------------

func _build_dial() -> void:
	if _atmosphere == null or not "time_of_day" in _atmosphere:
		return
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(10, 5)))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	_dial = Widgets.DayDial.new()
	if _atmosphere.get_script():
		var constants: Dictionary = _atmosphere.get_script().get_script_constant_map()
		_dial.sunrise = constants.get("SUNRISE", _dial.sunrise)
		_dial.sunset = constants.get("SUNSET", _dial.sunset)
	line.add_child(_dial)
	_clock = Style.label("", 17, Style.TEXT, 600)
	_clock.custom_minimum_size.x = 48
	_clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_clock)
	_news = Style.label("", Style.SMALL, Style.MUTED, 600)
	_news.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_news)
	line.move_child(_news, 0)
	_root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(EDGE))
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_dial_box = box


func _build_overlay() -> void:
	_fps_box = PanelContainer.new()
	_fps_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_box.add_theme_stylebox_override("panel", Style.panel(Style.INK, 8, Style.EDGE, Vector2(8, 2)))
	_fps = Style.label("60 fps", Style.SMALL, Style.MUTED, 600)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_box.add_child(_fps)
	_overlay.add_child(_fps_box)
	_fps_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(EDGE))
	_fps_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if _dial_box:
		var top := EDGE + _dial_box.get_combined_minimum_size().y + 8.0
		_fps_box.offset_top = top
		_fps_box.offset_bottom = top

	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_theme_constant_override("separation", 6)
	_overlay.add_child(_toasts)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toasts.offset_top = 76.0


func _tick() -> void:
	var shown: bool = Gfx.instance == null or Gfx.instance.value("show_fps")
	var rate := "%d fps" % roundi(Engine.get_frames_per_second()) if shown else ""
	_fps.text = rate
	_fps_box.visible = shown and not _covered() # it would lie on the page
	_refresh_counters()
	_show_less()
	if _journal:
		if _notice:
			_notice.visible = not _covered()
		_next_notice()
		var news: String = main.sky.headline()
		if news != _news.text:
			_news.text = news
	_menu.show_fps(rate)
	if _dial:
		var hour := fposmod(float(_atmosphere.time_of_day), 24.0)
		_dial.set_hour(hour)
		var minutes := int(hour * 60.0) / 5 * 5
		var text := "%02d:%02d" % [minutes / 60, minutes % 60]
		if text != _clock.text:
			_clock.text = text


func _on_gfx_changed() -> void:
	_fit()
	_tick()
	if _tracker:
		_refresh_tracker()


## Leaves out what is not needed, if the player wants that.
func _show_less() -> void:
	var less: bool = _setting("hud_less", false)
	_hotbar.visible = not _riding and (not less or _building.selected >= 0)
	_health.visible = not less or _health.value < _health.most
	_stamina.visible = not _riding and (not less or _stamina.value < _stamina.most)
	for bar in _bars:
		bar.visible = not _riding and not bar.get_meta("off", false) and (not less or not "value" in bar or bar.value < bar.most)
	if _dial_box:
		_dial_box.visible = not less


func show_toast(text: String) -> void:
	if _menu_open():
		return # it would cover the page, which shows the new state anyway
	_toasts.offset_top = _overlay.size.y - 112.0 if tab() != "" or _open_page != "" else 76.0
	for child in _toasts.get_children():
		if child.get_meta("text") == text or _toasts.get_child_count() >= MAX_TOASTS:
			_toasts.remove_child(child)
			child.queue_free()
			break
	var box := PanelContainer.new()
	box.set_meta("text", text)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(18, 8)))
	var label := Style.label(text, 16)
	var room := minf(440.0, _overlay.size.x * 0.45) # between the large cards and the quest
	if label.get_minimum_size().x > room:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.x = room
	box.add_child(label)
	_toasts.add_child(box)
	box.modulate.a = 0.0
	box.scale = Vector2.ONE * 0.92
	box.pivot_offset = box.get_combined_minimum_size() * 0.5
	var tween := box.create_tween().set_parallel()
	tween.tween_property(box, "modulate:a", 1.0, 0.15)
	tween.tween_property(box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(box, "modulate:a", 0.0, 0.4).set_delay(1.4 + text.length() * 0.04)
	tween.chain().tween_callback(box.queue_free)


# --- Controls help ----------------------------------------------------------

func _controls() -> Array:
	var g := Keys.glyph
	return [
		[[g.call("move_forward"), g.call("move_left"), g.call("move_back"), g.call("move_right")], "Move"], [[g.call("sprint")], "Sprint"], [[g.call("jump")], "Jump, fly up, glide, let go"],
		[["mouse_left"], "Hold to gather or take down, pick, strike"], [[g.call("build_menu")], "Build menu"],
		[["1", "to", "8", "or", "mouse_wheel"], "Choose from the bar"], [["mouse_right"], "Place or eat what you hold"],
		[[g.call("rotate_part")], "Rotate"], [[g.call("raise_part")], "Raise a foundation, feed a friend"], [[g.call("switch_material")], "Material, hold to rebuild; stay or come"], [[g.call("descend"), "or", g.call("empty_hands")], "Stop building, fly down, dive"],
		[[g.call("use")], "Use, open, cook, sleep, feed, ride"], [[g.call("eat")], "Eat what fits best"], [[g.call("inventory"), "or", "Tab"], "Inventory"],
		[[g.call("journal")], "Journal"], [[g.call("map")], "Map and pins"], [[g.call("creature_page")], "Creatures and bestiary"], [[g.call("call_creatures")], "Call friends"], [[g.call("creature_attack")], "Friends attack"],
		[["mouse_left", "mouse_right", g.call("creature_special"), g.call("empty_hands")], "Attacks and boost of the mount"], [[g.call("hook")], "Grappling hook"], [[g.call("build_view")], "Building: view from above"],
		[["Ctrl", "+", "mouse_wheel"], "Zoom"],
		[[g.call("photo")], "Photo mode"], [["F1"], "Show or hide this list"], [["F2", "F3"], "Shadows, FPS counter"],
		[["F11"], "Fullscreen"], [["Esc"], "Pause and settings"],
	]


func _build_help() -> void:
	_help = PanelContainer.new()
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_theme_stylebox_override("panel", Style.panel(Color(Style.INK, 0.95), 12, Style.EDGE, Vector2(14, 11)))

	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 5)
	for entry: Array in _controls():
		grid.add_child(Menu.key_row(entry[0]))
		grid.add_child(Style.label(entry[1], 14))
	_help.add_child(grid)
	_root.add_child(_help)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, int(EDGE))
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.modulate.a = 0.0


func _set_help(open: bool) -> void:
	_help_open = open
	_help_auto = false
	if open:
		_help.move_to_front()
	_counter_row.modulate.a = 0.0 if open and _help.get_combined_minimum_size().y > _hotbar.position.y - 28.0 - EDGE - 48.0 else 1.0
	_place_prompt()
	if _tracker:
		_refresh_tracker()
	create_tween().tween_property(_help, "modulate:a", 1.0 if open else 0.0, 0.2)
