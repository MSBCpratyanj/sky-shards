extends RefCounted
## Small panels about creatures: the card of the one that the player looks at, the panel of the
## mount, and parts that the creature screen (hud_creatures.gd) uses as well.

const Style = preload("res://scripts/hud_style.gd")
const Keys = preload("res://scripts/keys.gd")
const Species = preload("res://scripts/creatures/species.gd")

const COLORS := { "health": Color("ff5563"), "food": Color("ffb454"), "mood": Color("ff9ac0"), "trust": Color("7fdc9a"), "progress": Color("5fe3e6"), "effect": Color("cf93ff"), "stamina": Color("8fd45f"), "xp": Color("ffd766") }
const PORTRAITS := "res://assets/creatures/portraits/%s.png"

static var _portraits := {}


static func portrait(species: String) -> Texture2D:
	if not _portraits.has(species):
		var path := PORTRAITS % species
		_portraits[species] = load(path) if ResourceLoader.exists(path) else Style.resource_icon("paw")
	return _portraits[species]


static func tag(text: String, color: Color) -> Control:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var back := Style.panel(Color(color, 0.18), 8, Color(color, 0.55), Vector2(8, 1))
	back.shadow_size = 0
	box.add_theme_stylebox_override("panel", back)
	box.add_child(Style.label(text, Style.SMALL, color.lightened(0.25), 700))
	return box


## A bar that glides to its value.
class Bar extends Control:
	var value := 0.0
	var color := Color.WHITE
	var _shown := -1.0

	func _init(tint: Color, width := 150.0, height := 8.0) -> void:
		color = tint
		custom_minimum_size = Vector2(width, height)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(to: float) -> void:
		value = clampf(to, 0.0, 1.0)
		if _shown < 0.0:
			_shown = value
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_shown = lerpf(_shown, value, 1.0 - exp(-9.0 * delta))
		if absf(_shown - value) < 0.002:
			_shown = value
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.13)
		back.set_corner_radius_all(int(size.y * 0.5))
		draw_style_box(back, Rect2(Vector2.ZERO, size))
		if _shown > 0.01:
			back.bg_color = color
			draw_style_box(back, Rect2(Vector2.ZERO, Vector2(maxf(size.x * _shown, size.y), size.y)))


## Beside the crosshair: who it is, how it feels, and how it can be won over.
class Card extends PanelContainer:
	var _name: Label
	var _kind: Label
	var _tags: HBoxContainer
	var _bars: GridContainer
	var _hint: Label
	var _charm: Bar
	var _rows := {}
	var _key := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		add_theme_stylebox_override("panel", Style.panel(Style.INK, 14, Style.EDGE, Vector2(14, 11)))
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 5)
		column.custom_minimum_size.x = 250
		add_child(column)
		_name = Style.label("", Style.LARGE, Style.TEXT, 700)
		column.add_child(_name)
		_kind = Style.label("", Style.SMALL, Style.MUTED)
		column.add_child(_kind)
		_tags = HBoxContainer.new()
		_tags.add_theme_constant_override("separation", 6)
		column.add_child(_tags)
		_bars = GridContainer.new()
		_bars.columns = 2
		_bars.add_theme_constant_override("h_separation", 10)
		_bars.add_theme_constant_override("v_separation", 3)
		column.add_child(_bars)
		_hint = Style.label("", Style.BODY, Style.SECOND, 600)
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint.custom_minimum_size.x = 250
		column.add_child(_hint)
		_charm = Bar.new(Style.SECOND, 250.0, 5.0)
		column.add_child(_charm)

	func show_card(card: Dictionary) -> void:
		visible = not card.is_empty()
		if card.is_empty():
			_key = ""
			return
		var key := "%s %s %s %s %s" % [card["name"], card["kind"], card["level"], card["stage"], card["tamed"]]
		if key != _key:
			_key = key
			_name.text = card["name"]
			_kind.text = "Level %d %s" % [card["level"], card["kind"]] if card["tamed"] else "Wild, level %d" % card["level"]
			for child in _tags.get_children():
				_tags.remove_child(child) # its size counts at once
				child.queue_free()
			_tags.add_child(load("res://scripts/hud_creature.gd").tag(Species.title(card["rarity"]), Species.RARITY_COLOR[card["rarity"]]))
			if card["stage"] != "Adult":
				_tags.add_child(load("res://scripts/hud_creature.gd").tag(card["stage"], Style.SECOND))
			if card["hostile"]:
				_tags.add_child(load("res://scripts/hud_creature.gd").tag("Hostile", Style.DANGER))
			for child in _bars.get_children():
				_bars.remove_child(child) # its size counts at once
				child.queue_free()
			_rows.clear()
			for row: Array in card["bars"]:
				_bars.add_child(Style.label(row[0], Style.SMALL, Style.MUTED))
				var bar := Bar.new(COLORS[row[2]], 140.0)
				_bars.add_child(bar)
				_rows[row[0]] = bar
		for row: Array in card["bars"]:
			if _rows.has(row[0]):
				_rows[row[0]].set_value(row[1])
		_hint.text = card["hint"]
		_hint.visible = card["hint"] != ""
		_charm.visible = card.has("charm")
		_charm.set_value(card.get("charm", 0.0))


	## Leaves out what one can do without where there is little room.
	func set_tight(on: bool) -> void:
		_tags.visible = not on


