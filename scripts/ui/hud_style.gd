extends RefCounted
## Look of the HUD and menus: palette, type scale, theme, vector icons and key glyphs.
## Everything is built in code. Icons are small original SVGs rasterised once at start.

const INK := Color(0.051, 0.066, 0.124, 0.76)
const INK_SOLID := Color(0.066, 0.086, 0.158, 0.97)
const EDGE := Color(0.62, 0.74, 1.0, 0.20)
const TEXT := Color(0.965, 0.953, 0.925)
const MUTED := Color(0.72, 0.75, 0.84)
const ACCENT := Color(0.98, 0.70, 0.29)
const SECOND := Color(0.38, 0.89, 0.91)
const DANGER := Color(1.0, 0.45, 0.39)
const HEAD := Color(0.087, 0.112, 0.196) ## the strip with the tabs at the top of a frame
const CELL := Color(0.108, 0.137, 0.222) ## cards, cells and quiet buttons on a page
const HOT := Color(0.158, 0.198, 0.312) ## the same under the pointer
const RIM := Color(0.196, 0.244, 0.376) ## their edge, and the lines that divide a page
const DARK := Color(0.12, 0.08, 0.03) ## letters on gold

const SMALL := 13
const BODY := 15
const LARGE := 19
const TITLE := 26
const DISPLAY := 44

const ICON_PIXELS := 160.0

static var _fonts := {}
static var _icons := {}
static var _scenes := {}
static var _theme: Theme
static var _sharp := 0.0


static func font(weight := 500) -> Font:
	if not _fonts.has(weight):
		var system := SystemFont.new()
		system.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Roboto", "Noto Sans", "Helvetica Neue", "sans-serif"])
		system.font_weight = weight
		system.hinting = TextServer.HINTING_LIGHT
		system.oversampling = _sharp
		_fonts[weight] = system
	return _fonts[weight]


## Draws the letters with more points, for text that is shown enlarged. 0 = as the window needs it.
static func sharpen(factor: float) -> void:
	_sharp = factor
	for font: SystemFont in _fonts.values():
		if not is_equal_approx(font.oversampling, factor):
			font.oversampling = factor


static func panel(color := INK, radius := 12, edge := EDGE, pad := Vector2(12, 8)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.corner_detail = 8
	box.set_border_width_all(1)
	box.border_color = edge
	box.content_margin_left = pad.x
	box.content_margin_right = pad.x
	box.content_margin_top = pad.y
	box.content_margin_bottom = pad.y
	box.shadow_color = Color(0.0, 0.0, 0.05, 0.16)
	box.shadow_size = 6
	return box


static func label(text := "", size := BODY, color := TEXT, weight := 500) -> Label:
	var node := Label.new()
	node.text = text
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", font(weight))
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node


## For text that sits directly on the game picture.
static func outline(node: Label, width := 6) -> Label:
	node.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.1, 0.7))
	node.add_theme_constant_override("outline_size", width)
	return node


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = BODY
	t.set_stylebox("panel", "PanelContainer", panel())

	var clear := StyleBoxEmpty.new()
	var button := flat(CELL, 9, RIM, Vector2(16, 8))
	var hover: StyleBoxFlat = button.duplicate()
	hover.bg_color = HOT
	hover.border_color = RIM.lightened(0.25)
	var off: StyleBoxFlat = button.duplicate()
	off.bg_color = Color(CELL, 0.55)
	off.border_color = Color(RIM, 0.55)
	var pressed: StyleBoxFlat = button.duplicate()
	pressed.bg_color = ACCENT
	pressed.border_color = ACCENT
	var focus: StyleBoxFlat = button.duplicate()
	focus.draw_center = false
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	for entry in [["normal", button], ["hover", hover], ["pressed", pressed], ["hover_pressed", pressed],
			["focus", focus], ["disabled", off]]:
		t.set_stylebox(entry[0], "Button", entry[1])
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(state, "Button", TEXT)
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", DARK)
	t.set_color("font_disabled_color", "Button", Color(MUTED, 0.7))
	t.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.4))
	t.set_font("font", "Button", font(600))

	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var filled: StyleBoxFlat = track.duplicate()
	filled.bg_color = ACCENT
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_stylebox("focus", "HSlider", clear)
	var knob := '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><circle cx="10" cy="10" r="%s" fill="%s"/><circle cx="10" cy="10" r="%s" fill="#fffaf2"/></svg>'
	t.set_icon("grabber", "HSlider", _svg(knob % [7.5, "#fffaf2", 7.5], 1.0))
	t.set_icon("grabber_highlight", "HSlider", _svg(knob % [10, "#fab34a", 6.5], 1.0))
	t.set_icon("grabber_disabled", "HSlider", _svg(knob % [7, "#8a90a4", 7], 1.0))

	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(1, 1, 1, 0.05)
	bar.set_corner_radius_all(3)
	bar.content_margin_left = 9
	bar.content_margin_right = 3
	bar.expand_margin_left = -6 # a gap between it and what it scrolls
	t.set_stylebox("scroll", "VScrollBar", bar)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grab: StyleBoxFlat = bar.duplicate()
		grab.bg_color = Color(1, 1, 1, 0.25 if state == "grabber" else 0.45)
		t.set_stylebox(state, "VScrollBar", grab)
	t.set_stylebox("panel", "ScrollContainer", clear)
	t.set_stylebox("focus", "ScrollContainer", clear)
	_theme = t
	return t


