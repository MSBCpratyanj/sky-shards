extends Control
## The creature screen (K): the list of friends with the page of one of them (hud_friend.gd), the saddle store, and the
## bestiary. creatures.gd carries out everything that is pressed here.

signal closed
signal ride_wanted(creature: Node3D)

const Style = preload("res://scripts/hud_style.gd")
const Parts = preload("res://scripts/hud_creature.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Friend = preload("res://scripts/hud_friend.gd")
const Taming = preload("res://scripts/creatures/taming.gd")

const SIZE := Vector2(1184, 664)
const PAGES := Friend.PAGES ## of a friend

var chosen: Node3D
var away := "" ## uid of a friend that is not here, when its page is open

var _creatures: Node3D
var _building: Node3D
var _tabs := {}
var _tab := "friends"
var _centre: CenterContainer
var _friends_page: HBoxContainer
var _roster: VBoxContainer
var _friend: Friend
var _body: Control # the other pages
var _tween: Tween
var _live := {} # bars and labels of the friend that change while the page is open
var _kind := "mossback"
var _title: Label
var _dirty := false


func setup(creatures: Node3D, building: Node3D) -> void:
	_creatures = creatures
	_building = building


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.5)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			closed.emit())
	_centre = CenterContainer.new()
	_centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_centre)
	resized.connect(_fit)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = SIZE
	panel.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 18, Style.EDGE, Vector2(18, 14)))
	_centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	for entry: Array in [["friends", "Friends"], ["saddles", "Saddle store"], ["bestiary", "Bestiary"]]:
		var button := Parts.button(entry[1], func() -> void:
			_tab = entry[0]
			refresh())
		button.toggle_mode = true
		top.add_child(button)
		_tabs[entry[0]] = button
	_title = Style.label("", Style.BODY, Style.MUTED)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_title)
	var shut := Parts.button("", func() -> void: closed.emit())
	shut.name = "Close"
	shut.icon = Parts.icon("close")
	shut.flat = true
	shut.tooltip_text = "Close"
	shut.add_theme_constant_override("icon_max_width", 20)
	top.add_child(shut)

	_friends_page = HBoxContainer.new()
	_friends_page.size_flags_vertical = SIZE_EXPAND_FILL
	_friends_page.add_theme_constant_override("separation", 14)
	column.add_child(_friends_page)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 212
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_friends_page.add_child(scroll)
	_roster = VBoxContainer.new()
	_roster.size_flags_horizontal = SIZE_EXPAND_FILL
	_roster.add_theme_constant_override("separation", 6)
	scroll.add_child(_roster)
	_friend = Friend.new()
	_friend.setup(_creatures, _building, _live)
	_friend.ride_wanted.connect(func(creature: Node3D) -> void: ride_wanted.emit(creature))
	_friends_page.add_child(_friend)
	_body = MarginContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_body)
	_creatures.changed.connect(func() -> void: _dirty = true)
	_building.inventory_changed.connect(func() -> void: _dirty = true)
	_fit()


## In a very small window the whole page becomes smaller.
func _fit() -> void:
	var share := minf(1.0, minf((size.x - 16.0) / SIZE.x, (size.y - 16.0) / SIZE.y))
	if share <= 0.0:
		return
	_centre.scale = Vector2.ONE * share
	_centre.size = size / share


## Opens at a friend, or for a wild one at what is known about its kind.
func open(creature: Node3D = null, tab := "friends") -> void:
	_tab = tab
	if creature and not creature.tamed():
		_tab = "bestiary"
		_kind = creature.r.species
	elif creature:
		chosen = creature
		away = ""
	refresh()
	visible = true
	_fade(1.0)


func close() -> void:
	_fade(0.0)
	_tween.tween_callback(func() -> void:
		hide()
		_friend.clear())


func _fade(to: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, 0.12)


func _process(_delta: float) -> void:
	if not visible:
		return
	if _friends_page.visible and away == "" and not is_instance_valid(chosen):
		refresh() # that friend is gone
	# Not while a button is held down: it would be gone before it is let go.
	if _dirty and not get_viewport().gui_get_focus_owner() is LineEdit and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		refresh()
	if _tab == "friends":
		_friend.update()


