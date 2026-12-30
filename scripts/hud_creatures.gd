extends Control
## The creature screen: friends with their stats, equipment, tasks and bags, the saddle store, and
## the bestiary. creatures.gd carries out everything that is pressed here.

signal closed
signal ride_wanted(creature: Node3D)

const Style = preload("res://scripts/hud_style.gd")
const Parts = preload("res://scripts/hud_creature.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Work = preload("res://scripts/creatures/work.gd")
const Taming = preload("res://scripts/creatures/taming.gd")

const SIZE := Vector2(1120, 636)
const TASKS := { "follow": "Follow", "stay": "Stay", "patrol": "Patrol", "defend": "Defend", "passive": "Passive", "transport": "Transport", "work": "Work here", "return": "Go home" }
const GOODS := ["wood", "stone", "crystal", "fiber", "berry", "honey", "meat", "hide", "chitin"]
const MODES := { "walk": "Runs", "fly": "Flies", "glide": "Glides", "climb": "Climbs walls", "burrow": "Travels underground" }

var chosen: Node3D
var away := "" ## uid of a friend that is not here, when its page is open

var _creatures: Node3D
var _building: Node3D
var _tabs := {}
var _tab := "friends"
var _body: Control
var _tween: Tween
var _live := {} # bars and labels that change while the page is open
var _kind := "mossback"
var _title: Label
var _sure: Button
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
	var centre := CenterContainer.new()
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = SIZE
	panel.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 18, Style.EDGE, Vector2(20, 16)))
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	for entry: Array in [["friends", "Friends"], ["saddles", "Saddle store"], ["bestiary", "Bestiary"]]:
		var button := _button(entry[1], func() -> void:
			_tab = entry[0]
			refresh())
		button.toggle_mode = true
		top.add_child(button)
		_tabs[entry[0]] = button
	_title = Style.label("", Style.BODY, Style.MUTED)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_title)
	_body = MarginContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_body)
	_creatures.changed.connect(func() -> void: _dirty = true)
	_building.inventory_changed.connect(func() -> void: _dirty = true)


func open(creature: Node3D = null, tab := "friends") -> void:
	_tab = tab
	if creature:
		chosen = creature
		away = ""
	refresh()
	visible = true
	_fade(1.0)


func close() -> void:
	_fade(0.0)
	_tween.tween_callback(hide)


func _fade(to: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, 0.12)


func _process(_delta: float) -> void:
	if not visible:
		return
	if _dirty and not get_viewport().gui_get_focus_owner() is LineEdit:
		refresh()
	if _tab == "friends" and away != "":
		_update_away()
	elif _tab == "friends" and is_instance_valid(chosen):
		_update()


func refresh() -> void:
	_dirty = false
	for tab: String in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_live.clear()
	_sure = null
	var known: int = _creatures.seen.size()
	_title.text = "Rider level %d   (%d / %d)     %d of %d species found" % [_creatures.rider["level"], _creatures.rider["xp"], _creatures.rider_needs(), known, Species.order().size()]
	match _tab:
		"friends":
			_friends()
		"saddles":
			_saddles()
		"bestiary":
			_bestiary()


# --- Friends ----------------------------------------------------------------

func _friends() -> void:
	var friends: Array = _creatures.friends()
	if _creatures.away(away) == null:
		away = ""
	if friends.is_empty() and away == "" and not _creatures.absent.is_empty():
		away = _creatures.absent[0].uid
	if friends.is_empty() and away == "":
		var text := Style.label("You have no friends yet. Look at a wild creature: the card beside it tells how to win it over.", Style.LARGE, Style.MUTED)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_body.add_child(text)
		return
	if away == "" and (not is_instance_valid(chosen) or chosen not in friends):
		chosen = friends[0]
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	_body.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 232
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	line.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for friend: Node3D in friends:
		list.add_child(_friend_row(friend.r, _creatures.task_text(friend), away == "" and friend == chosen, func() -> void:
			chosen = friend
			away = ""
			refresh()))
	for record: Record in _creatures.absent:
		list.add_child(_friend_row(record, _creatures.companions.where(record.uid), record.uid == away, func() -> void:
			away = record.uid
			refresh()))
	var page := VBoxContainer.new()
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	line.add_child(page)
	if away != "":
		_away_page(page, _creatures.away(away))
		return
	_head(page)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	_stats(columns)
	_equipment(columns)
	_commands(columns)


