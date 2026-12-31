extends Control
## The living creature on its page: its own small 3D view, turned with the mouse. The view only exists between show_record()
## and clear(); the model comes from the ones that creatures.gd keeps for later, so opening the page makes nothing new twice.

const Style = preload("res://scripts/ui/hud_style.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Rig = preload("res://scripts/creatures/rig.gd")
const Egg = preload("res://scripts/creatures/egg.gd")
const Props = preload("res://scripts/world/world_props.gd")

const VIEW := 26.0 ## degrees
const START := 0.7 ## how far it is turned at first, so that one sees face and side
const MOST_PIXELS := 1100.0

static var _grown := []

var view: SubViewport ## null while no page is open

var _creatures: Node3D
var _picture: TextureRect
var _camera: Camera3D
var _turntable: Node3D
var _ground: Node3D
var _under: Node3D # the lower part of the ground
var _rig: Rig
var _uid := ""
var _creature: Node3D # the same one in the world, or null while it is away
var _box := AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
var _yaw := START
var _pitch := 0.16
var _zoom := 1.0
var _spin := 0.0
var _dragging := false
var _look := Vector2.ZERO


func setup(creatures: Node3D) -> void:
	_creatures = creatures


func _ready() -> void:
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_DRAG
	tooltip_text = "Drag to turn it, use the wheel to come closer"
	var back := TextureRect.new()
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.texture = _glow(Color(0.30, 0.50, 0.68, 0.75), Color(0.14, 0.22, 0.38, 0.0))
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var rays := Rays.new()
	add_child(rays)
	rays.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_picture = TextureRect.new()
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_fit)
	set_process(false)


## Light that falls down on it from above.
class Rays extends Control:
	const BEAMS := [[0.30, 0.10, 0.34, 0.10], [0.44, 0.05, 0.20, 0.09], [0.52, 0.10, 0.40, 0.13], [0.66, 0.06, 0.24, 0.08], [0.74, 0.05, 0.16, 0.06]] ## middle, width at the top and at the bottom, strength

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		for beam: Array in BEAMS:
			var top := size.x * float(beam[0])
			var low := lerpf(size.x * 0.5, top, 1.5)
			var bright := Color(0.62, 0.86, 1.0, beam[3])
			var gone := Color(bright, 0.0)
			for side: float in [-0.5, 0.5]: # brightest along its middle
				draw_polygon(PackedVector2Array([Vector2(top, 0), Vector2(top + size.x * float(beam[1]) * side, 0), Vector2(low + size.x * float(beam[2]) * side, size.y * 0.92), Vector2(low, size.y * 0.92)]),
						PackedColorArray([bright, gone, gone, gone]))


## A soft round spot.
static func _glow(from: Color, to: Color) -> GradientTexture2D:
	var colors := Gradient.new()
	colors.set_color(0, from)
	colors.set_color(1, to)
	var texture := GradientTexture2D.new()
	texture.gradient = colors
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture


## Shows a friend as it looks now. `creature` is its body in the world, or null.
func show_record(r: Record, creature: Node3D = null) -> void:
	_creature = creature
	if view == null:
		_build()
	if r.uid != _uid or _rig == null:
		_give_back()
		_uid = r.uid
		_rig = _creatures.take_rig(r.species)
		_turntable.add_child(_rig)
		_rig.fade(0.0)
		var hovers: bool = r.info.get("hover", false)
		for key: String in ["flight", "glide", "tilt", "speed", "turning", "buried", "climb", "kneel", "sleep", "eat", "dazed", "dying", "falling", "joy", "alert"]:
			_rig.set(key, Vector2.ZERO if key == "tilt" else (Vector3.ZERO if key == "speed" else (float(hovers) if key == "flight" else 0.0)))
		_yaw = START
		_pitch = 0.16
		_zoom = 1.0
		_spin = 0.0
		_box = _rig.bounds()
	var shift: Vector3 = Record.MUTATIONS[r.mutation].get("shift", Vector3(0, 1, 1))
	_rig.set_look(r.hue + shift.x, shift.y, r.shade * shift.z)
	_rig.set_aura(Egg.LIGHTS.get(r.mutation, Color.BLACK))
	_rig.dress(r.saddle, r.worn)
	_rig.set_rank(r.rank)
	_rig.visible = true
	_rig.growth = r.growth
	_rig.glow = 1.0 + 0.2 * r.rank
	_rig.scale = Vector3.ONE * lerpf(0.55, 1.0, r.scale() / maxf(r.size, 0.1)) # a young one looks small, but not lost
	_place()
	set_process(true)


