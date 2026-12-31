extends RefCounted
## Small panels about creatures: the card of the one that the player looks at, the panel of the
## mount, and parts that the creature screen (hud_creatures.gd) uses as well.

const Style = preload("res://scripts/ui/hud_style.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Parts = preload("res://scripts/ui/hud_creature.gd") ## itself: classes in a file cannot call its functions otherwise

const COLORS := { "health": Color("ff5563"), "food": Color("ffb454"), "mood": Color("ff9ac0"), "trust": Color("7fdc9a"), "progress": Color("5fe3e6"), "effect": Color("cf93ff"), "stamina": Color("8fd45f"), "xp": Color("ffd766"), "load": Color("d9a066"), "egg": Color("ffe2ac"), "warmth": Color("ff9a4a"), "loyalty": Color("ffd766") }
const PORTRAITS := "res://assets/creatures/portraits/%s.png"

## Small signs of what a creature does, needs and can: id -> what is inside an SVG of 64 x 64.
const SIGNS := {
	"follow": '<path d="M10 32 H42" stroke="#1d5b69" stroke-width="15" stroke-linecap="round"/><path d="M32 12 L56 32 L32 52Z" fill="#5fe3e6" stroke="#1d5b69" stroke-width="5" stroke-linejoin="round"/><path d="M10 32 H40" stroke="#5fe3e6" stroke-width="8" stroke-linecap="round"/>',
	"stay": '<path d="M16 6 V59" stroke="#5a3115" stroke-width="9" stroke-linecap="round"/><path d="M16 7 V58" stroke="#d79a55" stroke-width="4" stroke-linecap="round"/><path d="M19 9 Q32 3 41 10 T57 11 V36 Q46 42 38 35 T19 35Z" fill="#ff9e42" stroke="#5a3115" stroke-width="4" stroke-linejoin="round"/>',
	"guard": '<path d="M32 5 L56 13 Q58 44 32 60 Q6 44 8 13Z" fill="#6fb8ff" stroke="#17325c" stroke-width="5" stroke-linejoin="round"/><path d="M32 7 L54 14 Q56 42 32 58Z" fill="#3f86d8"/><path d="M32 7 L54 14 Q56 42 32 58 Q8 42 10 14Z" fill="none" stroke="#17325c" stroke-width="2"/>',
	"peace": '<path d="M8 44 Q30 44 30 22 Q30 8 44 8 Q50 8 52 14 L60 18 L52 22 Q52 50 28 54 Q14 56 8 44Z" fill="#f6f3ec" stroke="#3b4668" stroke-width="4.500" stroke-linejoin="round"/><circle cx="44" cy="16" r="2.800" fill="#3b4668"/><path d="M20 42 Q34 42 38 28" stroke="#b9c2da" stroke-width="4" fill="none" stroke-linecap="round"/>',
	"patrol": '<path d="M32 9 A23 23 0 1 1 11 23" fill="none" stroke="#17325c" stroke-width="13" stroke-linecap="round"/><path d="M32 9 A23 23 0 1 1 11 23" fill="none" stroke="#8fd0ff" stroke-width="6.500" stroke-linecap="round"/><path d="M4 26 L22 12 L22 34Z" fill="#8fd0ff" stroke="#17325c" stroke-width="4" stroke-linejoin="round"/>',
	"home": '<path d="M6 31 L32 8 L58 31" fill="none" stroke="#5a3115" stroke-width="10" stroke-linejoin="round" stroke-linecap="round"/><path d="M14 30 L32 14 L50 30 V56 H14Z" fill="#f3c58d" stroke="#5a3115" stroke-width="4" stroke-linejoin="round"/><path d="M26 56 V40 H38 V56Z" fill="#8a4f33" stroke="#5a3115" stroke-width="3"/><path d="M6 31 L32 8 L58 31" fill="none" stroke="#ff8a5a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"/>',
	"work": '<path d="M36 26 L14 54" stroke="#4a2413" stroke-width="12" stroke-linecap="round"/><path d="M36 26 L14 54" stroke="#d79a55" stroke-width="6" stroke-linecap="round"/><path d="M22 14 L34 5 L57 24 L47 36 L37 27 L31 27Z" fill="#c4cbe0" stroke="#2c3350" stroke-width="4.500" stroke-linejoin="round"/>',
	"warmth": '<path d="M33 4 Q36 18 47 27 Q58 40 49 52 Q42 60 32 60 Q19 60 14 50 Q9 39 18 28 Q21 34 26 34 Q24 17 33 4Z" fill="#ff8a3d" stroke="#5e2410" stroke-width="4.500" stroke-linejoin="round"/><path d="M32 34 Q42 43 38 51 Q35 56 31 56 Q24 55 24 48 Q25 41 32 34Z" fill="#ffd75a"/>',
	"power": '<path d="M37 4 L12 36 H29 L24 60 L53 25 H35Z" fill="#ffe27a" stroke="#6b4310" stroke-width="5" stroke-linejoin="round"/>',
	"watch": '<path d="M32 5 L56 13 Q58 44 32 60 Q6 44 8 13Z" fill="#4b4a9c" stroke="#17325c" stroke-width="5" stroke-linejoin="round"/><path d="M29 17 A15 15 0 1 0 45 36 A13 13 0 0 1 29 17Z" fill="#ffe9a8"/>',
	"sleep": '<path d="M26 6 A27 27 0 1 0 58 40 A22 22 0 0 1 26 6Z" fill="#cbbcff" stroke="#3a2c74" stroke-width="4.500" stroke-linejoin="round"/>',
	"star": '<path d="M32 4 L40 23 L60 25 L45 39 L50 59 L32 48 L14 59 L19 39 L4 25 L24 23Z" fill="#ffd75a" stroke="#6b4310" stroke-width="4.500" stroke-linejoin="round"/>',
	"mood": '<circle cx="32" cy="32" r="25" fill="#ff9ac0" stroke="#5e1f40" stroke-width="4.500"/><circle cx="23" cy="27" r="4" fill="#5e1f40"/><circle cx="41" cy="27" r="4" fill="#5e1f40"/><path d="M19 38 Q32 52 45 38" stroke="#5e1f40" stroke-width="5" fill="none" stroke-linecap="round"/>',
	"trust": '<path d="M32 57 C10 41 5 31 5 21 A13.500 13.500 0 0 1 32 17 A13.500 13.500 0 0 1 59 21 C59 31 54 41 32 57Z" fill="#7fdc9a" stroke="#1d5b44" stroke-width="4.500" stroke-linejoin="round"/><path d="M20 30 L29 39 L45 22" stroke="#1d5b44" stroke-width="6" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
	"loyalty": '<path d="M18 36 L12 60 L23 54 L31 61 L34 40Z M46 36 L52 60 L41 54 L33 61 L30 40Z" fill="#ff7a70" stroke="#5e1524" stroke-width="3.500" stroke-linejoin="round"/><circle cx="32" cy="24" r="19" fill="#ffd766" stroke="#6b4310" stroke-width="4.500"/><circle cx="32" cy="24" r="9" fill="#fff3c4"/>',
	"damage": '<path d="M12 52 Q14 26 24 8 Q29 30 22 54Z M29 55 Q32 28 42 9 Q46 32 38 56Z M45 54 Q48 34 57 18 Q60 38 53 54Z" fill="#ff8b7c" stroke="#5e1524" stroke-width="3.500" stroke-linejoin="round"/>',
	"speed": '<path d="M6 14 L28 32 L6 50 V38 L14 32 L6 26Z M30 14 L58 32 L30 50 V38 L40 32 L30 26Z" fill="#8df0b4" stroke="#1d5b44" stroke-width="4" stroke-linejoin="round"/>',
	"danger": '<path d="M32 6 L60 56 H4Z" fill="#ff7a5a" stroke="#5e1524" stroke-width="5" stroke-linejoin="round"/><path d="M32 23 V39" stroke="#fff6e6" stroke-width="7" stroke-linecap="round"/><circle cx="32" cy="48" r="4" fill="#fff6e6"/>',
	"egg": '<path d="M32 5 Q53 24 52 40 Q50 59 32 59 Q14 59 12 40 Q11 24 32 5Z" fill="#fff0d2" stroke="#6b4310" stroke-width="4.500"/><path d="M14 36 L23 30 L31 38 L41 30 L51 37" stroke="#ff9e42" stroke-width="5" fill="none" stroke-linejoin="round" stroke-linecap="round"/>',
	"pen": '<path d="M10 54 L14 39 L43 10 Q48 6 54 12 Q58 17 54 22 L25 50Z" fill="#ffd479" stroke="#5a3115" stroke-width="4.500" stroke-linejoin="round"/><path d="M10 54 L14 39 L25 50Z" fill="#f6ead2" stroke="#5a3115" stroke-width="3.500" stroke-linejoin="round"/>',
	"close": '<path d="M15 15 L49 49 M49 15 L15 49" stroke="#f6f3ec" stroke-width="8" stroke-linecap="round"/>',
}

static var _portraits := {}


static func _static_init() -> void:
	for id: String in SIGNS:
		Style.more_art["sign_" + id] = SIGNS[id]


## A sign from the list above, or the icon of a resource.
static func icon(id: String) -> Texture2D:
	return Style.resource_icon("sign_" + id if SIGNS.has(id) else id)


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


# --- Small parts of the creature pages ----------------------------------------

static func button(text: String, pressed: Callable, size := Style.BODY) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", size)
	node.pressed.connect(pressed)
	return node


## A button that says why it is off when the mouse is on it.
static func action(text: String, pressed: Callable, off := false, why := "") -> Button:
	var node := button(text, pressed, 14)
	node.disabled = off
	node.tooltip_text = why if off else ""
	return node


## Fills a button with the accent colour: the one thing to do now, or what is chosen.
static func highlight(node: Button) -> void:
	for state: String in ["normal", "hover"]:
		var back := Style.flat(Style.ACCENT if state == "normal" else Style.ACCENT.lightened(0.2), 9, Style.ACCENT.lightened(0.35), Vector2(12, 6))
		node.add_theme_stylebox_override(state, back)
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		node.add_theme_color_override(state, Style.DARK)


## A button that is chosen: a soft fill with an edge, so that text and pictures on it stay readable.
static func mark_chosen(node: Button, on: bool) -> void:
	node.toggle_mode = true
	node.set_pressed_no_signal(on)
	Style.mark_chosen(node)


static func words(text: String, size: int, color: Color, width := 0.0) -> Label:
	return Style.words(text, size, color, width)


static func heading(text: String) -> Label:
	return Style.label(text, Style.SMALL, Style.ACCENT, 700)


static func framed(inside: Control) -> PanelContainer:
	return Style.card(inside, Vector2(12, 10))


static func empty(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child) # its size counts at once
		child.queue_free()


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


## Beside the crosshair. A friend: who it is, health, food, and one sign for what it does or needs. A wild one: what one
## must know to win it over or to run. Everything else is on the page of the creature.
class Card extends PanelContainer:
	const WIDTH := 232.0

	var _back: StyleBoxFlat
	var _column: VBoxContainer
	var _name: Label
	var _level: Label
	var _kind: Label
	var _star: TextureRect # points to give out
	var _points: Label
	var _tags: HBoxContainer
	var _bars: VBoxContainer
	var _sign: HBoxContainer
	var _hint: Label
	var _charm: Bar
	var _rows := {} # title -> [bar, number]
	var _key := ""
	var _tight := false
	var _any_tags := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		_back = Style.panel(Style.INK, 14, Style.EDGE, Vector2(14, 10))
		add_theme_stylebox_override("panel", _back)
		var column := VBoxContainer.new()
		_column = column
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 6)
		column.custom_minimum_size.x = WIDTH
		add_child(column)
		var head := VBoxContainer.new()
		head.add_theme_constant_override("separation", 0)
		column.add_child(head)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		head.add_child(top)
		_name = Style.label("", Style.LARGE, Style.TEXT, 700)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top.add_child(_name)
		_level = Style.label("", Style.BODY, Style.ACCENT, 700)
		_level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(_level)
		var below := HBoxContainer.new()
		below.add_theme_constant_override("separation", 4)
		head.add_child(below)
		_kind = Style.label("", Style.SMALL, Style.MUTED)
		_kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		below.add_child(_kind)
		_star = Style.picture(Parts.icon("star"), 15.0)
		below.add_child(_star)
		_points = Style.label("", Style.SMALL, Style.TEXT, 600)
		below.add_child(_points)
		_tags = HBoxContainer.new()
		_tags.add_theme_constant_override("separation", 6)
		column.add_child(_tags)
		_bars = VBoxContainer.new()
		_bars.add_theme_constant_override("separation", 4)
		column.add_child(_bars)
		_sign = HBoxContainer.new()
		_sign.add_theme_constant_override("separation", 7)
		column.add_child(_sign)
		_hint = Style.label("", Style.BODY, Style.SECOND, 600)
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint.custom_minimum_size.x = WIDTH
		column.add_child(_hint)
		_charm = Bar.new(Style.SECOND, WIDTH, 5.0)
		column.add_child(_charm)

	func show_card(card: Dictionary) -> void:
		visible = not card.is_empty()
		if card.is_empty():
			_key = ""
			return
		var titles: Array = card["bars"].map(func(row: Array) -> String: return row[0])
		var key := str([card["name"], card["kind"], card["level"], card["stage"], card["tamed"], card["hostile"], card.get("craft", ""), card.get("points", 0), titles])
		if key != _key:
			_key = key
			_fill(card)
		for row: Array in card["bars"]:
			_rows[row[0]][0].set_value(row[1])
			_rows[row[0]][1].text = row[3] if row.size() > 3 else ""
		var says: Array = card.get("sign", [])
		_sign.visible = not says.is_empty()
		if not says.is_empty() and _sign.get_meta("shown", []) != says:
			_sign.set_meta("shown", says)
			Parts.empty(_sign)
			_sign.add_child(Style.picture(Parts.icon(says[0]), 20.0))
			_sign.add_child(Style.label(says[1], Style.BODY, says[2], 600))
		_hint.text = card["hint"]
		_hint.visible = card["hint"] != "" and says.is_empty()
		_charm.visible = card.has("charm")
		_charm.set_value(card.get("charm", 0.0))

	func _fill(card: Dictionary) -> void:
		_name.text = card["name"]
		_level.text = "Level %d" % card["level"] if card["level"] > 0 else "" # an egg has none
		_kind.text = card["kind"] if card["tamed"] else ("Wild" if card["kind"] == card["name"] else "Wild %s" % card["kind"])
		var points: int = card.get("points", 0)
		_star.visible = points > 0
		_points.visible = points > 0
		_points.text = "%d point%s" % [points, "" if points == 1 else "s"]
		Parts.empty(_tags)
		if card["hostile"]:
			_tags.add_child(Parts.tag("Hostile", Style.DANGER))
		if card["stage"] != "Adult":
			_tags.add_child(Parts.tag(card["stage"], Style.SECOND))
		if card.get("craft", "") != "":
			_tags.add_child(Parts.tag(card["craft"], COLORS["xp"]))
		if not card["tamed"] and card["rarity"] != "common":
			_tags.add_child(Parts.tag(Species.title(card["rarity"]), Species.RARITY_COLOR[card["rarity"]]))
		_any_tags = _tags.get_child_count() > 0
		_tags.visible = _any_tags and not _tight
		Parts.empty(_bars)
		_rows.clear()
		for row: Array in card["bars"]:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 8)
			_bars.add_child(line)
			if card["tamed"]:
				line.add_child(Style.picture(Parts.icon({ "food": "hunger" }.get(row[2], row[2])), 18.0))
			else:
				var title := Style.label(row[0], Style.SMALL, Style.MUTED)
				title.custom_minimum_size.x = 76
				line.add_child(title)
			var bar := Bar.new(COLORS[row[2]], 90.0)
			line.add_child(bar)
			var number := Style.label("", Style.SMALL, Style.TEXT, 600)
			number.custom_minimum_size.x = 62
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(number)
			_rows[row[0]] = [bar, number]

	## Leaves out what one can do without where there is little room.
	func set_tight(on: bool) -> void:
		_tags.visible = _any_tags and not on
		if on == _tight:
			return
		_tight = on
		_column.add_theme_constant_override("separation", 2 if on else 6)
		_bars.add_theme_constant_override("separation", 0 if on else 4)
		_back.content_margin_top = 5 if on else 10
		_back.content_margin_bottom = 5 if on else 10