## The page of a friend that is on an expedition or at an outpost: who it is, and where.
func _away_page(page: Control, r: Record) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	page.add_child(line)
	line.add_child(Style.picture(Parts.portrait(r.species), 104.0))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 5)
	line.add_child(texts)
	texts.add_child(Style.label(r.title(), Style.TITLE, Style.TEXT, 700))
	texts.add_child(Style.label("%s, level %d" % [r.full_name(), r.level], Style.BODY, Style.MUTED))
	var place := Style.label(_creatures.companions.where(r.uid), Style.LARGE, Style.SECOND, 600)
	texts.add_child(place)
	_live["where"] = place
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	page.add_child(columns)
	var left := _box(columns, "While it is away", 300)
	left.add_child(_text("It is well looked after. It cannot be ridden, fed or given tasks until it is home again. The journal, page Companions, calls it back.", Style.BODY, Style.TEXT, 300))
	left.add_child(_text("Health %d / %d" % [mini(ceili(r.health), r.whole("health")), r.whole("health")], Style.SMALL, Style.MUTED, 300))
	_mastery(_box(columns, "Craft", 300), r, 300)


func _update_away() -> void:
	if _live.has("where") and _creatures.away(away) != null:
		_live["where"].text = _creatures.companions.where(away)


## How good it is at what its kind is made for, and what comes next.
func _mastery(box: Control, r: Record, width: float) -> void:
	var companions: Node = _creatures.companions
	if companions == null:
		return
	var next: int = r.rank + 1
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.tooltip_text = companions.craft(r.species)["does"]
	line.mouse_filter = MOUSE_FILTER_PASS
	box.add_child(line)
	line.add_child(Style.label(companions.rank_title(r), Style.BODY, Style.ACCENT if r.rank == 3 else Style.TEXT, 700))
	if next <= 3:
		var from: float = companions.needed(r.species, r.rank) if r.rank > 0 else 0.0
		var to: float = companions.needed(r.species, next)
		var bar := Parts.Bar.new(Style.SECOND, 60.0)
		bar.set_value((companions.deeds(r.uid) - from) / (to - from))
		line.add_child(bar)
		line.add_child(Style.label("%d / %d" % [companions.deeds(r.uid), to], Style.SMALL, Style.TEXT, 600))
	var says: String = companions.craft(r.species)["does"]
	if next < 3:
		says += ". Next: " + companions.rank_text(r, next).to_lower()
	elif next == 3:
		says = "Next: %s. %s" % [companions.extra_info(r.species)["name"], companions.extra_info(r.species)["about"]]
	else:
		says = "%s: %s" % [companions.extra_info(r.species)["name"], companions.extra_info(r.species)["about"].to_lower()]
	box.add_child(_text(says, 12, Style.MUTED, width))


func _friend_row(r: Record, does: String, on_page: bool, pressed: Callable) -> Control:
	var button := _button("", pressed)
	button.toggle_mode = true
	button.set_pressed_no_signal(on_page)
	button.custom_minimum_size = Vector2(216, 58)
	var on := Style.panel(Color(Style.ACCENT, 0.22), 9, Style.ACCENT, Vector2(8, 4))
	on.shadow_size = 0
	button.add_theme_stylebox_override("pressed", on)
	button.add_theme_stylebox_override("hover_pressed", on)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	button.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
	var picture := Style.picture(Parts.portrait(r.species), 46.0)
	picture.modulate.a = 1.0 if _creatures.away(r.uid) == null else 0.5
	line.add_child(picture)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(texts)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_child(Style.label(r.title(), 16, Style.TEXT, 700))
	var note := Style.label("Level %d · %s" % [r.level, does], 12, Style.MUTED if _creatures.away(r.uid) == null else Style.SECOND)
	note.clip_text = true
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(note)
	return button