## Gives the model back and takes the view away.
func clear() -> void:
	set_process(false)
	_give_back()
	_creature = null
	if view:
		_picture.texture = null
		view.queue_free()
		view = null


func _exit_tree() -> void:
	if is_queued_for_deletion() or _creatures == null or _creatures.is_queued_for_deletion():
		return
	clear()


func _give_back() -> void:
	if _rig:
		_turntable.remove_child(_rig)
		_creatures.keep_rig(_rig)
		_rig = null
	_uid = ""


func _build() -> void:
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.positional_shadow_atlas_size = 0
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0, 0, 0, 0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("efe9ff")
	world.environment.ambient_light_energy = 0.55
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.tonemap_white = 3.0
	view.add_child(world)
	for light: Array in [[Vector3(-40, 28, 0), "fff0d8", 2.0], [Vector3(-18, 205, 0), "7fd8ff", 1.1]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_color = Color(light[1])
		sun.light_energy = light[2]
		view.add_child(sun)
	_turntable = Node3D.new()
	view.add_child(_turntable)
	_ground = _islet()
	_turntable.add_child(_ground)
	_camera = Camera3D.new()
	_camera.fov = VIEW
	_camera.far = 80.0
	view.add_child(_camera)
	_camera.make_current()
	_picture.texture = view.get_texture()
	_fit()


## A little piece of land to stand on, one metre in radius.
func _islet() -> Node3D:
	var land := Node3D.new()
	_under = Node3D.new()
	_under.position.y = -0.07
	land.add_child(_under)
	for layer: Array in [[1.0, 0.97, 0.07, 0.0, "447f3e"], [0.97, 0.80, 0.10, -0.07, "8a6a58"], [0.80, 0.30, 0.22, -0.17, "6d6689"]]:
		var disc := CylinderMesh.new()
		disc.top_radius = layer[0]
		disc.bottom_radius = layer[1]
		disc.height = layer[2]
		disc.radial_segments = 40
		disc.rings = 1
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(layer[4])
		look.roughness = 1.0
		disc.material = look
		var node := MeshInstance3D.new()
		node.mesh = disc
		node.position.y = float(layer[3]) - float(layer[2]) * 0.5
		if layer[3] < 0.0:
			node.position.y += 0.07
			_under.add_child(node)
		else:
			land.add_child(node)
	var shade := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.9, 1.9)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_texture = _glow(Color(0.02, 0.05, 0.08, 1.0), Color(0.02, 0.05, 0.08, 0.0))
	quad.material = dark
	shade.mesh = quad
	shade.position.y = 0.012
	land.add_child(shade)
	for grown: Array in _plants():
		var plant := MeshInstance3D.new()
		plant.mesh = grown[0]
		plant.scale = Vector3.ONE * float(grown[3])
		plant.position = Vector3(sin(grown[1]), 0.0, cos(grown[1])) * float(grown[2])
		land.add_child(plant)
	return land


## What grows on it: [mesh, angle, distance, size]. Made once.
static func _plants() -> Array:
	if _grown.is_empty():
		var pink := Props.flower(Color("ffb3d1"), Color("ffe08a"), 6, 0.10)
		var light := Props.flower(Color("fff3c4"), Color("ff9e42"), 6, 0.10)
		var stone := Props.crystals(0.16, Color("5fe3e6"), 3, false)
		_grown = [[stone, 0.6, 0.80, 1.0], [stone, 0.85, 0.88, 0.6], [stone, 3.9, 0.86, 0.7], [pink, 2.3, 0.84, 0.34], [pink, 2.45, 0.90, 0.26], [light, 2.15, 0.90, 0.28], [light, 4.9, 0.86, 0.34], [pink, 5.1, 0.90, 0.28], [pink, 1.3, 0.90, 0.3]]
	return _grown


