extends HBoxContainer
## The page of one friend: in the middle the living creature with its name and the few things one does all the time, on the
## right its values, bag and gear, orders, skills and family. hud_creatures.gd owns it and says whose page it is;
## creatures.gd carries out everything that is pressed here.

signal ride_wanted(creature: Node3D)

const Style = preload("res://scripts/ui/hud_style.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Parts = preload("res://scripts/ui/hud_creature.gd")
const Stage = preload("res://scripts/ui/pages/hud_creature_stage.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Work = preload("res://scripts/creatures/work.gd")
const Boosts = preload("res://scripts/creatures/boosts.gd")

const PAGES := { "stats": "Stats", "bag": "Bag and gear", "orders": "Orders", "skills": "Skills", "family": "Family" }
const SIDE := 432.0 ## width of the right part
const INSIDE := 420.0 ## what fits into it beside a scroll bar
const REACH := 9.0 ## how near one has to be to ride and feed
const CELL := 46.0
const NAME_ROOM := 370.0
const NOTE := 14 ## size of the letters beside values
const COLUMNS := 8
const MODES := { "walk": "Runs", "fly": "Flies", "glide": "Glides", "climb": "Climbs walls", "burrow": "Travels underground" }
## task -> what it is called, what it means, its sign
const ORDERS := {
	"follow": ["Follow", "Fights what comes near you", "follow"], "defend": ["Defend", "Goes further to fight for you", "guard"], "passive": ["Passive", "Comes along, never fights", "peace"],
	"stay": ["Stay", "Waits where it is now", "stay"], "patrol": ["Patrol", "Walks around here and fights", "patrol"], "return": ["Go home", "Into a crate, or to you", "home"],
	"work": ["Work here", "Does what its kind can do", "work"], "transport": ["Transport", "Loot and harvests into crates", "cargo_bags"],
	"power": ["Drive machines", "Gives machines its power", "power"], "guard": ["Guard the base", "Fights what comes at night", "watch"],
}
const GROUPS := [["With you", ["follow", "defend", "passive"]], ["At a place", ["stay", "patrol", "return"]], ["At work", ["work", "transport", "power", "guard"]]]
const GROWN_ONLY := ["gather", "transport", "work", "patrol", "defend", "power", "guard"]
const SKILLS := { "health": ["Health", "health"], "stamina": ["Stamina", "stamina"], "carry": ["Weight", "cargo_bags"], "damage": ["Damage", "damage"], "speed": ["Speed", "speed"] }
const GEAR := { "armor": ["Armor", "Takes a quarter less harm"], "bags": ["Cargo bags", "Carries half as much again"], "decor": ["Ornaments", "It is prouder and happier"] }

var live := {} ## what changes while the page is open: id -> [bar, number]; shared with hud_creatures.gd
var stage: Stage

var _creatures: Node3D
var _building: Node3D
var _creature: Node3D # null while it is away
var _r: Record
var _page := "stats"
var _name: LineEdit
var _tags: HFlowContainer
var _actions: GridContainer
var _why: Label
var _tabs := {}
var _scroll: ScrollContainer
var _side: VBoxContainer
var _facts := ""
var _look_again := 0.0
var _letting_go := false


func setup(creatures: Node3D, building: Node3D, shown: Dictionary) -> void:
	_creatures = creatures
	_building = building
	live = shown


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 8)
	add_child(middle)
	var gap := Control.new() # the chips of the page lie there
	gap.custom_minimum_size.y = 36
	middle.add_child(gap)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	middle.add_child(head)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	head.add_child(line)
	_name = LineEdit.new()
	_name.max_length = 24
	_name.flat = true
	_name.text_changed.connect(func(_text: String) -> void: _fit_name())
	_name.tooltip_text = "Click to give it another name"
	_name.add_theme_font_override("font", Style.font(700))
	_name.add_theme_font_size_override("font_size", 28)
	_name.add_theme_color_override("font_uneditable_color", Style.TEXT)
	_name.add_theme_constant_override("minimum_character_width", 0)
	for state: String in ["normal", "focus", "read_only"]:
		var back := Style.panel(Color(1, 1, 1, 0.08 if state == "focus" else 0.0), 7, Style.ACCENT if state == "focus" else Color.TRANSPARENT, Vector2(0, 0))
		back.expand_margin_left = 6
		back.expand_margin_right = 4
		back.shadow_size = 0
		_name.add_theme_stylebox_override(state, back)
	_name.text_submitted.connect(func(_text: String) -> void: _name.release_focus())
	_name.focus_exited.connect(_rename)
	line.add_child(_name)
	var pen := Parts.button("", func() -> void:
		_name.grab_focus()
		_name.select_all())
	pen.name = "Rename"
	pen.icon = Parts.icon("pen")
	pen.flat = true
	pen.tooltip_text = "Give it another name"
	pen.add_theme_constant_override("icon_max_width", 17)
	pen.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(pen)
	_tags = HFlowContainer.new()
	_tags.add_theme_constant_override("h_separation", 6)
	_tags.add_theme_constant_override("v_separation", 3)
	head.add_child(_tags)
	stage = Stage.new()
	stage.setup(_creatures)
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	middle.add_child(stage)
	_actions = GridContainer.new()
	_actions.columns = 2
	_actions.add_theme_constant_override("h_separation", 8)
	_actions.add_theme_constant_override("v_separation", 8)
	middle.add_child(_actions)
	_why = Style.label("", NOTE, Style.MUTED)
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_why)

	add_child(Style.divider(true))
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = SIDE
	right.add_theme_constant_override("separation", 12)
	add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	right.add_child(tabs)
	for id: String in PAGES:
		var tab := Style.chip(PAGES[id], show_page.bind(id))
		tab.add_theme_font_size_override("font_size", 14)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]: # narrower than others, so that five fit
			var back: StyleBoxFlat = tab.get_theme_stylebox(state).duplicate()
			back.content_margin_left = 8
			back.content_margin_right = 8
			tab.add_theme_stylebox_override(state, back)
		tabs.add_child(tab)
		_tabs[id] = tab
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 8)
	_scroll.add_child(_side)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_scroll)