func _head(parent: Control) -> void:
	var r: Record = chosen.r
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	parent.add_child(line)
	line.add_child(Style.picture(Parts.portrait(r.species), 104.0))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 5)
	line.add_child(texts)
	var edit := LineEdit.new()
	edit.text = r.name
	edit.max_length = 24
	edit.flat = true
	edit.tooltip_text = "Click to give it another name"
	edit.add_theme_font_override("font", Style.font(700))
	edit.add_theme_font_size_override("font_size", Style.TITLE)
	edit.custom_minimum_size.x = 320
	edit.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var creature := chosen
	edit.text_submitted.connect(func(text: String) -> void:
		_creatures.rename(creature, text)
		edit.release_focus())
	edit.focus_exited.connect(func() -> void: _creatures.rename(creature, edit.text))
	texts.add_child(edit)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	texts.add_child(tags)
	tags.add_child(Style.label("%s, %s" % [r.full_name(), "female" if r.female else "male"], Style.BODY, Style.MUTED))
	tags.add_child(Parts.tag(Species.title(r.rarity()), Species.RARITY_COLOR[r.rarity()]))
	tags.add_child(Parts.tag(r.stage(), Style.SECOND))
	tags.add_child(Parts.tag(chosen.info["temper"], Style.ACCENT))
	var more: String = chosen.info["about"]
	if r.parents.size() == 2:
		more += " Child of %s and %s." % r.parents
	texts.add_child(Style.label(more, Style.SMALL, Style.MUTED))
	var actions := GridContainer.new()
	actions.columns = 2
	actions.size_flags_vertical = SIZE_SHRINK_CENTER
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 6)
	line.add_child(actions)
	var problem := r.ride_problem()
	var near: bool = chosen.global_position.distance_to(_creatures._player.global_position) < 9.0
	actions.add_child(_action("Ride", func() -> void: ride_wanted.emit(creature), problem != "" or not near or chosen.ridden, problem if problem != "" else "Come closer first"))
	var food: String = _creatures.best_food(chosen)
	actions.add_child(_action("Feed" if food == "" else "Feed %s" % food, func() -> void: _creatures.feed(creature), food == "" or not near or not chosen.alive() or r.hunger > 97.0, "It is not hungry, you have no food, or it is too far away"))
	actions.add_child(_action("Call here", func() -> void: _creatures.recall(creature), chosen.ridden or not chosen.alive(), ""))
	var partner: Node3D = _creatures.partner(chosen)
	var young: String = "It needs a grown up partner of its kind" if partner == null else _creatures.breed_problem(chosen, partner)
	actions.add_child(_action("Have young", func() -> void: _creatures.breed(creature, partner), young != "", young))


func _stats(parent: Control) -> void:
	var r: Record = chosen.r
	var box := _box(parent, "Condition", 268)
	var bars := GridContainer.new()
	bars.columns = 3
	bars.add_theme_constant_override("h_separation", 8)
	bars.add_theme_constant_override("v_separation", 6)
	box.add_child(bars)
	for row: Array in [["Health", "health"], ["Stamina", "stamina"], ["Food", "food"], ["Mood", "mood"], ["Trust", "trust"], ["Loyalty", "effect"], ["Level %d" % r.level, "xp"]]:
		bars.add_child(Style.label(row[0], Style.SMALL, Style.MUTED))
		var bar := Parts.Bar.new(Parts.COLORS[row[1]], 100.0)
		bars.add_child(bar)
		var number := Style.label("", Style.SMALL, Style.TEXT, 600)
		number.custom_minimum_size.x = 66
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bars.add_child(number)
		_live[row[1]] = [bar, number]
	if r.growth < 1.0:
		box.add_child(Style.label("Grown up in about %d min" % ceili((1.0 - r.growth) * float(chosen.info["growth"])), Style.SMALL, Style.SECOND))
	box.add_child(_heading("Skills" if r.points == 0 else "Skills: %d to give out" % r.points))
	var skills := GridContainer.new()
	skills.columns = 3
	skills.add_theme_constant_override("h_separation", 8)
	skills.add_theme_constant_override("v_separation", 0)
	box.add_child(skills)
	var ride: Dictionary = chosen.info["ride"]
	var pace: float = float(ride.get("air", ride["speed"])[1]) * r.most("speed")
	for row: Array in [["health", "Health", str(r.whole("health"))], ["stamina", "Stamina", str(r.whole("stamina"))], ["damage", "Damage", str(r.whole("damage"))], ["speed", "Speed", "%.1f m/s" % pace], ["carry", "Carries", str(r.whole("carry"))]]:
		var text := Style.label(row[1], Style.BODY, Style.MUTED)
		text.custom_minimum_size.x = 90
		skills.add_child(text)
		var number := Style.label(row[2], Style.BODY, Style.TEXT, 700)
		number.size_flags_horizontal = SIZE_EXPAND_FILL
		skills.add_child(number)
		var plus := _button("+", func() -> void:
			r.improve(row[0])
			refresh())
		plus.custom_minimum_size = Vector2(30, 24)
		plus.disabled = r.points < 1
		plus.modulate.a = 0.3 if plus.disabled else 1.0
		skills.add_child(plus)
	box.add_child(_heading("Craft"))
	_mastery(box, r, 244)


