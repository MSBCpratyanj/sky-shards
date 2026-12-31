extends CanvasLayer
## What is seen while a home is made: a view of the islands, the name of the home, its last picture and a tip. main.gd shows
## it for two frames before the work begins, as nothing is drawn meanwhile, and it fades when the first pictures of the
## world are there. Tests and pictures start without it.

const Style = preload("res://scripts/ui/hud_style.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Homes = preload("res://scripts/saves/homes.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Tips = preload("res://scripts/progress/tips.gd")
const Controls = preload("res://scripts/core/controls.gd")

const VIEWS: Array[String] = ["home", "sky", "friends", "house", "far", "dunes", "frost", "bones", "mushroom", "coral", "blossom"]
const SETTLE := 3 ## frames of the world that are drawn under it first

static var forced := false ## tests turn it on
static var _last := "" # tip of the time before

var _all: Control


static func wanted() -> bool:
	return forced or Controls.may_capture()


func _init() -> void:
	name = "Loading"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_all = Control.new()
	_all.theme = Style.theme()
	_all.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_all)
	_all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := TextureRect.new()
	back.texture = load("res://assets/pictures/%s.jpg" % VIEWS.pick_random())
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fill(back)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	fade.colors = PackedColorArray([Color(0.03, 0.05, 0.12, 0.05), Color(0.03, 0.05, 0.12, 0.16), Color(0.03, 0.05, 0.12, 0.96)])
	var shade := GradientTexture2D.new()
	shade.gradient = fade
	shade.width = 4
	shade.height = 128
	shade.fill_from = Vector2.ZERO
	shade.fill_to = Vector2.DOWN
	var dark := TextureRect.new()
	dark.texture = shade
	dark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill(dark)

	var home := Homes.last(Save.folder)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 26)
	line.alignment = BoxContainer.ALIGNMENT_BEGIN
	_all.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_left = 56
	line.offset_right = -56
	line.offset_bottom = -52
	line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var picture := Homes.picture(Save.folder, home)
	if picture != null and not picture.is_empty():
		line.add_child(_framed(ImageTexture.create_from_image(picture)))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 6)
	texts.alignment = BoxContainer.ALIGNMENT_END
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(texts)
	texts.add_child(Style.label("SKY SHARDS", 15, Style.ACCENT, 700))
	texts.add_child(Style.outline(Style.label(String(Homes.about(Save.folder, home)["name"]), 44, Style.TEXT, 700), 4))
	texts.add_child(Style.label("The islands gather ...", Style.BODY, Style.MUTED))
	var tip := pick()
	if not tip.is_empty():
		var space := Control.new()
		space.custom_minimum_size.y = 8
		texts.add_child(space)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 2)
		words.add_child(Style.label(Tips.words(tip["title"]), 16, Style.ACCENT, 700))
		words.add_child(Style.words(Tips.words(tip["text"]), 16, Style.TEXT, 560))
		var card := Style.card(words, Vector2(16, 11), Color(Style.INK, 0.72))
		card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		texts.add_child(card)


func _fill(node: Control) -> void:
	_all.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _framed(texture: Texture2D) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.flat(Style.INK_SOLID, 10, Color(Style.ACCENT, 0.7), Vector2(5, 5)))
	frame.size_flags_vertical = Control.SIZE_SHRINK_END
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.custom_minimum_size = Vector2(272, 153)
	frame.add_child(rect)
	return frame


## Any tip that says something without its moment; not the one of the time before.
static func pick() -> Dictionary:
	var list: Array = Tips.load_file()["tips"].filter(func(tip: Dictionary) -> bool: return tip.get("anytime", false) and tip["id"] != _last)
	if list.is_empty():
		return {}
	var tip: Dictionary = list.pick_random()
	_last = tip["id"]
	return tip


## The world is made: away with it, once something has been drawn.
func finish() -> void:
	for i in SETTLE:
		await get_tree().process_frame
	var tween := create_tween()
	tween.tween_property(_all, "modulate:a", 0.0, 0.45)
	tween.tween_callback(queue_free)
