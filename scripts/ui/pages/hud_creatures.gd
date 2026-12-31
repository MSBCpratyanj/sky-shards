extends "res://scripts/ui/hud_frame.gd"
## The creature screen (K): the list of friends with the page of one of them (hud_friend.gd), the saddle store, and the
## bestiary, each with its own chip. creatures.gd carries out everything that is pressed here.

signal ride_wanted(creature: Node3D)

const Parts = preload("res://scripts/ui/hud_creature.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Friend = preload("res://scripts/ui/pages/hud_friend.gd")
const Taming = preload("res://scripts/creatures/taming.gd")

const CHIPS := 48.0 ## what stays free for them at the top of the left side
const SIDE := Friend.SIDE
const PAGES := Friend.PAGES ## of a friend

var chosen: Node3D
var away := "" ## uid of a friend that is not here, when its page is open

var _creatures: Node3D
var _building: Node3D
var _tabs := {}
var _tab := "friends"
var _friends_page: HBoxContainer
var _roster: VBoxContainer
var _friend: Friend
var _body: Control # the other pages
var _live := {} # bars and labels of the friend that change while the page is open
var _kind := "mossback"
var _dirty := false


func setup(creatures: Node3D, building: Node3D) -> void:
	_creatures = creatures
	_building = building


func _ready() -> void:
	build_page("friends")
	_friends_page = row(14)
	body.add_child(_friends_page)
	var list := column(0)
	list.custom_minimum_size.x = 236
	_friends_page.add_child(list)
	list.add_child(_gap())
	_roster = scrolled(list, 8)
	_friend = Friend.new()
	_friend.setup(_creatures, _building, _live)
	_friend.ride_wanted.connect(func(creature: Node3D) -> void: ride_wanted.emit(creature))
	_friends_page.add_child(_friend)
	_body = MarginContainer.new()
	body.add_child(_body)
	var chips := row(8)
	chips.size_flags_horizontal = SIZE_SHRINK_BEGIN
	chips.size_flags_vertical = SIZE_SHRINK_BEGIN
	body.add_child(chips)
	for entry: Array in [["friends", "Your friends"], ["saddles", "Saddle store"], ["bestiary", "Bestiary"]]:
		var chip := Style.chip(entry[1], func() -> void:
			_tab = entry[0]
			refresh())
		chips.add_child(chip)
		_tabs[entry[0]] = chip
	_creatures.changed.connect(func() -> void: _dirty = true)
	_building.inventory_changed.connect(func() -> void: _dirty = true)


## The room of the chips, which lie over the left side.
func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = CHIPS
	return gap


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
	_show_chosen()
	appear()


## The one whose page it is may stand further down in a long list.
func _show_chosen() -> void:
	await get_tree().process_frame # the rows get their places first
	for row: Button in _roster.get_children():
		if row.button_pressed:
			(_roster.get_parent() as ScrollContainer).ensure_control_visible(row)


func close() -> void:
	vanish()
	if swift:
		_friend.clear()
	else:
		_tween.tween_callback(_friend.clear)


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
	note.text = "Rider level %d  (%d / %d)      %d of %d species found" % [_creatures.rider["level"], _creatures.rider["xp"], _creatures.rider_needs(), _creatures.seen.size(), Species.order().size()]
	var known := _tab == "friends" and _choose()
	_friends_page.visible = known
	_body.visible = not known
	if known:
		_friends()
		return
	_friend.clear()
	match _tab:
		"friends":
			var page := column(12)
			page.alignment = BoxContainer.ALIGNMENT_CENTER
			page.size_flags_horizontal = SIZE_SHRINK_CENTER
			page.custom_minimum_size.x = 780
			_body.add_child(page)
			page.add_child(Style.scene("friends", 260.0))
			page.add_child(Style.label("You have no friends yet", 30, Style.TEXT, 700))
			page.add_child(Style.words("Look at a wild creature: the card beside it tells how to win it over.", 18, Style.MUTED))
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
	button.custom_minimum_size = Vector2(200, 70)
	var here: bool = _creatures.away(r.uid) == null
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	button.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	var picture := Style.picture(Parts.portrait(r.species), 56.0)
	picture.modulate.a = 1.0 if here else 0.5
	line.add_child(picture)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 1)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(texts)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	var name := Style.label(r.title(), 17, Style.TEXT, 700)
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name)
	var facts := row(5)
	facts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_child(facts)
	facts.add_child(Style.label("Lv. %d" % r.level, Style.SMALL, Style.MUTED))
	if r.points > 0 and here:
		facts.add_child(Style.picture(Parts.icon("star"), 13.0))
	facts.add_child(Style.picture(Parts.icon(does[0]), 14.0))
	var doing := Style.label(does[1], Style.SMALL, Style.MUTED if here and does[2] == Style.SECOND else does[2])
	doing.size_flags_horizontal = SIZE_EXPAND_FILL
	doing.clip_text = true
	doing.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	facts.add_child(doing)
	button.tooltip_text = does[1]
	return button


# --- Saddles ----------------------------------------------------------------