func _equipment(parent: Control) -> void:
	var r: Record = chosen.r
	var creature := chosen
	var box := _box(parent, "Equipment", 268)
	var name: String = chosen.info["saddle"]["name"]
	if r.saddle.is_empty():
		var store: Dictionary = _creatures.saddle_for(chosen)
		box.add_child(Style.label("No saddle", Style.BODY, Style.TEXT, 600))
		var why := "" if not store.is_empty() else "Make one at a workbench: %s" % name.to_lower()
		if not r.adult():
			why = "Saddles are for grown up creatures"
		if why != "":
			box.add_child(_text(why, Style.SMALL, Style.MUTED, 244))
		box.add_child(_action("Put on the saddle", func() -> void: _creatures.equip(creature, store["uid"]), store.is_empty() or not r.adult(), ""))
	else:
		box.add_child(_text(name, Style.BODY, Style.TEXT, 244))
		var wear := HBoxContainer.new()
		wear.add_theme_constant_override("separation", 8)
		wear.add_child(Style.label(Species.TIERS[r.saddle["tier"]], Style.SMALL, Style.SECOND, 600))
		var bar := Parts.Bar.new(Parts.COLORS["xp"], 120.0)
		bar.set_value(float(r.saddle["wear"]) / 100.0)
		wear.add_child(bar)
		box.add_child(wear)
		if int(r.saddle["tier"]) > 0:
			box.add_child(_text(Species.tier_text(int(r.saddle["tier"])), Style.SMALL, Style.MUTED, 244))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		box.add_child(line)
		line.add_child(_action("Take off", func() -> void: _creatures.unequip(creature), chosen.ridden, ""))
		line.add_child(_action("Mend", func() -> void: _creatures.repair(r.saddle), float(r.saddle["wear"]) >= 99.0 or _creatures.missing({ "repair_kit": 1 }) != "", "Needs a repair kit"))
	for thing: String in Species.EXTRAS:
		var item: String = Species.EXTRAS[thing]
		var on: bool = r.worn[thing]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		box.add_child(line)
		line.add_child(Style.picture(Style.resource_icon(item), 24.0))
		var label := Style.label({ "armor": "Armor", "bags": "Cargo bags", "decor": "Ornaments" }[thing], Style.BODY)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(label)
		line.add_child(_action("Take off" if on else "Put on", func() -> void: _creatures.wear(creature, thing, not on), not on and (_creatures.missing({ item: 1 }) != "" or not r.adult()), "A workbench makes it"))
	box.add_child(_heading("Bag  %d / %d" % [r.load_weight(), r.whole("carry")]))
	var goods := GridContainer.new()
	goods.columns = 2
	goods.add_theme_constant_override("h_separation", 6)
	goods.add_theme_constant_override("v_separation", 3)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	scroll.add_child(goods)
	for resource: String in GOODS:
		var inside := int(r.bag.get(resource, 0))
		var mine := int(_building.inventory.get(resource, 0))
		if inside == 0 and mine == 0:
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 3)
		goods.add_child(line)
		line.add_child(Style.picture(Style.resource_icon(resource), 20.0))
		var amount := Style.label(str(inside), Style.SMALL, Style.TEXT if inside > 0 else Style.MUTED, 700)
		amount.custom_minimum_size.x = 26
		line.add_child(amount)
		for step: int in [-10, 10]:
			var button := _button("–" if step < 0 else "+", func() -> void: _creatures.stow(creature, resource, step))
			button.tooltip_text = "Take 10 out" if step < 0 else "Put 10 in"
			button.custom_minimum_size = Vector2(26, 22)
			button.disabled = inside == 0 if step < 0 else mine == 0 or r.room() == 0
			button.modulate.a = 0.3 if button.disabled else 1.0
			line.add_child(button)