## A move with its key, darkened while it is not ready.
class MoveBox extends Control:
	var key := ""
	var title := ""
	var wait := 0.0
	var paid := true

	func _init() -> void:
		custom_minimum_size = Vector2(98, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var back := StyleBoxFlat.new()
		back.set_corner_radius_all(9)
		back.bg_color = Color(1, 1, 1, 0.09)
		back.border_color = Style.ACCENT if wait <= 0.0 and paid else Style.EDGE
		back.set_border_width_all(1)
		draw_style_box(back, Rect2(Vector2.ZERO, size))
		if wait > 0.0:
			back.bg_color = Color(1, 1, 1, 0.10)
			back.border_color = Color.TRANSPARENT
			draw_style_box(back, Rect2(0, 0, size.x * (1.0 - wait), size.y))
		var color := Style.TEXT if wait <= 0.0 and paid else Style.MUTED
		var font := Style.font(600)
		draw_string(font, Vector2(8, size.y - 9), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 13, color)
		if key.begins_with("mouse_"):
			draw_texture_rect(Style.mouse_icon(key.trim_prefix("mouse_")), Rect2(5, 2, 19, 19), false, Color(1, 1, 1, color.a))
		else:
			draw_string(font, Vector2(8, 16), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.ACCENT)


## The mount: health, stamina, its three moves, and the keys that fit what it is doing.
class MountPanel extends PanelContainer:
	var _name: Label
	var _health: Bar
	var _stamina: Bar
	var _wear: Label
	var _moves: Array[MoveBox] = []
	var _help: HFlowContainer
	var _help_key := ""
	var _picture: TextureRect

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		add_theme_stylebox_override("panel", Style.panel(Style.INK, 14, Style.EDGE, Vector2(12, 10)))
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 7)
		add_child(column)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		column.add_child(top)
		_picture = Style.picture(null, 54.0)
		top.add_child(_picture)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", 5)
		top.add_child(texts)
		_name = Style.label("", 16, Style.TEXT, 700)
		texts.add_child(_name)
		_health = Bar.new(COLORS["health"], 200.0, 8.0)
		texts.add_child(_health)
		_stamina = Bar.new(COLORS["stamina"], 200.0, 8.0)
		texts.add_child(_stamina)
		_wear = Style.label("The saddle is nearly worn out", Style.SMALL, Style.DANGER)
		column.add_child(_wear)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		column.add_child(line)
		for i in 3:
			var box := MoveBox.new()
			line.add_child(box)
			_moves.append(box)
		_help = HFlowContainer.new()
		_help.add_theme_constant_override("h_separation", 12)
		_help.add_theme_constant_override("v_separation", 4)
		_help.custom_minimum_size.x = 300
		column.add_child(_help)

	func show_mount(info: Dictionary) -> void:
		visible = not info.is_empty()
		if info.is_empty():
			_help_key = ""
			return
		_name.text = "%s   level %d" % [info["name"], info["level"]]
		_picture.texture = load("res://scripts/hud_creature.gd").portrait(info["species"])
		_health.set_value(info["health"])
		_stamina.set_value(info["stamina"])
		_wear.visible = info["wear"] < 0.15
		for i in 3:
			var move: Array = info["moves"][i]
			var box := _moves[i]
			box.key = Keys.glyph({ "primary": "break_block", "secondary": "place_block", "special": "creature_special" }[move[0]])
			box.title = move[1]
			box.wait = move[2]
			box.paid = move[3]
			box.queue_redraw()
		var rows := [["use", "Get off"], ["sprint", "Faster"]]
		if info["climbing"]:
			rows = [["move_forward", "Up"], ["move_back", "Down"], ["jump", "Let go"]]
		elif info["buried"]:
			rows = [["creature_special", "Come up"]]
		elif info["mode"] == "fly":
			rows += [["jump", "Up"], ["descend", "Down"]] if info["air"] else [["jump", "Take off"]]
		elif info["mode"] == "glide":
			rows += [["jump", "Hold to glide" if info["air"] else "Jump"]]
		elif info["mode"] == "climb":
			rows += [["jump", "Jump"], ["move_forward", "Climb walls"]]
		else:
			rows += [["jump", "Jump"]]
		rows.append(["creature_page", "Bag"])
		var key := str(rows)
		if key == _help_key:
			return
		_help_key = key
		for child in _help.get_children():
			_help.remove_child(child)
			child.queue_free()
		for row: Array in rows:
			var pair := HBoxContainer.new()
			pair.add_theme_constant_override("separation", 5)
			pair.add_child(Style.glyph(Keys.glyph(row[0]), 19.0))
			pair.add_child(Style.label(row[1], Style.SMALL, Style.MUTED))
			_help.add_child(pair)