## Shows a page of the friend: a key of PAGES.
func show_page(id: String) -> void:
	_tab = "friends"
	_friend.show_page(id)
	refresh()


func refresh() -> void:
	_dirty = false
	for tab: String in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
	Parts.empty(_body)
	_live.clear()
	_title.text = "Rider level %d   (%d / %d)     %d of %d species found" % [_creatures.rider["level"], _creatures.rider["xp"], _creatures.rider_needs(), _creatures.seen.size(), Species.order().size()]
	var known := _tab == "friends" and _choose()
	_friends_page.visible = known
	_body.visible = not known
	if known:
		_friends()
		return
	_friend.clear()
	match _tab:
		"friends":
			var text := Style.label("You have no friends yet. Look at a wild creature: the card beside it tells how to win it over.", Style.LARGE, Style.MUTED)
			text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_body.add_child(text)
		"saddles":
			_saddles()
		"bestiary":
			_bestiary()


# --- Friends ----------------------------------------------------------------

## Makes sure that somebody is chosen. Returns false if there is nobody.
func _choose() -> bool:
	var friends: Array = _creatures.friends()
	if _creatures.away(away) == null:
		away = ""
	if friends.is_empty() and away == "" and not _creatures.absent.is_empty():
		away = _creatures.absent[0].uid
	if away == "" and (not is_instance_valid(chosen) or chosen not in friends):
		chosen = friends[0] if not friends.is_empty() else null
	return away != "" or chosen != null


func _friends() -> void:
	Parts.empty(_roster)
	for friend: Node3D in _creatures.friends():
		_roster.add_child(_friend_row(friend.r, _creatures.sign_of(friend), away == "" and friend == chosen, func() -> void:
			chosen = friend
			away = ""
			refresh()))
	for record: Record in _creatures.absent:
		_roster.add_child(_friend_row(record, ["star", _creatures.companions.where(record.uid), Style.SECOND], record.uid == away, func() -> void:
			away = record.uid
			refresh()))
	if away != "":
		_friend.show_friend(_creatures.away(away), null)
	else:
		_friend.show_friend(chosen.r, chosen)


## `does`: a sign as in creatures.gd sign_of().
func _friend_row(r: Record, does: Array, on_page: bool, pressed: Callable) -> Control:
	var button := Parts.button("", pressed)
	Parts.mark_chosen(button, on_page)
	button.custom_minimum_size = Vector2(196, 62)
	var here: bool = _creatures.away(r.uid) == null
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	button.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
	var picture := Style.picture(Parts.portrait(r.species), 48.0)
	picture.modulate.a = 1.0 if here else 0.5
	line.add_child(picture)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 1)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(texts)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	var name := Style.label(r.title(), 16, Style.TEXT, 700)
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	texts.add_child(row)
	row.add_child(Style.label("Lv. %d" % r.level, 12, Style.MUTED))
	if r.points > 0 and here:
		row.add_child(Style.picture(Parts.icon("star"), 13.0))
	row.add_child(Style.picture(Parts.icon(does[0]), 14.0))
	var note := Style.label(does[1], 12, Style.MUTED if here and does[2] == Style.SECOND else does[2])
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.clip_text = true
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(note)
	button.tooltip_text = does[1]
	return button


# --- Saddles ----------------------------------------------------------------