## Whose page it is. `creature` is null while that friend is away.
func show_friend(r: Record, creature: Node3D) -> void:
	if _r != r:
		_letting_go = false
		if _r != null:
			_scroll.scroll_vertical = 0
	_r = r
	_creature = creature
	refresh()


func show_page(id: String) -> void:
	if id != _page:
		_letting_go = false
		_scroll.scroll_vertical = 0
	_page = id
	if _r != null and (_creature == null or is_instance_valid(_creature)):
		refresh()


func clear() -> void:
	stage.clear()
	_r = null
	_creature = null
	_letting_go = false


func refresh() -> void:
	live.clear()
	stage.show_record(_r, _creature)
	if not _name.has_focus():
		_name.text = _r.title()
		_fit_name()
	_name.editable = _creature != null
	_name.get_parent().get_node("Rename").visible = _creature != null
	Parts.empty(_tags)
	_tags.add_child(Style.label("%s, %s, level %d" % [_r.full_name(), "female" if _r.female else "male", _r.level], Style.BODY, Style.MUTED))
	_tags.add_child(Parts.tag(Species.title(_r.rarity()), Species.RARITY_COLOR[_r.rarity()]))
	_tags.add_child(Parts.tag(_r.stage(), Style.SECOND))
	_tags.add_child(Parts.tag(_r.info["temper"], Style.ACCENT))
	_show_actions()
	for id: String in _tabs:
		_tabs[id].set_pressed_no_signal(id == _page)
	Parts.empty(_side)
	if _creature == null and _page in ["bag", "orders"]:
		_side.add_child(Parts.words("%s is not here. It cannot be ridden, fed or given orders until it is home again." % _r.title(), Style.BODY, Style.TEXT))
	else:
		call("_" + _page)
	update()


## A few times a second: what one can do from here changes when it walks away.
func _process(delta: float) -> void:
	_look_again -= delta
	if _look_again > 0.0 or _r == null or not is_visible_in_tree():
		return
	_look_again = 0.4
	if _creature != null and is_instance_valid(_creature):
		if _facts != _what_is_possible():
			_show_actions()
		var doing: HBoxContainer = _side.get_node_or_null("Doing")
		if doing:
			_show_doing(doing, _creature)


## Values that change all the time.
func update() -> void:
	if _r == null:
		return
	for row: Array in [["health", _r.health, _r.whole("health")], ["stamina", _r.stamina, _r.whole("stamina")], ["carry", _r.load_weight(), _r.whole("carry")],
			["food", _r.hunger, 100.0], ["mood", _r.happiness, 100.0], ["trust", _r.trust, 100.0], ["loyalty", _r.loyalty, 100.0], ["xp", _r.xp, _r.needed_xp()]]:
		if live.has(row[0]):
			live[row[0]][0].set_value(row[1] / maxf(row[2], 1.0))
			live[row[0]][1].text = "%d / %d" % [mini(ceili(row[1]), roundi(row[2])), roundi(row[2])]
	if live.has("where") and _creature == null:
		live["where"].text = _creatures.companions.where(_r.uid)