func _saddles() -> void:
	var page := column(10)
	_body.add_child(page)
	var gap := _gap()
	gap.custom_minimum_size.y -= 10.0
	page.add_child(gap)
	page.add_child(Style.label("Saddles that nobody wears. A workbench makes new ones and improves them." if not _creatures.gear.is_empty() else "The store is empty. A workbench makes saddles.", Style.BODY, Style.MUTED))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scrolled(page).add_child(grid)
	for saddle: Dictionary in _creatures.gear:
		var info := Species.get_info(saddle["species"])
		var line := HBoxContainer.new()
		line.custom_minimum_size.x = 350
		line.add_theme_constant_override("separation", 10)
		grid.add_child(Parts.framed(line))
		line.add_child(Style.picture(Parts.portrait(saddle["species"] + "_saddle"), 90.0))
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 4)
		line.add_child(texts)
		texts.add_child(Parts.words(info["saddle"]["name"], 16, Style.TEXT, 246))
		texts.add_child(Style.label("%s, for %s" % [Species.TIERS[saddle["tier"]], info["name"]], Style.SMALL, Style.MUTED))
		var bar := Parts.Bar.new(Parts.COLORS["xp"], 150.0)
		bar.set_value(float(saddle["wear"]) / 100.0)
		texts.add_child(bar)
		if saddle["wear"] < 99.0:
			texts.add_child(Parts.action("Mend", func() -> void: _creatures.repair(saddle), _creatures.missing({ "repair_kit": 1 }) != "", "Needs a repair kit"))


# --- Bestiary ---------------------------------------------------------------

func _bestiary() -> void:
	var line := row(18)
	_body.add_child(line)
	var left := column(0)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(left)
	left.add_child(_gap())
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scrolled(left).add_child(grid)
	for id in Species.order():
		var known: bool = _creatures.seen.has(id)
		var button := Parts.button("", func() -> void:
			_kind = id
			refresh())
		Parts.mark_chosen(button, id == _kind)
		button.custom_minimum_size = Vector2(107, 124)
		grid.add_child(button)
		var inside := VBoxContainer.new()
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		inside.add_theme_constant_override("separation", 0)
		button.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
		var picture := Style.picture(Parts.portrait(id), 92.0)
		picture.size_flags_horizontal = SIZE_SHRINK_CENTER
		if not known:
			picture.modulate = Color(0.0, 0.0, 0.03, 0.75)
		inside.add_child(picture)
		var label := Style.label(Species.get_info(id)["name"] if known else "?", Style.SMALL, Style.TEXT if known else Style.MUTED, 600)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inside.add_child(label)
	line.add_child(Style.divider(true))
	var page := column(7)
	page.custom_minimum_size.x = SIDE
	line.add_child(page)
	var portrait := Style.picture(Parts.portrait(_kind), 150.0)
	if not _creatures.seen.has(_kind):
		portrait.modulate = Color(0.0, 0.0, 0.03, 0.75)
	page.add_child(Style.card(portrait, Vector2(12, 4), Style.CELL.darkened(0.12)))
	var info := Species.get_info(_kind)
	if not _creatures.seen.has(_kind):
		page.add_child(Style.label("Not found yet", 28, Style.MUTED, 700))
		page.add_child(Parts.words("It lives on: %s." % _homes(info), Style.BODY, Style.MUTED, SIDE))
		return
	var seen: Dictionary = _creatures.seen[_kind]
	page.add_child(Style.label(info["name"], 28, Style.TEXT, 700))
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	page.add_child(tags)
	tags.add_child(Parts.tag(Species.title(info["rarity"]), Species.RARITY_COLOR[info["rarity"]]))
	tags.add_child(Parts.tag("Hostile" if Species.hostile(info) else "Friendly", Style.DANGER if Species.hostile(info) else Parts.COLORS["trust"]))
	tags.add_child(Parts.tag(info["temper"], Style.ACCENT))
	page.add_child(Parts.words(info["about"], Style.BODY, Style.TEXT, SIDE))
	var way: String = info["tame"]["way"]
	var how: String = Taming.HARD_WAYS["still_hostile" if way == "still" else way] if Species.hostile(info) else Taming.WAYS[way][0]
	if "%d" in how:
		how = how.replace(" (%d more)", "")
	if "%s" in how:
		how = how % _creatures._list(info["tame"].get("gift", {}))
	var foods: Array = info["food"].keys()
	foods.sort_custom(func(a: String, b: String) -> bool: return info["food"][a] > info["food"][b])
	for fact: Array in [["Lives on", _homes(info)], ["Awake", { "day": "by day", "night": "at night", "both": "day and night" }[info["active"]]], ["Taming", how + ("." if Species.hostile(info) else ", then feed it.")],
			["Eats", ", ".join(PackedStringArray(foods))], ["Moves", Friend.MODES[info["ride"]["mode"]]], [info["special"]["name"], info["special"]["about"]], ["Saddle", "%s (rider level %d)" % [info["saddle"]["name"], Species.saddle_level(_kind, 0)]],
			["So far", "%d tamed, %d beaten%s" % [seen["tamed"], seen["beaten"], ", ridden" if seen["ridden"] else ""]]]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 10)
		page.add_child(pair)
		var what := Parts.words(fact[0], Style.SMALL, Style.MUTED, 86)
		what.size_flags_vertical = SIZE_SHRINK_BEGIN
		pair.add_child(what)
		pair.add_child(Parts.words(fact[1], 14, Style.TEXT, 330))


func _homes(info: Dictionary) -> String:
	var names := PackedStringArray()
	for place: String in info["lives"]:
		names.append("the home island" + (" at night" if Species.hostile(info) else "") if place == "home" else place.capitalize())
	var progress := _creatures.get_node_or_null("../Progress")
	var hidden := 0
	for island: Node3D in _creatures._world.sky_islands: # the isles of the outer sky say it themselves
		if island.outer and island.info["lives"].has(info["id"]):
			if progress != null and progress.has("discovered " + island.info["id"]):
				names.append(island.title)
			else:
				hidden = 1
	if hidden > 0:
		names.append("an isle that you have not seen")
	return ", ".join(names)