func _commands(parent: Control) -> void:
	var r: Record = chosen.r
	var creature := chosen
	var box := _box(parent, "Tasks", 230)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	var orders := []
	for task: String in TASKS:
		if task == "work" and not Species.works_at_base(chosen.info):
			continue
		orders.append([task, "", TASKS[task]])
	for what in Work.gathers(chosen.info):
		orders.append(["gather", what, "Get %s" % { "berry": "berries" }.get(what, what)])
	for order: Array in orders:
		var button := _button(order[2], func() -> void:
			r.passive = order[0] == "passive"
			creature.set_task(order[0], order[1])
			refresh())
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(108, 32)
		button.add_theme_font_size_override("font_size", 14)
		button.set_pressed_no_signal(r.task == order[0] and r.gathers == order[1])
		button.disabled = chosen.ridden or not chosen.alive() or not r.adult() and order[0] in ["gather", "transport", "work", "patrol", "defend"]
		button.modulate.a = 0.4 if button.disabled else 1.0
		grid.add_child(button)
	var more: String = _creatures.companions.command_text(r) if _creatures.companions else ""
	if more != "": # what only masters do
		var button := _button(more, func() -> void:
			_creatures.companions.command(creature)
			refresh())
		button.custom_minimum_size = Vector2(108, 32)
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_color", Style.ACCENT)
		button.tooltip_text = _creatures.companions.extra_info(r.species)["about"]
		button.disabled = not chosen.alive()
		box.add_child(button)
	box.add_child(_text(Species.good_at(chosen.info), Style.SMALL, Style.MUTED, 206))
	box.add_child(_heading("Abilities"))
	for kind: String in ["primary", "secondary", "special"]:
		box.add_child(Style.label(chosen.info[kind]["name"], Style.BODY, Style.TEXT, 600))
	box.add_child(_text(chosen.info["special"].get("about", ""), Style.SMALL, Style.MUTED, 206))
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(space)
	_sure = _action("Let it go", func() -> void:
		if _sure.text != "Really let it go?":
			_sure.text = "Really let it go?"
			return
		_creatures.release(creature)
		chosen = null
		refresh(), chosen.ridden, "")
	box.add_child(_sure)