## The field is as wide as the name, so that the pen stands behind it, but not wider than there is room.
func _fit_name() -> void:
	var wide := Style.font(700).get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	_name.custom_minimum_size.x = clampf(wide + 6.0, 90.0, NAME_ROOM)


func _rename() -> void:
	if _creature != null and is_instance_valid(_creature) and _name.text.strip_edges() != _r.title():
		_creatures.rename(_creature, _name.text)
	if _r != null:
		_name.text = _r.title()
		_fit_name()


# --- What one does all the time -----------------------------------------------

func _near() -> bool:
	return _creature.global_position.distance_to(_creatures._player.global_position) < REACH


func _what_is_possible() -> String:
	return str([_r.ride_problem(), _near(), _creatures.best_food(_creature), _r.hunger > 97.0, _r.hunger < _creatures.HUNGRY, _creature.alive(), _creature.ridden, _r.task])


func _show_actions() -> void:
	Parts.empty(_actions)
	if _creature == null:
		_facts = ""
		_why.text = ""
		var place := Style.label(_creatures.companions.where(_r.uid), Style.LARGE, Style.SECOND, 600)
		place.size_flags_horizontal = SIZE_EXPAND_FILL
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_actions.columns = 1
		_actions.add_child(place)
		live["where"] = place
		_why.text = "It is well looked after. The journal, page Companions, calls it back."
		return
	_facts = _what_is_possible()
	_actions.columns = 2
	var creature := _creature
	var near := _near()
	var alive: bool = creature.alive()
	var problem := _r.ride_problem()
	var food: String = _creatures.best_food(creature)
	var called: String = _building.item(food)["name"].to_lower() if food != "" else ""
	var can_feed: bool = food != "" and near and alive and _r.hunger <= 97.0
	var can_ride: bool = problem == "" and near and alive and not creature.ridden
	var hungry: bool = _r.hunger < _creatures.HUNGRY
	var ride := _big("Ride", "saddle", func() -> void: ride_wanted.emit(creature), not can_ride)
	var feed := _big("Feed" if food == "" else "Feed %s" % called, "hunger", func() -> void: _creatures.feed(creature), not can_feed)
	var follows: bool = _r.task == "follow"
	_big("Stay here" if follows else "Follow me", "stay" if follows else "follow", func() -> void:
		creature.set_task("stay" if follows else "follow")
		_creatures.changed.emit(), creature.ridden or not alive)
	_big("Call to me", "speed", func() -> void: _creatures.recall(creature), creature.ridden or not alive)
	if can_feed and hungry:
		Parts.highlight(feed)
	elif can_ride:
		Parts.highlight(ride)
	elif can_feed:
		Parts.highlight(feed)
	var says := ""
	if creature.ridden:
		says = "You sit on it"
	elif not alive:
		says = "It recovers at home"
	elif problem != "":
		says = problem
	elif not near:
		says = "Come closer to ride or feed it"
	elif hungry and food == "":
		says = "It is hungry and likes %s" % _foods().to_lower()
	_why.text = says


func _big(text: String, icon: String, pressed: Callable, off: bool) -> Button:
	var button := Parts.button(text, pressed, Style.BODY)
	button.icon = Parts.icon(icon)
	button.add_theme_constant_override("icon_max_width", 24)
	button.add_theme_constant_override("h_separation", 8)
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.clip_text = true
	button.disabled = off
	_actions.add_child(button)
	return button


# --- Stats --------------------------------------------------------------------

func _stats() -> void:
	var values := _group("Values" if _r.points == 0 else "Values: %d point%s to give out" % [_r.points, "" if _r.points == 1 else "s"])
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	values.add_child(box)
	box.add_child(Style.picture(Parts.icon("star"), 26.0))
	box.add_child(Style.label("Level %d" % _r.level, 16, Style.TEXT, 700))
	if _r.level < Record.MOST_LEVEL:
		_bar(box, "xp", Parts.COLORS["xp"], 70.0)
	else:
		box.add_child(Style.label("the highest there is", NOTE, Style.MUTED))
	if _r.growth < 1.0:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		values.add_child(line)
		line.add_child(Style.label("Grown up in about %d min" % ceili((1.0 - _r.growth) * float(_r.info["growth"])), NOTE, Style.SECOND))
		var bar := Parts.Bar.new(Style.SECOND, 60.0)
		bar.set_value(_r.growth)
		line.add_child(bar)
	for skill: String in SKILLS:
		_skill_row(values, skill)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	_group("How it feels").add_child(grid)
	for row: Array in [["Food", "food", "hunger", "Hungry ones do not work, and lose heart"], ["Mood", "mood", "mood", "Food and ornaments cheer it up. Sad ones work slowly and have no young"],
			["Trust", "trust", "trust", "Grows when you feed it"], ["Loyalty", "loyalty", "loyalty", "The more of it, the harder it hits"]]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 4)
		cell.tooltip_text = row[3]
		cell.mouse_filter = MOUSE_FILTER_PASS
		grid.add_child(cell)
		var top := HBoxContainer.new()
		top.mouse_filter = MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 7)
		cell.add_child(top)
		top.add_child(Style.picture(Parts.icon(row[2]), 20.0))
		var title := Style.label(row[0], NOTE, Style.TEXT, 600)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(title)
		var number := Style.label("", NOTE, Style.TEXT, 600)
		top.add_child(number)
		var bar := Parts.Bar.new(Parts.COLORS[row[1]], 80.0, 9.0)
		cell.add_child(bar)
		live[row[1]] = [bar, number]