## The view has as many pixels as it covers on the screen.
func _fit() -> void:
	if view == null or size.x < 2.0 or size.y < 2.0:
		return
	var points := size * get_viewport().get_screen_transform().get_scale() * get_global_transform().get_scale()
	points *= minf(1.0, MOST_PIXELS / maxf(points.x, points.y))
	view.size = Vector2i(points.round())
	_place()


## So that all of it is in the picture however it is turned.
func _place() -> void:
	if _camera == null or _rig == null or view == null or size.x < 2.0 or size.y < 2.0:
		return
	var large: float = _rig.scale.x
	var round_it := Vector2(maxf(absf(_box.position.x), absf(_box.end.x)), maxf(absf(_box.position.z), absf(_box.end.z))).length() * large
	var tall := _box.end.y * large # from the ground on: some hover, some stand in it
	var wide := maxf(round_it * 0.86, 0.5)
	_ground.scale = Vector3.ONE * wide
	_under.scale.y = clampf((-_box.position.y * large / wide - 0.07) / 0.26, 1.0, 4.0) # hides what is in the ground
	_ground.position.y = -0.01
	var deeper := (_under.scale.y - 1.0) * wide * 0.13
	var half := tan(deg_to_rad(VIEW * 0.5))
	var aspect := size.x / maxf(size.y, 1.0)
	var away := maxf((tall * 0.5 + round_it * 0.24 + deeper) / half, round_it * 0.92 / (half * aspect)) + round_it * 0.35
	away = away * 1.04 * _zoom
	var at := Vector3(0, tall * 0.47 - deeper, 0)
	var way := Vector3(0, sin(_pitch), -cos(_pitch))
	_camera.near = maxf(away * 0.05, 0.05)
	_camera.look_at_from_position(at + way * away, at)


func _process(delta: float) -> void:
	if _rig == null or not is_visible_in_tree():
		return
	if not _dragging:
		_yaw += _spin * delta
		_spin = lerpf(_spin, 0.0, 1.0 - exp(-4.0 * delta))
	_turntable.rotation.y = _yaw
	var asleep := false
	var glad := false
	var eats := false
	if is_instance_valid(_creature):
		asleep = _creature.asleep()
		glad = _creature.glad > 0.0
		eats = _creature.eating()
	_rig.sleep = move_toward(_rig.sleep, float(asleep), delta * 1.3)
	_rig.joy = move_toward(_rig.joy, float(glad), delta * 5.0)
	_rig.eat = move_toward(_rig.eat, float(eats), delta * 3.0)
	# It follows the mouse with its eyes, as far as it can turn its head.
	var to := (get_local_mouse_position() - size * 0.5) / maxf(size.x, 1.0)
	var goal := Vector2.ZERO
	var turn := wrapf(atan(-to.x * 2.0) - _yaw, -PI, PI)
	if absf(turn) < 1.7 and not asleep and Rect2(Vector2.ZERO, size).grow(160.0).has_point(get_local_mouse_position()):
		goal = Vector2(clampf(turn, -0.7, 0.7), clampf(-to.y, -0.3, 0.3))
	_look = _look.lerp(goal, 1.0 - exp(-5.0 * delta))
	_rig.look = _look
	_rig.animate(delta, 2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if _dragging:
				_spin = 0.0
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom = clampf(_zoom * (0.92 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.087), 0.55, 1.25)
			_place()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_yaw += event.relative.x * 0.011
		_spin = clampf(event.velocity.x * 0.011, -6.0, 6.0)
		_pitch = clampf(_pitch + event.relative.y * 0.005, -0.05, 0.75)
		_place()
		accept_event()