# --- Parts of the pages -----------------------------------------------------

## A box without a shadow, for everything that lies on a page.
static func flat(color := CELL, radius := 10, edge := RIM, pad := Vector2(12, 8)) -> StyleBoxFlat:
	var box := panel(color, radius, edge, pad)
	box.shadow_size = 0
	return box


## The main button of a page: golden, and only one of them where possible.
static func golden(text: String, action := Callable(), high := 46.0) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = high
	if action.is_valid():
		button.pressed.connect(action)
	return gild(button)


static func gild(button: Button) -> Button:
	var main := flat(ACCENT, 10, ACCENT.lightened(0.35), Vector2(18, 8))
	var bright: StyleBoxFlat = main.duplicate()
	bright.bg_color = ACCENT.lightened(0.22)
	for state: Array in [["normal", main], ["hover", bright], ["pressed", bright]]:
		button.add_theme_stylebox_override(state[0], state[1])
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, DARK)
	button.add_theme_font_override("font", font(700))
	button.add_theme_font_size_override("font_size", 17)
	return button


## A quiet button.
static func button(text: String, action := Callable(), high := 38.0) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size.y = high
	if action.is_valid():
		node.pressed.connect(action)
	return node


## A tab inside a page: golden while it is the chosen one.
static func chip(text: String, action := Callable()) -> Button:
	var node := button(text, action, 34.0)
	node.toggle_mode = true
	for state: Array in [["normal", CELL, RIM], ["hover", HOT, RIM.lightened(0.25)], ["pressed", ACCENT, ACCENT], ["hover_pressed", ACCENT, ACCENT]]:
		node.add_theme_stylebox_override(state[0], flat(state[1], 9, state[2], Vector2(15, 5)))
	return node


## What a chosen cell or card looks like: a golden edge. For toggle buttons.
static func mark_chosen(node: Button, radius := 10) -> Button:
	var on := flat(CELL.lerp(ACCENT, 0.17), radius, ACCENT, Vector2(4, 4))
	on.set_border_width_all(2)
	for state: String in ["pressed", "hover_pressed"]:
		node.add_theme_stylebox_override(state, on)
		node.add_theme_color_override("font_%s_color" % state, TEXT)
	return node


## A line that divides a page.
static func divider(vertical := false) -> Control:
	var line := ColorRect.new()
	line.color = Color(RIM, 0.85)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(1, 1)
	if vertical:
		line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