## A box with a heading. Returns the column in it.
func _group(title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	_side.add_child(Style.card(column, Vector2(13, 10), Style.CELL.darkened(0.12)))
	column.add_child(Parts.heading(title))
	return column


func _bar(line: Control, id: String, color: Color, width: float) -> void:
	var bar := Parts.Bar.new(color, 80.0, 9.0)
	line.add_child(bar)
	var number := Style.label("", NOTE, Style.TEXT, 600)
	number.custom_minimum_size.x = width
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(number)
	live[id] = [bar, number]


## A value with what it was born with, the points given to it, and the button for one more.
func _skill_row(parent: Control, skill: String) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	parent.add_child(line)
	line.add_child(Style.picture(Parts.icon(SKILLS[skill][1]), 28.0))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 3)
	line.add_child(texts)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	texts.add_child(top)
	top.add_child(Style.label(SKILLS[skill][0], 16, Style.TEXT, 600))
	var note := Style.label(_born_with(skill), 12, Style.MUTED)
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.size_flags_vertical = SIZE_SHRINK_CENTER
	note.clip_text = true
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(note)
	var number := Style.label("", 16, Style.TEXT, 700)
	top.add_child(number)
	match skill:
		"speed":
			number.text = "%.1f m/s" % _pace()
		"damage":
			number.text = str(_r.whole("damage"))
		_:
			var bar := Parts.Bar.new(Parts.COLORS["load" if skill == "carry" else skill], 100.0, 10.0)
			texts.add_child(bar)
			live[skill] = [bar, number]
	var plus := Parts.button("+", func() -> void:
		_r.improve(skill)
		_creatures.changed.emit()
		refresh())
	plus.name = "Plus_" + skill
	plus.custom_minimum_size = Vector2(34, 32)
	plus.size_flags_vertical = SIZE_SHRINK_CENTER
	plus.tooltip_text = "One point: %s %% more" % ("1.5" if skill == "speed" else "8")
	plus.disabled = _r.points < 1 or _creature == null
	if not plus.disabled:
		Parts.highlight(plus)
	line.add_child(plus)


func _born_with(skill: String) -> String:
	var share := roundi((float(_r.genes[skill]) - 1.0) * 100.0)
	var text := "%s%d %% by birth" % ["+" if share >= 0 else "–", absi(share)]
	var given := int(_r.skills[skill])
	return text if given == 0 else text + ", %d point%s" % [given, "" if given == 1 else "s"]


func _pace() -> float:
	var ride: Dictionary = _r.info["ride"]
	return float(ride.get("air", ride["speed"])[1]) * _r.most("speed")


# --- Bag and gear ---------------------------------------------------------------

func _bag() -> void:
	_saddle_slot()
	for thing: String in Species.EXTRAS:
		_gear_slot(thing)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	_side.add_child(line)
	line.add_child(Parts.heading("In its bag"))
	_bar(line, "carry", Parts.COLORS["load"], 70.0)
	var creature := _creature
	var all := Parts.action("Take all", func() -> void:
		for thing: String in _r.bag.keys():
			_creatures.stow(creature, thing, -int(_r.bag[thing])), _r.bag.is_empty())
	line.add_child(all)
	_goods(_r.bag, -1, "It carries nothing.")
	_side.add_child(Parts.heading("You carry"))
	var mine := {}
	for thing: String in _building.inventory:
		if int(_building.inventory[thing]) > 0 and _building.item(thing)["group"] in ["material", "food"]:
			mine[thing] = int(_building.inventory[thing])
	_goods(mine, 1, "You have nothing for its bag.")
	_side.add_child(Style.label("A click moves 10, with Shift everything.", 12, Style.MUTED))