func _saddles() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_body.add_child(column)
	column.add_child(Style.label("Saddles that nobody wears. A workbench makes new ones and improves them." if not _creatures.gear.is_empty() else "The store is empty. A workbench makes saddles.", Style.BODY, Style.MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	for saddle: Dictionary in _creatures.gear:
		var info := Species.get_info(saddle["species"])
		var line := HBoxContainer.new()
		line.custom_minimum_size.x = 316
		line.add_theme_constant_override("separation", 10)
		grid.add_child(Parts.framed(line))
		line.add_child(Style.picture(Parts.portrait(saddle["species"] + "_saddle"), 74.0))
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 4)
		line.add_child(texts)
		texts.add_child(Parts.words(info["saddle"]["name"], Style.BODY, Style.TEXT, 226))
		texts.add_child(Style.label("%s, for %s" % [Species.TIERS[saddle["tier"]], info["name"]], Style.SMALL, Style.MUTED))
		var bar := Parts.Bar.new(Parts.COLORS["xp"], 150.0)
		bar.set_value(float(saddle["wear"]) / 100.0)
		texts.add_child(bar)
		if saddle["wear"] < 99.0:
			texts.add_child(Parts.action("Mend", func() -> void: _creatures.repair(saddle), _creatures.missing({ "repair_kit": 1 }) != "", "Needs a repair kit"))


# --- Bestiary ---------------------------------------------------------------

func _bestiary() -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	_body.add_child(line)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	line.add_child(grid)
	for id in Species.order():
		var known: bool = _creatures.seen.has(id)
		var button := Parts.button("", func() -> void:
			_kind = id
			refresh())
		Parts.mark_chosen(button, id == _kind)
		button.custom_minimum_size = Vector2(106, 122)
		grid.add_child(button)
		var inside := VBoxContainer.new()
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		inside.add_theme_constant_override("separation", 0)
		button.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
		var picture := Style.picture(Parts.portrait(id), 88.0)
		picture.size_flags_horizontal = SIZE_SHRINK_CENTER
		if not known:
			picture.modulate = Color(0.0, 0.0, 0.03, 0.75)
		inside.add_child(picture)
		var label := Style.label(Species.get_info(id)["name"] if known else "?", 12, Style.TEXT if known else Style.MUTED, 600)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inside.add_child(label)
	var page := VBoxContainer.new()
	page.custom_minimum_size.x = 360
	page.add_theme_constant_override("separation", 6)
	line.add_child(page)
	var info := Species.get_info(_kind)
	if not _creatures.seen.has(_kind):
		page.add_child(Style.label("Not found yet", Style.TITLE, Style.MUTED, 700))
		page.add_child(Parts.words("It lives on: %s." % _homes(info), Style.BODY, Style.MUTED, 360))
		return
	var seen: Dictionary = _creatures.seen[_kind]
	page.add_child(Style.label(info["name"], Style.TITLE, Style.TEXT, 700))
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	page.add_child(tags)
	tags.add_child(Parts.tag(Species.title(info["rarity"]), Species.RARITY_COLOR[info["rarity"]]))
	tags.add_child(Parts.tag("Hostile" if Species.hostile(info) else "Friendly", Style.DANGER if Species.hostile(info) else Parts.COLORS["trust"]))
	tags.add_child(Parts.tag(info["temper"], Style.ACCENT))
	page.add_child(Parts.words(info["about"], Style.BODY, Style.TEXT, 360))
	var way: String = info["tame"]["way"]
	var how: String = Taming.HARD_WAYS["still_hostile" if way == "still" else way] if Species.hostile(info) else Taming.WAYS[way][0]
	if "%d" in how:
		how = how.replace(" (%d more)", "")
	if "%s" in how:
		how = how % _creatures._list(info["tame"].get("gift", {}))
	var foods: Array = info["food"].keys()
	foods.sort_custom(func(a: String, b: String) -> bool: return info["food"][a] > info["food"][b])
	for row: Array in [["Lives on", _homes(info)], ["Awake", { "day": "by day", "night": "at night", "both": "day and night" }[info["active"]]], ["Taming", how + ("." if Species.hostile(info) else ", then feed it.")],
			["Eats", ", ".join(PackedStringArray(foods))], ["Moves", Friend.MODES[info["ride"]["mode"]]], [info["special"]["name"], info["special"]["about"]], ["Saddle", "%s (rider level %d)" % [info["saddle"]["name"], Species.saddle_level(_kind, 0)]],
			["So far", "%d tamed, %d beaten%s" % [seen["tamed"], seen["beaten"], ", ridden" if seen["ridden"] else ""]]]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 10)
		page.add_child(pair)
		var left := Parts.words(row[0], Style.SMALL, Style.MUTED, 92)
		left.size_flags_vertical = SIZE_SHRINK_BEGIN
		pair.add_child(left)
		pair.add_child(Parts.words(row[1], Style.BODY, Style.TEXT, 258))


func _homes(info: Dictionary) -> String:
	var names := PackedStringArray()
	for place: String in info["lives"]:
		names.append("the home island" + (" at night" if Species.hostile(info) else "") if place == "home" else place.capitalize())
	return ", ".join(names)