## A move with its key, darkened while it is not ready.
class MoveBox extends Control:
	var key := ""
	var title := ""
	var wait := 0.0
	var paid := true
	var flat := false ## everything in one line, with a note at the end
	var note := ""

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
		if flat:
			var start := 16.0 + font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(font, Vector2(8, size.y - 9), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.ACCENT)
			draw_string(font, Vector2(start, size.y - 9), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
			var room := size.x - start - font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x - 20.0
			if font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x < room:
				draw_string(font, Vector2(size.x - room - 8.0, size.y - 9), note, HORIZONTAL_ALIGNMENT_RIGHT, room, 12, Style.MUTED)
			return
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
	var _boost: MoveBox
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
		_boost = MoveBox.new()
		_boost.custom_minimum_size = Vector2(306, 27)
		_boost.flat = true
		column.add_child(_boost)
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
		_picture.texture = Parts.portrait(info["species"])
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
		var boost: Array = info.get("boost", [])
		_boost.visible = not boost.is_empty()
		if not boost.is_empty():
			_boost.key = Keys.glyph("empty_hands")
			_boost.title = boost[0]
			_boost.wait = boost[1]
			_boost.paid = boost[2]
			_boost.note = boost[3]
			_boost.queue_redraw()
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
		rows.append(["creature_page", "Look after it"])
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