func _saddle_slot() -> void:
	var creature := _creature
	var on := not _r.saddle.is_empty()
	var store: Dictionary = _creatures.saddle_for(creature)
	var name: String = _r.info["saddle"]["name"]
	var note := ""
	if on:
		note = Species.TIERS[_r.saddle["tier"]]
		if int(_r.saddle["tier"]) > 0:
			note += ". " + Species.tier_text(int(_r.saddle["tier"]))
	elif not _r.adult():
		note = "Saddles are for grown up creatures"
	elif store.is_empty():
		note = "A workbench makes it"
	else:
		note = "%s, in the saddle store" % Species.TIERS[store["tier"]]
	var texts := _slot(Parts.portrait(_r.species + "_saddle"), on, name, note)
	if on:
		var wear := HBoxContainer.new()
		wear.add_theme_constant_override("separation", 6)
		texts[0].add_child(wear)
		wear.add_child(Style.label("Wear", 12, Style.MUTED))
		var bar := Parts.Bar.new(Parts.COLORS["xp"], 60.0, 6.0)
		bar.set_value(float(_r.saddle["wear"]) / 100.0)
		wear.add_child(bar)
		if float(_r.saddle["wear"]) < 99.0:
			texts[1].add_child(Parts.action("Mend", func() -> void: _creatures.repair(_r.saddle), _creatures.missing({ "repair_kit": 1 }) != "", "Needs a repair kit"))
		texts[1].add_child(Parts.action("Take off", func() -> void: _creatures.unequip(creature), creature.ridden, "Get off first"))
	else:
		texts[1].add_child(Parts.action("Put on", func() -> void: _creatures.equip(creature, store["uid"]), store.is_empty() or not _r.adult(), note))


func _gear_slot(thing: String) -> void:
	var creature := _creature
	var item: String = Species.EXTRAS[thing]
	var on: bool = _r.worn[thing]
	var has: bool = _creatures.missing({ item: 1 }) == ""
	var note: String = GEAR[thing][1]
	if not on and not _r.adult():
		note = "It is still too young for this"
	elif not on and not has:
		note += ". A workbench makes it"
	var texts := _slot(Style.resource_icon(item), on, GEAR[thing][0], note)
	texts[1].add_child(Parts.action("Take off" if on else "Put on", func() -> void: _creatures.wear(creature, thing, not on), not on and (not has or not _r.adult()), note))


## A place for something that it wears. Returns the boxes for more text and for buttons.
func _slot(picture: Texture2D, on: bool, title: String, note: String) -> Array[BoxContainer]:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	_side.add_child(line)
	var place := PanelContainer.new()
	var back := Style.flat(Style.CELL.lerp(Style.SECOND, 0.12) if on else Style.CELL.darkened(0.25), 9, Color(Style.SECOND, 0.7) if on else Style.RIM, Vector2(3, 3))
	place.add_theme_stylebox_override("panel", back)
	place.size_flags_vertical = SIZE_SHRINK_CENTER
	var icon := Style.picture(picture, 38.0)
	icon.modulate = Color.WHITE if on else Color(0.5, 0.55, 0.7, 0.45)
	place.add_child(icon)
	line.add_child(place)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 1)
	line.add_child(texts)
	var head := Style.label(title, Style.BODY, Style.TEXT if on else Style.MUTED, 600)
	head.clip_text = true
	head.tooltip_text = title
	head.mouse_filter = MOUSE_FILTER_PASS
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(head)
	var small := Style.label(note, 12, Style.MUTED)
	small.clip_text = true
	small.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	small.tooltip_text = note
	small.mouse_filter = MOUSE_FILTER_PASS
	texts.add_child(small)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	buttons.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(buttons)
	return [texts, buttons]


## Things as cells. A click puts them into its bag (way 1) or takes them out (-1).
func _goods(things: Dictionary, way: int, nothing: String) -> void:
	if things.is_empty():
		_side.add_child(Style.label(nothing, NOTE, Style.MUTED))
		return
	var creature := _creature
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_side.add_child(grid)
	for thing: String in things:
		var cell := Parts.button("", func() -> void:
			_creatures.stow(creature, thing, way * (int(things[thing]) if Input.is_key_pressed(KEY_SHIFT) else 10)))
		cell.name = ("Put_" if way > 0 else "Take_") + thing
		cell.custom_minimum_size = Vector2(CELL, CELL)
		cell.tooltip_text = "%s: %s" % [_building.item(thing)["name"], "put 10 into its bag" if way > 0 else "take 10 out"]
		cell.disabled = way > 0 and _r.room() == 0
		cell.modulate.a = 0.4 if cell.disabled else 1.0
		grid.add_child(cell)
		var picture := Style.picture(Style.resource_icon(thing), 28.0)
		cell.add_child(picture)
		picture.position = Vector2((CELL - 28.0) * 0.5, 3.0)
		var number := Style.outline(Style.label(str(int(things[thing])), 12, Style.TEXT, 700), 5)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(number)
		number.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 3)


