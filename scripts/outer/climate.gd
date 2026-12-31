extends Node3D
## The air of the isles: each has a climate (`climate` in its file) that colours light and fog, fills the air with sand,
## snow, ash, spores or petals, and in four cases does something to the player that has a cure. Everything fades in at the
## shore. The numbers are in `climates` of data/outer.json; how strong the rules are is `climate` in data/modes.json.
##
## What floats is one mesh that shaders/outer/climate_air.gdshader keeps around the camera, like the rain of the sky.

const Gfx = preload("res://scripts/core/gfx.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Style = preload("res://scripts/ui/hud_style.gd")

const COUNT := 2200 ## pieces in the air, less with a lower setting
const BOX := Vector3(24, 12, 24)
const FADE := 70.0 ## metres around the shore over which it comes and goes
const NEAR := 7.0 ## metres to a fire or fountain that helps
const LOOK := 0.5 ## seconds between two looks at how the player is
const ART := {
	"climate_heat": '<circle cx="32" cy="32" r="12" fill="#ffc45a" stroke="#7a3a10" stroke-width="3"/><path d="M32 4v9M32 51v9M4 32h9M51 32h9M12 12l7 7M45 45l7 7M52 12l-7 7M19 45l-7 7" stroke="#ff9d3c" stroke-width="5" stroke-linecap="round"/>',
	"climate_cold": '<path d="M32 5v54M8.5 18.5l47 27M55.5 18.5l-47 27" stroke="#a8e4ff" stroke-width="5" stroke-linecap="round"/><path d="M24 9l8 8 8-8M24 55l8-8 8 8M7 27l11-3-3-11M57 37l-11 3 3 11M57 27l-11-3 3-11M7 37l11 3-3 11" stroke="#e8f8ff" stroke-width="3.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
	"climate_ash": '<path d="M12 40Q4 38 6 29Q9 21 18 23Q20 11 33 12Q45 13 46 24Q58 23 58 33Q57 41 48 41Z" fill="#6d6470" stroke="#2b2530" stroke-width="3"/><circle cx="20" cy="51" r="3.5" fill="#ff8a45"/><circle cx="33" cy="55" r="3" fill="#b9aeb8"/><circle cx="45" cy="50" r="3.5" fill="#ffb060"/>',
	"climate_spores": '<circle cx="30" cy="30" r="13" fill="#9be86a" stroke="#28501c" stroke-width="3"/><circle cx="25" cy="26" r="3.5" fill="#e2ffc0"/><circle cx="50" cy="16" r="5" fill="#bff58a"/><circle cx="52" cy="42" r="6.5" fill="#9be86a"/><circle cx="14" cy="50" r="5" fill="#bff58a"/><circle cx="35" cy="54" r="3.5" fill="#dcffb4"/><circle cx="12" cy="14" r="3.5" fill="#dcffb4"/>',
	"blessing": '<path d="M32 6 L39 25 L58 32 L39 39 L32 58 L25 39 L6 32 L25 25Z" fill="#ffe08a" stroke="#8a5a14" stroke-width="3" stroke-linejoin="round"/><path d="M32 18 L36 28 L46 32 L36 36 L32 46 L28 36 L18 32 L28 28Z" fill="#fffbe6"/>',
}

var outer: Node3D
var main: Node
var here := "" ## the climate around the player, "" = none
var share := 0.0 ## how much of it, 0 to 1
var cured := "" ## what helps now, "" = nothing does

var _rules := {}
var _node: MeshInstance3D
var _look: ShaderMaterial
var _offset := Vector3.ZERO
var _wait := 0.0
var _worn := "" # the climate that the particles show
var _told := {}


func setup(system: Node3D) -> void:
	name = "Climate"
	outer = system
	main = system.main
	_rules = outer.rules.get("climates", {})
	Style.more_art.merge(ART)


func _ready() -> void:
	_look = ShaderMaterial.new()
	_look.shader = preload("res://shaders/outer/climate_air.gdshader")
	_look.set_shader_parameter("box", BOX)
	_node = MeshInstance3D.new()
	_node.mesh = _pieces()
	_node.material_override = _look
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_node.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0) # the shader puts it around the camera
	add_child(_node)
	_node.visible = false


static func _pieces() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var b := MeshBuilder.new()
	for i in COUNT:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf())
		var about := Vector2(float(i) / COUNT, rng.randf())
		var first := b.verts.size()
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			b.add(at, Vector3.UP, Color.WHITE, corner, about)
		b.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh


# --- Air and light ----------------------------------------------------------

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position
	var isle: Node3D = null
	var now := 0.0
	for one: Node3D in outer.isles():
		var local: Vector3 = one.to_local(at)
		var flat := Vector2(local.x, local.z)
		if flat.length() < one.radius + FADE * 2.0:
			now = smoothstep(FADE, -FADE * 0.4, flat.length() - one.rim(atan2(flat.y, flat.x))) * smoothstep(150.0, 70.0, local.y)
			isle = one
			break
	var kind: String = isle.info.get("climate", "") if isle and now > 0.001 else ""
	if not _rules.has(kind):
		kind = ""
		now = 0.0
	here = kind
	share = now
	var rule: Dictionary = _rules.get(kind, {})
	var closed: float = main.world.dark_at(at) if kind != "" else 0.0 # in a cave or a dungeon there is no weather
	_tint(rule, now * (1.0 - closed))
	_float(kind, rule, now * (1.0 - closed), delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK
		_feel(kind)


func _tint(rule: Dictionary, amount: float) -> void:
	var sky: Node3D = main.atmosphere
	if sky == null:
		return
	if amount <= 0.0:
		sky.air_share = 0.0
		return
	sky.air_share = amount
	sky.air_fog = float(rule.get("fog", 0.0))
	sky.air_color = Color(rule.get("air", "ffffff"))
	sky.air_light = Color(rule.get("light", "ffffff"))


func _float(kind: String, rule: Dictionary, amount: float, delta: float) -> void:
	var set_: Dictionary = rule.get("floats", {})
	var few: float = clampf(float(Gfx.instance.value("particles")), 0.0, 1.0) if Gfx.instance else 1.0
	if main.underwater and main.underwater.under:
		few = 0.0
	amount *= float(set_.get("amount", 0.0)) * few
	_node.visible = amount > 0.004
	if not _node.visible:
		return
	if _worn != kind:
		_worn = kind
		for key: String in ["size", "long", "sway", "glow", "shape", "spin"]:
			_look.set_shader_parameter(key, float(set_.get(key, { "size": 0.05, "long": 1.0 }.get(key, 0.0))))
		_look.set_shader_parameter("color", Color(set_.get("color", "ffffffff")))
		_look.set_shader_parameter("other", Color(set_.get("other", set_.get("color", "ffffffff"))))
	var speed: Array = set_.get("speed", [0.0, -0.4])
	var way: Vector2 = main.atmosphere.wind_way if main.atmosphere else Vector2(0.85, 0.53)
	var gust: float = 1.0 + 0.35 * (main.atmosphere.gust if main.atmosphere else 0.0)
	var move := Vector3(way.x * float(speed[0]) * gust, float(speed[1]), way.y * float(speed[0]) * gust)
	_offset = (_offset + move * delta).posmodv(BOX)
	_look.set_shader_parameter("offset", _offset)
	_look.set_shader_parameter("way", move.normalized() if move.length() > 0.01 else Vector3.DOWN)
	_look.set_shader_parameter("amount", amount)


# --- What it does to the player ---------------------------------------------

## The rule of the climate around the player, {} if there is none or it is switched off.
func rule_now() -> Dictionary:
	return _rules[here].get("rule", {}) if here != "" and share > 0.35 and Modes.number("climate") > 0.0 else {}


## What survival.gd multiplies one of its numbers with, 1 = nothing.
func factor(key: String) -> float:
	var rule := rule_now()
	if rule.is_empty() or cured != "" or rule["what"] != key:
		return 1.0
	var by: float = rule["by"]
	return 1.0 + (by - 1.0) * Modes.number("climate") if by >= 1.0 else maxf(by / Modes.number("climate"), 0.2) if Modes.number("climate") > 1.0 else by


## For the display: [icon, words, whether it does something now], or [].
func sign_now() -> Array:
	var rule := rule_now()
	if rule.is_empty():
		return []
	return ["climate_" + here, rule["name"] if cured == "" else cured, cured == ""]


func _feel(kind: String) -> void:
	var rule := rule_now()
	cured = _cure(rule.get("cure", {})) if not rule.is_empty() else ""
	if not rule.is_empty() and cured == "" and not _told.has(kind):
		_told[kind] = true # once in each visit to the game is enough
		main.building.message.emit(rule["about"])
	if main.survival and main.survival._display:
		main.survival._display.show_climate(sign_now())


## Whether a part stands close by that is as good as a fire or a lake: `eases` in data/parts.json.
func _built_near(kind: String) -> bool:
	for part: Node3D in main.building.placed_parts():
		if part.global_position.distance_to(main.player.global_position) < NEAR and main.building.definition(part.get_meta("part")).get("eases", "") == kind:
			return true
	return false


func _cure(cure: Dictionary) -> String:
	var player: Node3D = main.player
	if player.wears.has("no_" + here) and main.hook: # a charm from the workbench
		return main.building.item(main.hook.charms.giver("no_" + here))["name"]
	for effect: String in cure.get("effects", []):
		if float(main.survival.effects.get(effect, 0.0)) > 0.0:
			return String(main.survival.rules["effects"][effect]["name"])
	if cure.has("riding") and player.mount != null:
		return cure["riding"]
	if cure.has("water") and player.immersed > 0.15:
		return cure["water"]
	if cure.has("fire"):
		for fire: Node3D in main.survival.cooking.fires:
			if is_instance_valid(fire) and fire.global_position.distance_to(player.global_position) < NEAR:
				return cure["fire"]
	for kind: String in ["fire", "water"]:
		if cure.has(kind) and _built_near(kind):
			return cure[kind]
	if cure.has("night") and main.atmosphere and main.atmosphere.night_amount() > 0.5:
		return cure["night"]
	if cure.has("roof") and not main.sky.open_above(player.global_position + Vector3.UP * 1.9):
		return cure["roof"]
	if cure.has("shade") and main.atmosphere:
		var sun: Vector3 = main.atmosphere._sun.global_basis.z
		var from := player.global_position + Vector3.UP * 1.5
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + sun * 60.0, 1, [player.get_rid()])).is_empty():
			return cure["shade"]
	return ""
