extends HBoxContainer
## What meals do now, as small signs above the health bar with the time that is left. In the saddle, where the bar is not
## seen, a sign warns of hunger.

const Style = preload("res://scripts/ui/hud_style.gd")
const Widgets = preload("res://scripts/ui/hud_widgets.gd")

var _survival: Node3D
var _hud: Node
var _health: Control
var _chips := {} # effect -> { box, text }
var _shown := ""
var _climate: PanelContainer
var _climate_shown: Array = []


## The third bar.
class HungerBar extends Widgets.HealthBar:
	func _init() -> void:
		super()
		art = "hunger"
		color = Color("ffa94d")
		low = Color("ff7a4a")

	func set_hunger(now: float) -> void:
		if absf(now - value) > 0.05:
			value = now
			set_process(true)

	func beat() -> void:
		_beat = 1.0
		set_process(true)


func setup(survival: Node3D, hud: Node) -> void:
	_survival = survival
	_hud = hud
	_health = hud.get("_health")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	var kinds: Array = _survival.rules["effects"].keys()
	for kind: String in ["hunger"] + kinds:
		var box := PanelContainer.new()
		box.mouse_filter = MOUSE_FILTER_IGNORE
		var back := Style.panel(Style.INK, 10, Style.EDGE, Vector2(7, 3))
		back.shadow_size = 0
		box.add_theme_stylebox_override("panel", back)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 5)
		box.add_child(line)
		line.add_child(Style.picture(Style.resource_icon(kind), 18.0))
		var text := Style.label("", Style.SMALL, Style.TEXT, 700)
		line.add_child(text)
		box.visible = false
		add_child(box)
		_chips[kind] = { "box": box, "text": text }
	_chips["hunger"]["text"].text = "Hungry"
	_climate = _chip("climate_heat")


## A sign for the air of an isle, before the others: [icon, words, whether it does something], [] for none.
func show_climate(now: Array) -> void:
	if now == _climate_shown:
		return
	_climate_shown = now
	_climate.visible = not now.is_empty()
	if not now.is_empty():
		(_climate.get_child(0).get_child(0) as TextureRect).texture = Style.resource_icon(now[0])
		(_climate.get_child(0).get_child(1) as Label).text = now[1]
		(_climate.get_child(0).get_child(1) as Label).add_theme_color_override("font_color", Style.ACCENT.lightened(0.25) if now[2] else Style.MUTED)
		_climate.modulate.a = 1.0 if now[2] else 0.75
	size = Vector2.ZERO


func _chip(icon: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	var back := Style.panel(Style.INK, 10, Style.EDGE, Vector2(7, 3))
	back.shadow_size = 0
	box.add_theme_stylebox_override("panel", back)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 5)
	box.add_child(line)
	line.add_child(Style.picture(Style.resource_icon(icon), 18.0))
	line.add_child(Style.label("", Style.SMALL, Style.TEXT, 700))
	box.visible = false
	add_child(box)
	move_child(box, 0)
	return box


func refresh() -> void:
	var riding: bool = _survival.main.player.mount != null
	var now := "%s " % (riding and _survival.hungry())
	for kind: String in _survival.effects:
		now += "%s%d " % [kind, ceili(_survival.effects[kind])]
	if now != _shown:
		_shown = now
		_chips["hunger"]["box"].visible = riding and _survival.hungry()
		for kind: String in _survival.rules["effects"]:
			var left := ceili(float(_survival.effects.get(kind, 0.0)))
			_chips[kind]["box"].visible = left > 0
			_chips[kind]["text"].text = "%d:%02d" % [left / 60, left % 60]
		size = Vector2.ZERO
	_follow()


func place(_area: Vector2) -> void:
	_follow.call_deferred() # the bars are put in their places first


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	if _health == null:
		return
	var to := _health.position + Vector2(0, -34)
	if position != to:
		position = to