# --- Orders -------------------------------------------------------------------

func _orders() -> void:
	var creature := _creature
	_doing(creature)
	for group: Array in GROUPS:
		var list := []
		for task: String in group[1]:
			if (task != "work" or Species.works_at_base(_r.info)) and (task != "power" or _r.info.has("power")):
				list.append([task, "", ORDERS[task][0], ORDERS[task][1], ORDERS[task][2]])
		if group[0] == "At work":
			for what in Work.gathers(_r.info):
				list.append(["gather", what, "Get %s" % { "berry": "berries" }.get(what, what), "Gathers here, brings it home", what])
		_side.add_child(Parts.heading(group[0]))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		_side.add_child(grid)
		for order: Array in list:
			var button := _choice(order[4], order[2], order[3], _r.task == order[0] and _r.gathers == order[1], func() -> void:
				creature.set_task(order[0], order[1])
				_creatures.changed.emit()
				refresh())
			button.name = "Order_" + order[0] + order[1]
			button.disabled = creature.ridden or not creature.alive() or not _r.adult() and order[0] in GROWN_ONLY
			button.modulate.a = 0.4 if button.disabled else 1.0
			if button.disabled and not _r.adult():
				button.tooltip_text = "When it is grown up"
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			grid.add_child(button)
	var more: String = _creatures.companions.command_text(_r) if _creatures.companions else ""
	if more != "": # what only masters do
		_side.add_child(Parts.heading("As a master"))
		var button := _choice("star", more, _creatures.companions.extra_info(_r.species)["about"], _creatures.companions.watching.has(_r.uid), func() -> void:
			_creatures.companions.command(creature)
			refresh())
		button.name = "Order_master"
		button.custom_minimum_size.x = INSIDE
		button.disabled = not creature.alive()
		_side.add_child(button)
	_side.add_child(Parts.words(Species.good_at(_r.info) + ".", NOTE, Style.MUTED))


## What it is doing right now, or why it cannot. Kept up to date by _physics_process().
func _doing(creature: Node3D) -> void:
	var line := HBoxContainer.new()
	line.name = "Doing"
	line.add_theme_constant_override("separation", 8)
	_side.add_child(line)
	_show_doing(line, creature)


func _show_doing(line: HBoxContainer, creature: Node3D) -> void:
	var says: Array = _creatures.sign_of(creature)
	if line.get_meta("shown", []) == says:
		return
	line.set_meta("shown", says)
	Parts.empty(line)
	line.add_child(Style.picture(Parts.icon(says[0]), 22.0))
	line.add_child(Style.label(says[1], Style.BODY, says[2], 600))


func _choice(icon: String, title: String, note: String, on: bool, pressed: Callable) -> Button:
	var button := Parts.button("", pressed)
	Parts.mark_chosen(button, on)
	button.custom_minimum_size = Vector2((INSIDE - 6.0) * 0.5, 48)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	button.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
	line.add_child(Style.picture(Parts.icon(icon), 24.0))
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	line.add_child(texts)
	texts.add_child(Style.label(title, Style.BODY, Style.ACCENT if on else Style.TEXT, 700))
	var small := Style.label(note, 11, Style.MUTED)
	small.clip_text = true
	small.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(small)
	button.tooltip_text = note
	return button


## How far an egg is.
func _egg_line(egg: Node3D) -> Control:
	var line := HBoxContainer.new()
	line.name = "Egg"
	line.add_theme_constant_override("separation", 10)
	line.add_child(Style.picture(Parts.icon("egg"), 30.0))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 3)
	line.add_child(texts)
	texts.add_child(Style.label("An egg, hatches in about %s" % _creatures.nests.time_text(egg), Style.BODY, Style.TEXT, 700))
	var bar := Parts.Bar.new(Parts.COLORS["egg"], 200.0)
	bar.set_value(egg.share())
	texts.add_child(bar)
	texts.add_child(Style.label("Kept warm by %s" % egg.warmed_by if egg.warmed_by != "" else "It lies in the cold. A fire or lamp beside it helps", NOTE, Style.MUTED))
	return line