## Text of several lines.
static func words(text: String, size := BODY, color := MUTED, width := 0.0) -> Label:
	var node := label(text, size, color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x = width
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node


## A box with a line around it and something in it.
static func card(inside: Control, pad := Vector2(12, 9), color := CELL) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", flat(color, 11, RIM, pad))
	box.add_child(inside)
	return box


## The button that closes a page.
static func cross_button(action: Callable) -> Button:
	var node := button("", action, 38.0)
	node.name = "Close"
	node.icon = cross()
	node.expand_icon = true
	node.custom_minimum_size.x = 38
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.tooltip_text = "Close (Esc)"
	for state: Array in [["normal", Color.TRANSPARENT], ["hover", HOT], ["pressed", HOT]]:
		node.add_theme_stylebox_override(state[0], flat(state[1], 9, Color.TRANSPARENT, Vector2(8, 8)))
	return node


static func cross() -> Texture2D:
	return _icon("cross", '<path d="M15 15 L49 49 M49 15 L15 49" stroke="#f6f3ec" stroke-width="6.5" stroke-linecap="round"/>')


## The crystals in the corner of every frame.
static func emblem() -> Texture2D:
	return _icon("emblem", '''
<defs><radialGradient id="g" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#4fe3f5" stop-opacity="0.45"/><stop offset="1" stop-color="#4fe3f5" stop-opacity="0"/></radialGradient></defs>
<circle cx="32" cy="34" r="31" fill="url(#g)"/>
<path d="M28 3 L41 19 L38 58 H20 L15 19Z" fill="#23a7cf"/><path d="M28 3 L15 19 L25 24Z" fill="#e2fffd"/><path d="M28 3 L41 19 L25 24Z" fill="#94f4f5"/>
<path d="M15 19 L25 24 L28 58 H20Z" fill="#8fefF5"/><path d="M25 24 L41 19 L38 58 H28Z" fill="#37bfdf"/><path d="M34 21.300 L41 19 L38 58 H34Z" fill="#1f8fc0"/><path d="M25 24 L28 58" stroke="#f2ffff" stroke-width="1.600" opacity="0.850"/>
<path d="M48 27 L55 37 L52 58 H43 L41 37Z" fill="#2aa9d2"/><path d="M48 27 L41 37 L46 40Z" fill="#d8fffd"/><path d="M41 37 L46 40 L47 58 H43Z" fill="#86eaf2"/><path d="M48 27 L55 37 L46 40Z" fill="#7fe6ef"/>''')


## A goal: a golden diamond, filled once it is reached.
static func diamond(filled := false, tint := ACCENT) -> Texture2D:
	return _icon("diamond_%s_%s" % [filled, tint.to_html(false)], '<path d="M32 7 L57 32 L32 57 L7 32Z" fill="%s" fill-opacity="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/>' % ["#" + tint.to_html(false), 1 if filled else 0, "#" + tint.to_html(false)])


## A wide picture with round corners that fills its place. Taken by tests/pictures/make_pictures.gd.
static func scene(file: String, high := 200.0) -> Control:
	if not _scenes.has(file): # stays loaded, so that a page opens at once the next time
		_scenes[file] = load("res://assets/pictures/%s.jpg" % file)
	var texture: Texture2D = _scenes[file]
	var frame := PanelContainer.new() # rounds the corners of what is in it
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", flat(CELL, 11, CELL, Vector2.ZERO))
	frame.custom_minimum_size.y = high
	var rect := picture(texture, 0.0)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.size_flags_vertical = Control.SIZE_FILL
	frame.add_child(rect)
	return frame


# --- Icons ------------------------------------------------------------------

## Systems add icons for their things here: id -> what is inside an SVG of 64 x 64.
static var more_art := {}


## Icon of a resource. Unknown ones get a faceted orb in the given (or a derived) colour.
static func resource_icon(resource: String, tint := Color.TRANSPARENT) -> Texture2D:
	if more_art.has(resource):
		return _icon(resource, more_art[resource])
	if RESOURCE_ART.has(resource):
		return _icon(resource, RESOURCE_ART[resource])
	if tint.a == 0.0:
		tint = Color.from_hsv(float(resource.hash() % 360) / 360.0, 0.5, 0.9)
	return _icon("orb_" + tint.to_html(false), ORB_ART
			.replace("LIGHT", "#" + tint.lightened(0.45).to_html(false))
			.replace("MID", "#" + tint.to_html(false))
			.replace("DARK", "#" + tint.darkened(0.35).to_html(false))
			.replace("DEEP", "#" + tint.darkened(0.6).to_html(false)))


## part: "left", "right" or "wheel" is the highlighted part of the mouse.
static func mouse_icon(part: String) -> Texture2D:
	var art := '<rect x="13" y="5" width="38" height="54" rx="19" fill="#1a2036" stroke="#f6f3ec" stroke-width="3.6"/>'
	match part:
		"left":
			art += '<path d="M30 8.5 V29 H15 V24 A17 17 0 0 1 30 8.5Z" fill="#fab34a"/>'
		"right":
			art += '<path d="M34 8.5 V29 H49 V24 A17 17 0 0 0 34 8.5Z" fill="#fab34a"/>'
	art += '<path d="M32 7 V29 M15 30.5 H49" stroke="#f6f3ec" stroke-width="2.6" fill="none"/>'
	if part == "wheel":
		art += '<rect x="26.5" y="13" width="11" height="19" rx="5.5" fill="#fab34a" stroke="#1a2036" stroke-width="2"/>'
	return _icon("mouse_" + part, art)


static func blocked_icon() -> Texture2D:
	return _icon("blocked", '<circle cx="32" cy="32" r="22" fill="none" stroke="#ff8b7c" stroke-width="6"/><path d="M17 17 L47 47" stroke="#ff8b7c" stroke-width="6"/>')


## A key cap ("W", "Esc") or, for "mouse_left" and similar, a drawn mouse.
static func glyph(key: String, size := 22.0) -> Control:
	if key.begins_with("mouse_"):
		var icon := picture(mouse_icon(key.trim_prefix("mouse_")), size)
		return icon
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := panel(Color(0.965, 0.953, 0.925, 0.94), 5, Color(0.6, 0.6, 0.68), Vector2(6, 0))
	box.set_border_width_all(0)
	box.border_width_bottom = 2
	box.shadow_size = 0
	cap.add_theme_stylebox_override("panel", box)
	cap.custom_minimum_size = Vector2(size, size)
	var text := label(key, SMALL, Color(0.1, 0.11, 0.19), 700)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_child(text)
	return cap


static func picture(texture: Texture2D, size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size, size)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func _icon(key: String, art: String) -> Texture2D:
	if not _icons.has(key):
		_icons[key] = _svg('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">%s</svg>' % art, ICON_PIXELS / 64.0)
	return _icons[key]


static func _svg(source: String, scale: float) -> Texture2D:
	var image := Image.new()
	if image.load_svg_from_string(source, scale) != OK:
		push_error("HUD: bad icon")
		return PlaceholderTexture2D.new()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


const RESOURCE_ART := {
	"hunger": '''
<path d="M36 34 L50 48" stroke="#5a3115" stroke-width="11" stroke-linecap="round"/><path d="M36 34 L50 48" stroke="#f6ead2" stroke-width="6" stroke-linecap="round"/><circle cx="53" cy="47" r="5" fill="#f6ead2" stroke="#5a3115" stroke-width="2.5"/><circle cx="48" cy="53" r="5" fill="#f6ead2" stroke="#5a3115" stroke-width="2.5"/>
<path d="M9 22 Q9 7 25 7 Q43 9 43 27 Q43 41 30 41 Q10 40 9 22Z" fill="#d9803a" stroke="#5a3115" stroke-width="3"/><path d="M15 20 Q17 13 25 13" stroke="#ffc889" stroke-width="4" stroke-linecap="round" fill="none"/>''',
	"seedling": '''
<path d="M17 40 H47 L43 58 Q32 62 21 58Z" fill="#b9794a" stroke="#5a3115" stroke-width="2.500" stroke-linejoin="round"/><path d="M15 36 H49 V43 H15Z" fill="#d79a55" stroke="#5a3115" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M32 38 Q31 26 33 17" stroke="#3f8f5c" stroke-width="4" stroke-linecap="round" fill="none"/><path d="M32 28 Q12 28 10 11 Q29 9 32 28Z" fill="#5fd39a" stroke="#1d5b44" stroke-width="2.500"/><path d="M33 21 Q36 4 54 5 Q54 22 33 21Z" fill="#8df0b4" stroke="#1d5b44" stroke-width="2.500"/>''',
	"marrowstone": '''
<path d="M13 57 Q5 40 12 25 Q14 17 21 13 L27 22 L24 57Z" fill="#f4e8cc" stroke="#6b5136" stroke-width="2.500" stroke-linejoin="round"/><path d="M51 57 Q59 42 53 28 Q50 20 44 17 L38 26 L40 57Z" fill="#d9c5a0" stroke="#6b5136" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M32 4 L41 17 L39 55 L25 55 L23 18Z" fill="#ffb03a" stroke="#7d4310" stroke-width="2.500" stroke-linejoin="round"/><path d="M32 4 L33 55 L25 55 L23 18Z" fill="#ffdc86"/><path d="M20 34 L26 41 V57 H15Z M45 38 L49 47 L47 57 H38 L39 45Z" fill="#ff8f1f" stroke="#7d4310" stroke-width="2.200" stroke-linejoin="round"/>
<path d="M12 29 Q9 40 14 50" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none"/>''',
	"prism_salt": '''
<path d="M8 50 L30 42 L56 49 L34 60Z" fill="#dfe8f2" stroke="#55607e" stroke-width="2.500" stroke-linejoin="round"/><path d="M27 6 L41 11 L44 47 L31 53 L20 46Z" fill="#c9b6ff" stroke="#4a3f7a" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M27 6 L32 14 L31 53 L20 46Z" fill="#fff2fb"/><path d="M32 14 L41 11 L44 47 L31 53Z" fill="#a9d8ff"/><path d="M31 36 L44 30 L44 47 L31 53Z" fill="#ffb6dc"/><path d="M46 27 L55 31 L54 48 L46 51 L42 46Z" fill="#a8f0dc" stroke="#3a6a72" stroke-width="2.200" stroke-linejoin="round"/><path d="M12 32 L20 29 L21 47 L14 50 L9 46Z" fill="#ffe7a6" stroke="#7a6440" stroke-width="2.200" stroke-linejoin="round"/>
<path d="M26 16 L25 40" stroke="#ffffff" stroke-width="3" stroke-linecap="round"/>''',
	"resin": '''
<path d="M5 12 Q32 2 59 13 L56 25 Q32 16 8 25Z" fill="#8a5a38" stroke="#40230f" stroke-width="2.500" stroke-linejoin="round"/><path d="M12 15 Q32 8 53 16" stroke="#c08a58" stroke-width="3" stroke-linecap="round" fill="none"/>
<path d="M22 19 Q34 16 43 20 Q41 28 46 38 Q53 60 32 61 Q11 60 18 39 Q24 28 22 19Z" fill="#ff9d1c" stroke="#7a3d08" stroke-width="2.500" stroke-linejoin="round"/><path d="M20 45 Q22 56 33 56 Q44 55 43 43 Q34 51 20 45Z" fill="#ffc94d"/>
<path d="M29 25 Q29 33 24 41" stroke="#fff3c4" stroke-width="4" stroke-linecap="round" fill="none"/><circle cx="37" cy="40" r="3" fill="#ffe08a"/>''',
	"ration": '''
<path d="M8 26 Q32 14 56 26 L52 52 Q32 62 12 52Z" fill="#e9b872" stroke="#6b3d1b" stroke-width="2.500" stroke-linejoin="round"/><path d="M8 26 Q32 38 56 26 Q32 14 8 26Z" fill="#f7d9a0" stroke="#6b3d1b" stroke-width="2.500"/>
<circle cx="24" cy="25" r="4.500" fill="#ff5f7d"/><circle cx="35" cy="28" r="4.500" fill="#ff8a4a"/><circle cx="42" cy="23" r="3.500" fill="#ff5f7d"/><path d="M29 33 V57 M12 40 Q32 50 53 40" stroke="#8fbf6a" stroke-width="3.500" fill="none"/>''',
	"tonic": '''
<path d="M25 8 H39 V22 Q53 30 51 45 Q49 59 32 59 Q15 59 13 45 Q11 30 25 22Z" fill="#cfeef5" stroke="#1d3d55" stroke-width="2.500" stroke-linejoin="round"/><path d="M16 38 Q24 33 32 38 T48 38 Q51 56 32 56 Q13 56 16 38Z" fill="#3fd6c4"/>
<rect x="23" y="4" width="18" height="8" rx="3" fill="#b9794a" stroke="#5a3115" stroke-width="2.500"/><path d="M32 41 V52 M26.500 46.500 H37.500" stroke="#ffffff" stroke-width="4" stroke-linecap="round"/><path d="M20 30 Q17 34 17 39" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none"/>''',
	"health": '''
<defs><radialGradient id="h" cx="0.34" cy="0.30" r="0.85"><stop offset="0" stop-color="#ffb3a8"/><stop offset="0.4" stop-color="#ff5563"/><stop offset="1" stop-color="#b81c4a"/></radialGradient></defs>
<path d="M32 57 C10 41 5 31 5 21 A13.500 13.500 0 0 1 32 17 A13.500 13.500 0 0 1 59 21 C59 31 54 41 32 57Z" fill="url(#h)" stroke="#2a0a1c" stroke-width="3" stroke-linejoin="round"/>
<ellipse cx="18" cy="19" rx="6" ry="4" transform="rotate(-35 18 19)" fill="#fff3ee" opacity="0.850"/>''',
	"stamina": '''
<path d="M38 3 L12 36 H28 L23 61 L52 25 H35 Z" fill="#ffd75a" stroke="#4a2c08" stroke-width="4" stroke-linejoin="round"/><path d="M35 11 L20 32 H31" stroke="#fff6cf" stroke-width="3.500" fill="none" stroke-linecap="round" stroke-linejoin="round" opacity="0.900"/>''',
	"hide": '''
<path d="M14 8 Q22 14 32 13 Q42 14 50 8 L59 16 Q52 24 53 33 Q54 44 60 50 L49 58 Q41 50 32 51 Q23 50 15 58 L4 50 Q10 44 11 33 Q12 24 5 16Z" fill="#5b4596" stroke="#2c1d55" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M20 19 Q32 23 44 19 Q42 32 45 43 Q32 39 19 43 Q22 32 20 19Z" fill="#8a70c8"/>
<path d="M27 26 L30 34 M37 26 L34 34 M32 29 L32 37" stroke="#ff6d9d" stroke-width="2.400" stroke-linecap="round"/>''',
	"paw": '''
<ellipse cx="32" cy="43" rx="15" ry="12" fill="#aeb6cc"/><ellipse cx="13" cy="29" rx="6" ry="8" fill="#aeb6cc"/><ellipse cx="25" cy="17" rx="6" ry="8" fill="#aeb6cc"/><ellipse cx="40" cy="17" rx="6" ry="8" fill="#aeb6cc"/><ellipse cx="52" cy="29" rx="6" ry="8" fill="#aeb6cc"/>''',
	"fiber": '''
<g stroke-linecap="round" fill="none"><path d="M18 58 Q12 32 22 7 M27 58 Q24 30 31 5 M37 58 Q38 30 39 6 M46 58 Q52 34 48 9" stroke="#4c8f56" stroke-width="7"/><path d="M18 58 Q12 32 22 7 M27 58 Q24 30 31 5 M37 58 Q38 30 39 6 M46 58 Q52 34 48 9" stroke="#a5dc8c" stroke-width="3"/></g>
<path d="M12 36 Q32 44 53 36 V45 Q32 53 12 45Z" fill="#d79a55" stroke="#7a4a22" stroke-width="2"/><path d="M14 40 Q32 48 51 40" stroke="#f3c88a" stroke-width="1.800" fill="none"/>''',
	"honey": '''
<path d="M14 22 H50 Q58 38 50 54 Q32 62 14 54 Q6 38 14 22Z" fill="#ffb32e" stroke="#7d4310" stroke-width="2.500"/><path d="M12 30 Q22 37 32 31 Q42 25 52 31 Q56 42 49 52 Q32 59 15 52 Q8 41 12 30Z" fill="#ff930f"/>
<path d="M16 34 Q14 44 19 50" stroke="#fff0b8" stroke-width="4" stroke-linecap="round" fill="none"/><rect x="11" y="10" width="42" height="13" rx="5" fill="#b9794a" stroke="#5a3115" stroke-width="2.500"/><path d="M16 15 H48" stroke="#e8b27c" stroke-width="2.500" stroke-linecap="round"/>''',
	"meat": '''
<path d="M44 40 L55 51 M52 46 a5 5 0 1 1 6 7 a5 5 0 1 1 -8 3 L42 46Z" fill="#fff4e2" stroke="#8a6a55" stroke-width="2.500"/>
<path d="M10 14 Q26 -2 44 12 Q58 28 44 43 Q30 54 15 42 Q0 28 10 14Z" fill="#c8434e" stroke="#5e1524" stroke-width="2.500"/><path d="M15 18 Q27 7 40 16 Q50 28 40 38 Q29 45 19 36 Q9 28 15 18Z" fill="#ee7d7a"/>
<ellipse cx="28" cy="26" rx="6" ry="5" fill="#fff0dc" stroke="#b5475a" stroke-width="2"/>''',
	"chitin": '''
<path d="M32 4 Q54 12 57 34 Q52 54 32 61 Q12 54 7 34 Q10 12 32 4Z" fill="#3c3568" stroke="#1a1538" stroke-width="2.500"/><path d="M32 4 Q42 28 32 61 Q22 28 32 4Z" fill="#7568b4"/>
<path d="M12 26 Q32 34 52 26 M10 40 Q32 48 54 40" stroke="#1a1538" stroke-width="2.500" fill="none"/><path d="M17 17 Q24 11 28 11" stroke="#bfb4f2" stroke-width="3.500" stroke-linecap="round" fill="none"/>''',
	"glowcap": '''
<circle cx="32" cy="28" r="27" fill="#49f0dc" opacity="0.200"/><path d="M27 34 Q26 50 22 58 H42 Q38 50 37 34Z" fill="#e6dcec" stroke="#3a2a55" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M6 34 Q8 7 32 6 Q56 7 58 34 Q45 41 32 41 Q19 41 6 34Z" fill="#2ab8b4" stroke="#0f3d55" stroke-width="2.500" stroke-linejoin="round"/><path d="M6 34 Q32 25 58 34 Q45 41 32 41 Q19 41 6 34Z" fill="#a8fff0"/>
<circle cx="22" cy="19" r="4.500" fill="#c9fff6"/><circle cx="37" cy="14" r="3.500" fill="#c9fff6"/><circle cx="45" cy="24" r="4" fill="#c9fff6"/><path d="M22 34 V38 M32 32 V40 M42 34 V38" stroke="#2ab8b4" stroke-width="2.200" stroke-linecap="round"/>''',
	"pearl": '''
<defs><radialGradient id="pe" cx="0.36" cy="0.30" r="0.85"><stop offset="0" stop-color="#ffffff"/><stop offset="0.5" stop-color="#ffe3ef"/><stop offset="1" stop-color="#b9a4dc"/></radialGradient></defs>
<path d="M6 32 Q8 8 32 5 Q56 8 58 32 L46 36 H18Z" fill="#e59ab4" stroke="#6b2a4a" stroke-width="2.500" stroke-linejoin="round"/><path d="M32 6 V34 M20 9 L25 34 M44 9 L39 34" stroke="#ffd3df" stroke-width="2.600" stroke-linecap="round"/>
<path d="M5 38 Q32 30 59 38 Q56 58 32 60 Q8 58 5 38Z" fill="#c8708f" stroke="#6b2a4a" stroke-width="2.500" stroke-linejoin="round"/><circle cx="32" cy="36" r="12.500" fill="url(#pe)" stroke="#6d5a94" stroke-width="2"/><circle cx="28" cy="32" r="3" fill="#ffffff"/>''',
	"silkpetal": '''
<path d="M32 34 Q31 50 26 60" stroke="#3f8f5c" stroke-width="4" stroke-linecap="round" fill="none"/>
<path d="M32 30 Q8 34 6 56 Q22 54 32 30Z" fill="#ff8fc0" stroke="#8a2a5e" stroke-width="2.300" stroke-linejoin="round"/><path d="M32 30 Q56 34 58 56 Q42 54 32 30Z" fill="#ff8fc0" stroke="#8a2a5e" stroke-width="2.300" stroke-linejoin="round"/>
<path d="M32 30 Q6 26 9 8 Q27 8 32 30Z" fill="#ffc2dc" stroke="#8a2a5e" stroke-width="2.300" stroke-linejoin="round"/><path d="M32 30 Q58 26 55 8 Q37 8 32 30Z" fill="#ffc2dc" stroke="#8a2a5e" stroke-width="2.300" stroke-linejoin="round"/>
<path d="M32 30 Q20 14 32 3 Q44 14 32 30Z" fill="#ffe6f1" stroke="#8a2a5e" stroke-width="2.300" stroke-linejoin="round"/><circle cx="32" cy="30" r="5" fill="#ffd75a" stroke="#8a5a1a" stroke-width="2"/>''',
	"balm": '''
<path d="M24 8 H40 V20 Q56 30 54 46 Q50 60 32 60 Q14 60 10 46 Q8 30 24 20Z" fill="#d9f5ff" opacity="0.450" stroke="#bfe8f5" stroke-width="2.500"/><path d="M13 38 Q32 32 51 38 Q56 56 32 57 Q8 56 13 38Z" fill="#6fe8a0"/>
<circle cx="25" cy="47" r="3" fill="#e4ffe9"/><circle cx="38" cy="50" r="2.200" fill="#e4ffe9"/><rect x="22" y="3" width="20" height="9" rx="3" fill="#b9794a" stroke="#5a3115" stroke-width="2"/>''',
	"repair_kit": '''
<rect x="7" y="22" width="50" height="33" rx="6" fill="#a65a30" stroke="#54270f" stroke-width="2.500"/><path d="M22 22 V14 Q22 9 27 9 H37 Q42 9 42 14 V22" stroke="#54270f" stroke-width="4.500" fill="none"/>
<path d="M8 34 H56" stroke="#e09a5c" stroke-width="2.500"/><path d="M18 48 L42 28" stroke="#e8e2d4" stroke-width="4" stroke-linecap="round"/><path d="M42 28 q8 6 0 13 q-7 7 -14 8" stroke="#6fe6ea" stroke-width="2.500" fill="none"/>''',
	"armor_plates": '''
<path d="M32 5 L56 14 Q57 42 32 60 Q7 42 8 14Z" fill="#8d98ad" stroke="#333b52" stroke-width="2.500" stroke-linejoin="round"/><path d="M32 5 L56 14 Q57 42 32 60Z" fill="#626d86"/><path d="M32 16 L46 21 Q46 37 32 48 Q18 37 18 21Z" fill="#3fb7bd" stroke="#1d5b69" stroke-width="2"/><path d="M32 16 L18 21 Q18 37 32 48Z" fill="#8cecec"/>''',
	"cargo_bags": '''
<path d="M10 16 Q32 4 54 16" stroke="#7a4a22" stroke-width="5" fill="none"/><rect x="5" y="17" width="25" height="36" rx="7" fill="#c08a52" stroke="#5a3115" stroke-width="2.500"/><rect x="34" y="17" width="25" height="36" rx="7" fill="#a87342" stroke="#5a3115" stroke-width="2.500"/>
<path d="M5 28 Q17 37 30 28 M34 28 Q46 37 59 28" stroke="#5a3115" stroke-width="2.500" fill="none"/><circle cx="17.500" cy="33" r="3" fill="#ffd479"/><circle cx="46.500" cy="33" r="3" fill="#ffd479"/>''',
	"ornaments": '''
<path d="M8 12 Q32 26 56 12" stroke="#7a4a22" stroke-width="3" fill="none"/><path d="M10 14 L22 19 L14 36Z" fill="#ff7a70"/><path d="M42 19 L54 14 L51 36Z" fill="#5fe3e6"/>
<rect x="24" y="27" width="16" height="22" rx="5" fill="#ffd479" stroke="#7d4310" stroke-width="2.500"/><path d="M32 20 V27 M32 49 V58" stroke="#7d4310" stroke-width="3"/><ellipse cx="32" cy="38" rx="4" ry="6" fill="#fffbe0"/>''',
	"saddle": '''
<path d="M10 24 Q8 48 20 54 H44 Q56 48 54 24Z" fill="#3fb7bd"/><path d="M12 42 Q16 50 21 51 H43 Q48 50 52 42" stroke="#ffd479" stroke-width="3" fill="none"/>
<path d="M7 17 Q9 9 16 12 Q22 24 34 23 Q46 22 51 9 Q59 8 58 18 Q55 34 44 39 H22 Q10 33 7 17Z" fill="#a65a30" stroke="#54270f" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M13 17 Q21 29 35 28 Q48 27 54 15" stroke="#e09a5c" stroke-width="2.600" fill="none" stroke-linecap="round"/>
<path d="M32 39 V49" stroke="#54270f" stroke-width="4"/><path d="M26 59 Q24 49 32 48 Q40 49 38 59Z" fill="none" stroke="#e8e2d4" stroke-width="3.400" stroke-linejoin="round"/>''',
	"berry": '''
<defs><radialGradient id="r" cx="0.36" cy="0.32" r="0.8"><stop offset="0" stop-color="#ffd6a0"/><stop offset="0.35" stop-color="#ff7a70"/><stop offset="1" stop-color="#b8264e"/></radialGradient></defs>
<path d="M22 32 Q26 14 40 9 M44 36 Q46 20 40 9" stroke="#3d7a5a" stroke-width="3.600" fill="none" stroke-linecap="round"/>
<path d="M40 10 Q52 2 61 11 Q51 20 40 10Z" fill="#5fc58a"/><path d="M40 10 Q51 9 61 11" stroke="#2f7a58" stroke-width="1.600" fill="none"/>
<circle cx="21" cy="42" r="15" fill="url(#r)"/><circle cx="45" cy="46" r="13" fill="url(#r)"/>
<ellipse cx="15.500" cy="36" rx="4.400" ry="3" transform="rotate(-35 15.500 36)" fill="#fff6e6" opacity="0.850"/>
<ellipse cx="40.500" cy="41" rx="3.600" ry="2.500" transform="rotate(-35 40.500 41)" fill="#fff6e6" opacity="0.850"/>''',
	"wood": '''
<defs><linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b9774a"/><stop offset="0.45" stop-color="#8a4f33"/><stop offset="1" stop-color="#4f2a26"/></linearGradient></defs>
<g transform="rotate(-27 32 32)">
<path d="M22 19 L17 9 Q21 5 26 7.500 L32 19Z" fill="#8a4f33"/><ellipse cx="21.300" cy="7.900" rx="4.800" ry="2.700" transform="rotate(-20 21.300 7.900)" fill="#f0c088"/>
<path d="M10 18 H49 V46 H10 C3 46 3 18 10 18Z" fill="url(#b)"/>
<path d="M9 25 H25 M31 23.500 H41 M7.500 32 H18 M23 33 H38 M10 39.500 H29 M34 40.500 H42" stroke="#3c1f20" stroke-width="2" stroke-linecap="round" fill="none" opacity="0.55"/>
<path d="M10 20.500 H46" stroke="#e3a672" stroke-width="2" stroke-linecap="round" opacity="0.7"/>
<ellipse cx="49" cy="32" rx="9.500" ry="14" fill="#6b3a2a"/><ellipse cx="49.300" cy="32" rx="7.800" ry="12" fill="#f3c58d"/>
<ellipse cx="49.300" cy="32" rx="5.100" ry="8" fill="none" stroke="#c98a55" stroke-width="1.700"/><ellipse cx="49.300" cy="32" rx="2.200" ry="3.600" fill="#c98a55"/>
</g>''',
	"sunglass": '''
<path d="M30 60 L5 33 L9 22 L20 27 L34 56Z" fill="#e88a1c" stroke="#6b3608" stroke-width="2.500" stroke-linejoin="round"/><path d="M34 60 L59 33 L56 21 L45 26 L30 56Z" fill="#d9761a" stroke="#6b3608" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M29 58 L15 20 L21 9 L31 16 L36 58Z" fill="#ffb935" stroke="#6b3608" stroke-width="2.500" stroke-linejoin="round"/><path d="M34 59 L34 13 L44 5 L51 17 L39 59Z" fill="#ffcf5e" stroke="#6b3608" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M21 14 L31 50 M42 12 L38 48" stroke="#fff4cf" stroke-width="3" stroke-linecap="round"/><path d="M12 27 L24 46" stroke="#ffc873" stroke-width="2.500" stroke-linecap="round"/>''',
	"rime": '''
<path d="M32 3 L38 26 L32 33 L26 26Z M32 61 L26 38 L32 32 L38 38Z M6 18 L29 24 L31 33 L22 34Z M58 46 L35 40 L33 31 L42 30Z M58 18 L42 34 L33 33 L35 24Z M6 46 L22 30 L31 31 L29 40Z" fill="#bfe6ff" stroke="#2f5c8f" stroke-width="2.300" stroke-linejoin="round"/>
<path d="M32 3 L32 33 L26 26Z M32 61 L32 32 L38 38Z M6 18 L31 33 L22 34Z M58 46 L33 31 L42 30Z M58 18 L33 33 L42 34Z M6 46 L31 31 L22 30Z" fill="#6fb4ee"/><circle cx="32" cy="32" r="6" fill="#f4fcff" stroke="#2f5c8f" stroke-width="2"/>
<path d="M32 10 V22 M13 21 L24 27 M51 21 L41 28" stroke="#ffffff" stroke-width="2.200" stroke-linecap="round"/>''',
	"emberstone": '''
<path d="M23 48 L17 22 L25 14 L32 24 L34 50Z" fill="#ff7a24" stroke="#5c1608" stroke-width="2.500" stroke-linejoin="round"/><path d="M31 50 L31 14 L39 4 L46 15 L42 50Z" fill="#ff4a22" stroke="#5c1608" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M31 14 L39 4 L37 48 L31 50Z" fill="#ffb04a"/><path d="M17 22 L25 14 L27 48 L23 48Z" fill="#ffd27a"/>
<path d="M4 47 L9 32 L18 30 L25 42 L36 47 L45 38 L48 28 L57 33 L60 47 L51 58 L30 62 L11 58Z" fill="#3b333d" stroke="#171118" stroke-width="2.500" stroke-linejoin="round"/><path d="M9 32 L18 30 L25 42 L15 46Z M45 38 L48 28 L57 33 L52 44Z" fill="#6a5d6c"/>
<path d="M14 52 L24 49 L30 55 M38 53 L47 49 L52 51" stroke="#ff7a24" stroke-width="2.400" stroke-linecap="round" stroke-linejoin="round" fill="none"/>''',
	"stone": '''
<path d="M5 44 L12 23 L28 10 L46 14 L58 33 L55 50 L40 57 L14 54Z" fill="#8f88ab"/>
<path d="M12 23 L28 10 L46 14 L36 25 L19 29Z" fill="#d5d0e6"/>
<path d="M46 14 L58 33 L44 40 L36 25Z" fill="#a9a2c4"/>
<path d="M19 29 L36 25 L44 40 L30 48 L15 43Z" fill="#b8b1d0"/>
<path d="M5 44 L12 23 L19 29 L15 43Z" fill="#a097bd"/>
<path d="M44 40 L58 33 L55 50 L40 57Z" fill="#6d6689"/>
<path d="M5 44 L15 43 L30 48 L44 40 L40 57 L14 54Z" fill="#7b7499"/>
<path d="M19 29 L36 25 L44 40" stroke="#efecf8" stroke-width="1.500" fill="none" opacity="0.6" stroke-linejoin="round"/>''',
	"crystal": '''
<path d="M8 38 L15 27 L24 36 L27 55 L17 57Z" fill="#23a7bd"/><path d="M8 38 L15 27 L18 41 L17 57Z" fill="#7deff0"/>
<path d="M56 34 L50 24 L40 34 L37 55 L47 57Z" fill="#1c8fae"/><path d="M50 24 L40 34 L37 55 L46 40Z" fill="#54d6e2"/>
<path d="M32 4 L44 19 L41 57 L23 57 L20 19Z" fill="#35c3d3"/>
<path d="M32 4 L20 19 L28 23Z" fill="#d9fffb"/><path d="M32 4 L44 19 L28 23Z" fill="#8df5f0"/>
<path d="M20 19 L28 23 L30 57 L23 57Z" fill="#9df8f3"/><path d="M28 23 L44 19 L41 57 L30 57Z" fill="#3fcddb"/>
<path d="M37 22 L44 19 L41 57 L36 57Z" fill="#2199b8"/>
<path d="M28 23 L30 57" stroke="#f0fffd" stroke-width="1.600" opacity="0.8"/>''',
}
const ORB_ART := '''
<path d="M32 5 L55 18 V46 L32 59 L9 46 V18Z" fill="DARK"/>
<path d="M32 5 L55 18 L32 31 L9 18Z" fill="LIGHT"/><path d="M9 18 L32 31 V59 L9 46Z" fill="MID"/>
<path d="M32 31 L55 18 V46 L32 59Z" fill="DARK"/>
<path d="M20 35 L26 38.500 V46 L20 42.500Z" fill="DEEP" opacity="0.600"/><path d="M38 38.500 L44 35 V42.500 L38 46Z" fill="LIGHT" opacity="0.600"/>
<path d="M9 18 L32 31 L55 18" stroke="#ffffff" stroke-width="1.500" fill="none" opacity="0.500"/>'''