func _update() -> void:
	var r: Record = chosen.r
	for row: Array in [["health", r.health, r.whole("health")], ["stamina", r.stamina, r.whole("stamina")], ["food", r.hunger, 100.0], ["mood", r.happiness, 100.0], ["trust", r.trust, 100.0], ["effect", r.loyalty, 100.0], ["xp", r.xp, r.needed_xp()]]:
		if _live.has(row[0]):
			_live[row[0]][0].set_value(row[1] / maxf(row[2], 1.0))
			_live[row[0]][1].text = "%d / %d" % [mini(ceili(row[1]), roundi(row[2])), roundi(row[2])]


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
		grid.add_child(_framed(line))
		line.add_child(Style.picture(Parts.portrait(saddle["species"] + "_saddle"), 74.0))
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 4)
		line.add_child(texts)
		texts.add_child(_text(info["saddle"]["name"], Style.BODY, Style.TEXT, 226))
		texts.add_child(Style.label("%s, for %s" % [Species.TIERS[saddle["tier"]], info["name"]], Style.SMALL, Style.MUTED))
		var bar := Parts.Bar.new(Parts.COLORS["xp"], 150.0)
		bar.set_value(float(saddle["wear"]) / 100.0)
		texts.add_child(bar)
		if saddle["wear"] < 99.0:
			texts.add_child(_action("Mend", func() -> void: _creatures.repair(saddle), _creatures.missing({ "repair_kit": 1 }) != "", "Needs a repair kit"))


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
		var button := _button("", func() -> void:
			_kind = id
			refresh())
		button.toggle_mode = true
		button.set_pressed_no_signal(id == _kind)
		button.custom_minimum_size = Vector2(106, 122)
		var on := Style.panel(Color(Style.ACCENT, 0.2), 9, Style.ACCENT, Vector2(4, 4))
		on.shadow_size = 0
		button.add_theme_stylebox_override("pressed", on)
		button.add_theme_stylebox_override("hover_pressed", on)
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
		page.add_child(_text("It lives on: %s." % _homes(info), Style.BODY, Style.MUTED, 360))
		return
	var seen: Dictionary = _creatures.seen[_kind]
	page.add_child(Style.label(info["name"], Style.TITLE, Style.TEXT, 700))
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	page.add_child(tags)
	tags.add_child(Parts.tag(Species.title(info["rarity"]), Species.RARITY_COLOR[info["rarity"]]))
	tags.add_child(Parts.tag("Hostile" if Species.hostile(info) else "Friendly", Style.DANGER if Species.hostile(info) else Parts.COLORS["trust"]))
	tags.add_child(Parts.tag(info["temper"], Style.ACCENT))
	page.add_child(_text(info["about"], Style.BODY, Style.TEXT, 360))
	var way: String = info["tame"]["way"]
	var how: String = Taming.HARD_WAYS["still_hostile" if way == "still" else way] if Species.hostile(info) else Taming.WAYS[way][0]
	if "%d" in how:
		how = how.replace(" (%d more)", "")
	if "%s" in how:
		how = how % _creatures._list(info["tame"].get("gift", {}))
	var foods: Array = info["food"].keys()
	foods.sort_custom(func(a: String, b: String) -> bool: return info["food"][a] > info["food"][b])
	for row: Array in [["Lives on", _homes(info)], ["Awake", { "day": "by day", "night": "at night", "both": "day and night" }[info["active"]]], ["Taming", how + ("." if Species.hostile(info) else ", then feed it.")],
			["Eats", ", ".join(PackedStringArray(foods))], ["Moves", MODES[info["ride"]["mode"]]], [info["special"]["name"], info["special"]["about"]], ["Saddle", "%s (rider level %d)" % [info["saddle"]["name"], Species.saddle_level(_kind, 0)]],
			["So far", "%d tamed, %d beaten%s" % [seen["tamed"], seen["beaten"], ", ridden" if seen["ridden"] else ""]]]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 10)
		page.add_child(pair)
		var left := _text(row[0], Style.SMALL, Style.MUTED, 92)
		left.size_flags_vertical = SIZE_SHRINK_BEGIN
		pair.add_child(left)
		pair.add_child(_text(row[1], Style.BODY, Style.TEXT, 258))


func _homes(info: Dictionary) -> String:
	var names := PackedStringArray()
	for place: String in info["lives"]:
		names.append("the home island" + (" at night" if Species.hostile(info) else "") if place == "home" else place.capitalize())
	return ", ".join(names)


# --- Small parts ------------------------------------------------------------

func _button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(pressed)
	return button


func _action(text: String, pressed: Callable, off: bool, why: String) -> Button:
	var button := _button(text, pressed)
	button.add_theme_font_size_override("font_size", 14)
	button.disabled = off
	button.modulate.a = 0.42 if off else 1.0
	button.tooltip_text = why if off else ""
	return button


func _text(text: String, size: int, color: Color, width: float) -> Label:
	var label := Style.label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	return label


func _heading(text: String) -> Label:
	return Style.label(text, Style.SMALL, Style.ACCENT, 700)


func _box(parent: Control, title: String, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.add_theme_constant_override("separation", 7)
	column.add_child(_heading(title))
	var frame := _framed(column)
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(frame)
	return column


func _framed(inside: Control) -> PanelContainer:
	var frame := PanelContainer.new()
	var back := Style.panel(Color(1, 1, 1, 0.05), 12, Style.EDGE, Vector2(12, 10))
	back.shadow_size = 0
	frame.add_theme_stylebox_override("panel", back)
	frame.add_child(inside)
	return frame