# --- Skills -------------------------------------------------------------------

func _skills() -> void:
	_side.add_child(Parts.heading("Moves in the saddle"))
	for row: Array in [["primary", "break_block"], ["secondary", "place_block"], ["special", "creature_special"], ["boost", Boosts.KEY]]:
		var move: Dictionary = _r.info[row[0]] if row[0] != "boost" else _r.info["ride"].get("boost", {})
		if move.is_empty():
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		_side.add_child(line)
		var key := Style.glyph(Keys.glyph(row[1]), 24.0)
		key.custom_minimum_size.x = 28
		key.size_flags_vertical = SIZE_SHRINK_BEGIN
		line.add_child(key)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", 0)
		line.add_child(texts)
		texts.add_child(Style.label(move["name"], Style.BODY, Style.TEXT, 700))
		var facts := PackedStringArray()
		if row[0] == "boost":
			facts.append(Boosts.ABOUT[move["kind"]])
		if move.get("about", "") != "":
			facts.append(move["about"])
		facts.append("Every %s s" % String.num(float(move["pause"]), 1).trim_suffix(".0"))
		if float(move.get("cost", 0.0)) > 0.0:
			facts.append("%d stamina" % int(move["cost"]))
		texts.add_child(Parts.words(". ".join(facts), NOTE, Style.MUTED))
	_side.add_child(Parts.heading("Craft"))
	_mastery()
	_side.add_child(Parts.heading("About its kind"))
	_fact("Nature", _r.info["about"])
	_fact("Moves", _way())
	_fact("Good at", Species.good_at(_r.info))
	_fact("Eats", _foods())
	_fact("Awake", { "day": "By day", "night": "At night", "both": "Day and night" }[_r.info["active"]])


func _fact(title: String, text: String) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	_side.add_child(line)
	var left := Style.label(title, NOTE, Style.MUTED)
	left.custom_minimum_size.x = 64
	left.size_flags_vertical = SIZE_SHRINK_BEGIN
	line.add_child(left)
	line.add_child(Parts.words(text, NOTE, Style.TEXT))


func _way() -> String:
	var ride: Dictionary = _r.info["ride"]
	var parts := PackedStringArray(["%s up to %.1f m/s" % [MODES[ride["mode"]] if ride["mode"] in ["walk", "fly"] else "Runs", _pace()]])
	if ride["mode"] == "glide":
		parts.append("glides at %.0f" % (float(ride["glide"]) * _r.most("speed")))
	elif ride["mode"] in ["climb", "burrow"]:
		parts.append(MODES[ride["mode"]].to_lower())
	if ride.get("hover", false):
		parts.append("can hover")
	if ride.has("jump"):
		parts.append("jumps %s m" % String.num(float(ride["jump"]), 1).trim_suffix(".0"))
	if ride.has("swim"):
		parts.append("swims fast and dives" if Boosts.at_home_in_water(_r.info) else "swims well")
	return ", ".join(parts)


## What it eats, the best first.
func _foods() -> String:
	var foods: Array = _r.info["food"].keys()
	foods.sort_custom(func(a: String, b: String) -> bool: return _r.info["food"][a] > _r.info["food"][b])
	var names := PackedStringArray(foods.map(func(f: String) -> String: return _building.item(f)["name"].to_lower()))
	var text := ", ".join(names)
	return text.left(1).to_upper() + text.substr(1)


## How good it is at what its kind is made for, and what comes next.
func _mastery() -> void:
	var companions: Node = _creatures.companions
	if companions == null:
		return
	var next: int = _r.rank + 1
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	_side.add_child(line)
	line.add_child(Style.label(companions.rank_title(_r), Style.BODY, Style.ACCENT if _r.rank == 3 else Style.TEXT, 700))
	if next <= 3:
		var from: float = companions.needed(_r.species, _r.rank) if _r.rank > 0 else 0.0
		var to: float = companions.needed(_r.species, next)
		var bar := Parts.Bar.new(Style.SECOND, 60.0)
		bar.set_value((companions.deeds(_r.uid) - from) / (to - from))
		line.add_child(bar)
		line.add_child(Style.label("%d / %d" % [companions.deeds(_r.uid), to], NOTE, Style.TEXT, 600))
	var says: String = companions.craft(_r.species)["does"] + "."
	if next < 3:
		says += " Next: " + companions.rank_text(_r, next).to_lower() + "."
	elif next == 3:
		says += " Next: %s. %s." % [companions.extra_info(_r.species)["name"], companions.extra_info(_r.species)["about"]]
	else:
		says = "%s: %s." % [companions.extra_info(_r.species)["name"], companions.extra_info(_r.species)["about"].to_lower()]
	_side.add_child(Parts.words(says, NOTE, Style.MUTED))


# --- Family -------------------------------------------------------------------

func _family() -> void:
	_side.add_child(Parts.heading("Where it comes from"))
	_side.add_child(Parts.words("Child of %s and %s." % _r.parents if _r.parents.size() == 2 else "It lived in the wild until you won it over.", Style.BODY, Style.TEXT))
	var kind: Dictionary = Record.MUTATIONS[_r.mutation]
	if _r.mutation != "":
		var gifts := PackedStringArray()
		for skill: String in kind["boost"]:
			gifts.append("%s +%d %%" % [SKILLS[skill][0], roundi((float(kind["boost"][skill]) - 1.0) * 100.0)])
		_side.add_child(Parts.words("%s: a rare colour. %s. It may be handed on." % [kind["name"], ", ".join(gifts)], NOTE, Style.SECOND))
	if _creature == null:
		return
	var creature := _creature
	var partner: Node3D = _creatures.partner(creature)
	_side.add_child(Parts.heading("Young ones"))
	for egg: Node3D in _creatures.nests.eggs:
		if _r.uid in egg.parents:
			_side.add_child(_egg_line(egg))
	if partner != null:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		_side.add_child(line)
		line.add_child(Style.picture(Parts.portrait(_r.species), 46.0))
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = SIZE_EXPAND_FILL
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override("separation", 0)
		line.add_child(texts)
		texts.add_child(Style.label("With %s" % partner.title(), Style.BODY, Style.TEXT, 700))
		texts.add_child(Style.label("Level %d, %s, %s" % [partner.r.level, "female" if partner.r.female else "male", partner.r.full_name()], NOTE, Style.MUTED))
		var table := GridContainer.new()
		table.columns = 6
		table.add_theme_constant_override("h_separation", 4)
		table.add_theme_constant_override("v_separation", 3)
		_side.add_child(table)
		table.add_child(Style.label("", 12))
		for skill: String in SKILLS:
			var head := Style.label(SKILLS[skill][0], 12, Style.MUTED)
			head.size_flags_horizontal = SIZE_EXPAND_FILL
			head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			table.add_child(head)
		for r: Record in [_r, partner.r]:
			var other: Record = partner.r if r == _r else _r
			var who := Style.label(r.title(), NOTE, Style.TEXT, 600)
			who.custom_minimum_size.x = 84
			who.clip_text = true
			table.add_child(who)
			for skill: String in SKILLS:
				var share := roundi((float(r.genes[skill]) - 1.0) * 100.0)
				var value := Style.label("%s%d %%" % ["+" if share >= 0 else "–", absi(share)], NOTE, Parts.COLORS["trust"] if r.genes[skill] > other.genes[skill] else Style.MUTED, 600)
				value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				table.add_child(value)
	_side.add_child(Parts.words("A young one gets each value from one of its parents, sometimes a little better.", NOTE, Style.MUTED))
	var young: String = "It needs a grown up partner of its kind" if partner == null else _creatures.breed_problem(creature, partner)
	var have := Parts.action("Have young", func() -> void: _creatures.breed(creature, partner), young != "", young)
	have.icon = Parts.icon("egg")
	have.add_theme_constant_override("icon_max_width", 20)
	_side.add_child(have)
	var price := "Costs %d %s. The egg needs a few minutes, less where it is warm." % [_creatures.YOUNG_PRICE, _building.item(Species.food_of(_r.info))["name"].to_lower()]
	_side.add_child(Parts.words(price if young == "" else young + ".", NOTE, Style.MUTED if young == "" else Style.DANGER.lightened(0.2)))

	_side.add_child(Parts.heading("Say goodbye"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	if not _letting_go:
		line.add_child(Parts.action("Let it go", func() -> void:
			_letting_go = true
			refresh()
			_show_end(), creature.ridden, "Get off first"))
	else:
		var sure := Parts.action("Really let %s go" % _r.title(), func() -> void: _creatures.release(creature))
		Parts.highlight(sure)
		line.add_child(sure)
		line.add_child(Parts.action("Keep it", func() -> void:
			_letting_go = false
			refresh()))
	_side.add_child(Parts.words("It becomes wild again and does not come back. Its saddle, gear and bag stay with you." if not _letting_go else "This cannot be undone.", NOTE, Style.MUTED if not _letting_go else Style.DANGER.lightened(0.2)))
	_side.add_child(line)


## So that the second question is in view.
func _show_end() -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = 10000
