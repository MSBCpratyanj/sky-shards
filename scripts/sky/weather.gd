extends Node3D
## Shows the weather that sky.gd names and changes slowly from one to the next. The numbers of each
## kind are in data/sky.json; now("cloud") is the present mixture. Rain, glitter and wind are three
## copies of one mesh whose shader keeps it around the camera: one draw call each, only while needed.
##
## Rain stops at roofs: a map of 24 x 24 metres around the camera has the height of the highest
## thing in every square metre, and a few rays per step keep it up to date.

signal struck(at: Vector3) ## a bolt came down here and no storm rod took it

const Gfx = preload("res://scripts/core/gfx.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Ruin = preload("res://scripts/ruins/ruin_props.gd")

const NUMBERS := { "cloud": 0.0, "fog": 0.0, "rain": 0.0, "wind": 0.0, "push": 0.0, "streaks": 0.0, "glitter": 0.0, "aurora": 0.0, "regrow": 1.0, "farm": 1.0, "visibility": 1.0, "storminess": 0.0 }
const QUADS := 2000
const CELLS := 24
const RAYS := 20 ## per step, while it rains
const RISE := 0.45 ## seconds that a flash takes to grow; never a hard flicker
const FALL := 1.3
const BOX := Vector3(26, 18, 26)

var strikes := 0 ## bolts that came down near the player, for tests

var _sky: Node3D
var _main: Node
var _from := NUMBERS.duplicate()
var _to := NUMBERS.duplicate()
var _shown := NUMBERS.duplicate()
var _mix := 1.0
var _id := "clear"
var _falls := {} # rain, glitter, streaks -> { node, look, offset }
var _roof := PackedFloat32Array()
var _roof_image: Image
var _roof_texture: ImageTexture
var _next_cell := 0
var _flash := -1.0 # seconds since it began, -1 = none
var _flash_wait := 9.0
var _bolt: MeshInstance3D
var _bolt_look: ShaderMaterial
var _bolts: Array[ArrayMesh] = []
var _strike_wait := 14.0
var _warning := -1.0
var _warned: MeshInstance3D
var _warn_look: ShaderMaterial
var _target := Vector3.ZERO
var _aurora: Node3D
var _aurora_look: ShaderMaterial
var _meteor: MeshInstance3D
var _meteor_look: ShaderMaterial
var _meteor_wait := 5.0
var _shards: Array[StaticBody3D] = []
var _shard_wait := 6.0
var _shower := [0, 0] # block of the calendar, crystals that fell in it
var _rng := RandomNumberGenerator.new()
var _warm := 8 # frames at the start in which everything is drawn once, so shaders are ready


func setup(sky: Node3D) -> void:
	_sky = sky
	_main = sky.main


func _ready() -> void:
	_rng.randomize()
	_roof.resize(CELLS * CELLS)
	_roof.fill(-1000.0)
	_roof_image = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _roof.to_byte_array())
	_roof_texture = ImageTexture.create_from_image(_roof_image)
	var mesh := _quads()
	_add_fall("rain", mesh, { "width": 0.022, "size": 0.95, "color": Color(0.72, 0.82, 1.0, 0.50), "other": Color(0.90, 0.95, 1.0, 0.36) })
	_add_fall("glitter", mesh, { "glitter": 1.0, "size": 0.46, "color": Color(0.30, 1.0, 0.95, 1.0), "other": Color(1.0, 0.55, 0.95, 1.0) })
	_add_fall("streaks", mesh, { "width": 0.045, "size": 5.0, "color": Color(1.0, 1.0, 1.0, 0.30), "other": Color(0.85, 1.0, 0.95, 0.20) })
	_build_bolt()
	_build_aurora()
	for i in int(_sky.rules["shower"]["most"]):
		_shards.append(_make_shard(i))


# --- What it is like now ------------------------------------------------------

func now(key: String) -> float:
	return _shown[key]


## Without the slow change, for loading and tests.
func snap() -> void:
	_aim()
	_mix = 1.0
	_shown = _to.duplicate()
	_tell_atmosphere()


func _aim() -> void:
	_id = _sky.weather_now()
	_from = _shown.duplicate()
	var rule: Dictionary = _sky.rules["weather"]["kinds"][_id]
	for key: String in NUMBERS:
		_to[key] = float(rule.get(key, NUMBERS[key]))


func push() -> Vector3:
	var strength: float = _shown["push"]
	if strength < 0.05:
		return Vector3.ZERO
	var way: Vector2 = _main.atmosphere.wind_way if _main.atmosphere else Vector2(0.85, 0.53)
	var gust: float = _main.atmosphere.gust if _main.atmosphere else 0.0
	return Vector3(way.x, 0.0, way.y) * strength * (0.75 + 0.35 * gust)


func _tell_atmosphere() -> void:
	if _main.atmosphere:
		_main.atmosphere.set_weather(_shown["cloud"], _shown["fog"], _shown["wind"])


func _process(delta: float) -> void:
	if _sky.weather_now() != _id:
		_aim()
		_mix = 0.0
	if _mix < 1.0:
		_mix = minf(_mix + delta / float(_sky.rules["weather"]["seconds"]), 1.0)
		var share := smoothstep(0.0, 1.0, _mix)
		for key: String in NUMBERS:
			_shown[key] = lerpf(_from[key], _to[key], share)
		_tell_atmosphere()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_warm -= 1
	var amount: float = clampf(float(Gfx.instance.value("particles")), 0.25, 1.0) if Gfx.instance else 1.0
	if _main.underwater and _main.underwater.under:
		amount = 0.0
	var wind := push()
	_let_fall("rain", _shown["rain"] * amount, Vector3(wind.x * 0.55, -15.0, wind.z * 0.55), delta)
	_let_fall("glitter", _shown["glitter"] * 0.62 * amount, Vector3(0.5, -1.5, 0.3), delta)
	var flying: bool = _main.player.flying or _main.player.gliding > 0.5
	var carried: float = clampf(_main.player.tailwind * 0.25, 0.0, 1.0) # more of them where the wind takes one along
	_let_fall("streaks", _shown["streaks"] * lerpf(0.12 if flying else 0.05, 0.34, carried) * maxf(amount, 0.5), wind * (3.0 + 2.0 * carried) if wind != Vector3.ZERO else Vector3(9, 0, 5), delta)
	_show_flash(delta, camera)
	_show_lights(delta, camera)


func _physics_process(delta: float) -> void:
	if _shown["rain"] > 0.02:
		_look_for_roofs()
	_storm(delta)
	_crystals(delta)


# --- Things that fall ---------------------------------------------------------

func _quads() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var b := MeshBuilder.new()
	for i in QUADS:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf())
		var about := Vector2(float(i) / QUADS, rng.randf())
		var first := b.verts.size()
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			b.add(at, Vector3.UP, Color.WHITE, corner, about)
		b.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh


func _add_fall(id: String, mesh: ArrayMesh, values: Dictionary) -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/sky/sky_rain.gdshader")
	look.set_shader_parameter("box", BOX)
	look.set_shader_parameter("roof", _roof_texture)
	for key: String in values:
		look.set_shader_parameter(key, values[key])
	var node := _far_mesh(mesh, look)
	node.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0) # the shader puts it around the camera
	add_child(node)
	_falls[id] = { "node": node, "look": look, "offset": Vector3.ZERO }


## A soft round light that faces the camera.
static func glow(size: float, color: Color) -> MeshInstance3D:
	var b := MeshBuilder.new()
	for corner: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
		b.add(Vector3(corner.x - 0.5, 0.5 - corner.y, 0) * size, Vector3.BACK, color, corner)
	b.indices.append_array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/effects/fx_glow.gdshader")
	look.set_shader_parameter("core", 0.0)
	return _far_mesh(mesh, look)


static func _far_mesh(mesh: Mesh, look: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return node


func _let_fall(id: String, amount: float, speed: Vector3, delta: float) -> void:
	var fall: Dictionary = _falls[id]
	var node: MeshInstance3D = fall["node"]
	node.visible = amount > 0.005 or _warm > 0
	if not node.visible:
		return
	fall["offset"] = (fall["offset"] + speed * delta).posmodv(BOX)
	var look: ShaderMaterial = fall["look"]
	look.set_shader_parameter("offset", fall["offset"])
	look.set_shader_parameter("way", speed.normalized())
	look.set_shader_parameter("amount", amount)


func _look_for_roofs() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var corner := Vector2i(floori(eye.x) - CELLS / 2, floori(eye.z) - CELLS / 2)
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.exclude = [_main.player.get_rid()]
	for i in RAYS:
		_next_cell = (_next_cell + 1) % (CELLS * CELLS)
		var cell := corner + Vector2i(_next_cell % CELLS, _next_cell / CELLS)
		ray.from = Vector3(cell.x + 0.5, eye.y + 14.0, cell.y + 0.5)
		ray.to = ray.from + Vector3.DOWN * 34.0
		var hit := space.intersect_ray(ray)
		_roof[posmod(cell.y, CELLS) * CELLS + posmod(cell.x, CELLS)] = hit["position"].y if not hit.is_empty() else -1000.0
	_roof_image.set_data(CELLS, CELLS, false, Image.FORMAT_RF, _roof.to_byte_array())
	_roof_texture.update(_roof_image)


# --- Thunder ------------------------------------------------------------------

func _build_bolt() -> void:
	for i in 3:
		_bolts.append(_bolt_mesh(i + 1))
	_bolt_look = ShaderMaterial.new()
	_bolt_look.shader = load("res://shaders/effects/fx_beam.gdshader")
	_bolt_look.set_shader_parameter("color", Color(0.72, 0.70, 1.0))
	_bolt = _far_mesh(_bolts[0], _bolt_look)
	_bolt.visible = false
	add_child(_bolt)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * float(_sky.rules["storm"]["reach"]) * 2.0
	_warn_look = ShaderMaterial.new()
	_warn_look.shader = load("res://shaders/effects/fx_area.gdshader")
	_warn_look.set_shader_parameter("color", Color(0.72, 0.66, 1.0))
	_warned = _far_mesh(plane, _warn_look)
	_warned.visible = false
	add_child(_warned)


## A jagged ribbon with two branches, one metre high; it is stretched to its length.
func _bolt_mesh(number: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 17
	var b := MeshBuilder.new()
	var trunk := PackedVector2Array()
	for i in 11:
		var t := i / 10.0
		trunk.append(Vector2(rng.randf_range(-0.08, 0.08) * sin(t * PI), t))
	_ribbon(b, trunk, 0.036)
	for start: int in [4, 7]:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var at := trunk[start]
		var branch := PackedVector2Array([at])
		for i in 4:
			at += Vector2(side * rng.randf_range(0.02, 0.06), -rng.randf_range(0.03, 0.08))
			branch.append(at)
		_ribbon(b, branch, 0.017)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh


static func _ribbon(b: MeshBuilder, line: PackedVector2Array, width: float) -> void:
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal() * width
		b.add(Vector3(line[i].x - way.x, line[i].y - way.y, 0), Vector3.BACK, Color.WHITE, Vector2(0, 0))
		b.add(Vector3(line[i].x + way.x, line[i].y + way.y, 0), Vector3.BACK, Color.WHITE, Vector2(0, 1))
		if i > 0:
			_strip(b)


## Two triangles between the last two pairs of points.
static func _strip(b: MeshBuilder) -> void:
	var n := b.verts.size()
	b.indices.append_array([n - 4, n - 3, n - 2, n - 3, n - 1, n - 2])


## A soft light in the clouds and a bolt that comes down to `foot`.
func light_up(foot: Vector3, height: float, width := 1.0) -> void:
	_flash = 0.0
	var pause: Array = _sky.rules["storm"]["flash_every"]
	_flash_wait = _rng.randf_range(pause[0], pause[1])
	_bolt.mesh = _bolts[_rng.randi() % _bolts.size()]
	_bolt.global_position = foot
	_bolt.scale = Vector3(height * width, height, 1.0)
	_bolt.visible = true


func _show_flash(delta: float, camera: Camera3D) -> void:
	if _id == "storm" and _shown["storminess"] > 0.7:
		_flash_wait -= delta
		if _flash_wait <= 0.0: # far away, behind the clouds
			var turn := _rng.randf() * TAU
			light_up(camera.global_position + Vector3(cos(turn) * 230.0, -45.0, sin(turn) * 230.0), 150.0, 0.8)
	if _flash < 0.0:
		return
	_flash += delta
	var light := smoothstep(0.0, RISE, _flash) * (1.0 - smoothstep(RISE, RISE + FALL, _flash))
	if _main.atmosphere:
		_main.atmosphere.flash = light * lerpf(0.35, 1.0, _main.atmosphere.night_amount())
	_bolt.visible = _flash < RISE + 0.6
	_bolt_look.set_shader_parameter("strength", smoothstep(0.05, 0.3, _flash) * (1.0 - smoothstep(RISE, RISE + 0.6, _flash)))
	var way := camera.global_position - _bolt.global_position
	_bolt.rotation = Vector3(0, atan2(way.x, way.z), 0)
	if _flash > RISE + FALL:
		_flash = -1.0
		_bolt.visible = false
		if _main.atmosphere:
			_main.atmosphere.flash = 0.0


## Now and then a bolt comes down near a player who stands in the open. It shows two seconds before where.
func _storm(delta: float) -> void:
	if _warning >= 0.0:
		_warning += delta
		var length: float = _sky.rules["storm"]["warning"]
		_warn_look.set_shader_parameter("fill", clampf(_warning / length, 0.02, 1.0))
		_warn_look.set_shader_parameter("strength", smoothstep(0.0, 0.3, _warning))
		if _warning >= length:
			_warning = -1.0
			_warned.visible = false
			_strike()
		return
	if _id != "storm" or _shown["storminess"] < 0.8:
		_strike_wait = maxf(_strike_wait, 8.0)
		return
	_strike_wait -= delta
	if _strike_wait <= 0.0 and not threaten():
		_strike_wait = 3.0


## Chooses a place for a bolt. Returns false when the player is safe: under a roof, in the air.
func threaten() -> bool:
	var player: CharacterBody3D = _main.player
	if not player.is_on_floor() or not _sky.open_above(player.global_position + Vector3.UP * 2.0):
		return false
	var near: Array = _sky.rules["storm"]["near"]
	var hit := _ground(player.global_position + Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(near[0], near[1]))
	if hit.is_empty() or hit["normal"].y < 0.7 or hit["collider"].has_meta("part"):
		return false # not onto a building
	_target = hit["position"]
	_warning = 0.0
	_warned.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, hit["normal"])), _target + Vector3.UP * 0.15)
	_warned.visible = true
	var pause: Array = _sky.rules["storm"]["bolt_every"]
	_strike_wait = _rng.randf_range(pause[0], pause[1])
	return true


func _strike() -> void:
	strikes += 1
	var rule: Dictionary = _sky.rules["storm"]
	var rod: Node3D = _main.energy.rod_near(_target, float(rule["rod_reach"])) if _main.energy else null
	if rod != null:
		light_up(rod.global_position + Vector3.UP * 3.0, 60.0, 0.6)
		_main.energy.strike(rod)
		return
	light_up(_target, 60.0, 0.6)
	struck.emit(_target)
	if _main.effects:
		_main.effects.gather(_target + Vector3.UP * 0.2, "crystal")
	var gap: float = _main.player.global_position.distance_to(_target)
	_main.player.shake(0.35 * clampf(1.0 - gap / 12.0, 0.0, 1.0))
	if gap < float(rule["reach"]):
		_main.player.take_damage(float(rule["damage"]) * (1.0 - 0.5 * gap / float(rule["reach"])), _target)


func _ground(at: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 25.0, at + Vector3.DOWN * 12.0, 1, [_main.player.get_rid()]))


# --- Sky lights ----------------------------------------------------------------

func _build_aurora() -> void:
	_aurora = Node3D.new()
	add_child(_aurora)
	_aurora_look = ShaderMaterial.new()
	_aurora_look.shader = load("res://shaders/sky/sky_aurora.gdshader")
	const PARTS := 48
	for band in 3:
		var b := MeshBuilder.new()
		for i in PARTS + 1:
			var t := float(i) / PARTS
			var turn := lerpf(-0.95, 0.95, t) + band * 1.9 + 0.5
			var out := Vector3(cos(turn), 0, sin(turn))
			for up: float in [0.0, 1.0]:
				b.add(out * (470.0 + band * 40.0) + Vector3.UP * (120.0 + band * 25.0 + up * 210.0), -out, Color.WHITE, Vector2(t, up), Vector2(band * 2.7, 0))
			if i > 0:
				_strip(b)
		var mesh := ArrayMesh.new()
		b.add_raw(mesh, null)
		var node := _far_mesh(mesh, _aurora_look)
		node.extra_cull_margin = 60.0
		_aurora.add_child(node)
	var tail := QuadMesh.new()
	tail.size = Vector2(46.0, 2.2)
	_meteor_look = ShaderMaterial.new()
	_meteor_look.shader = load("res://shaders/effects/fx_beam.gdshader")
	_meteor_look.set_shader_parameter("color", Color(0.75, 0.9, 1.0))
	_meteor = _far_mesh(tail, _meteor_look)
	_meteor.visible = false
	_aurora.add_child(_meteor)


func _show_lights(delta: float, camera: Camera3D) -> void:
	var strength: float = _shown["aurora"] * (_main.atmosphere.night_amount() if _main.atmosphere else 0.0)
	_aurora.visible = strength > 0.01 or _warm > 0
	if not _aurora.visible:
		return
	_aurora.global_position = camera.global_position * Vector3(1, 0.5, 1)
	_aurora_look.set_shader_parameter("strength", strength * 0.62)
	_meteor_wait -= delta
	if _meteor_wait <= 0.0 and strength > 0.3:
		_meteor_wait = _rng.randf_range(3.5, 9.0)
		_shoot()


## A meteor crosses the sky.
func _shoot() -> void:
	var turn := _rng.randf() * TAU
	var out := Vector3(cos(turn), 0, sin(turn))
	var from := out * 400.0 + Vector3.UP * _rng.randf_range(200.0, 300.0)
	var way := (out.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0) + Vector3.DOWN * _rng.randf_range(0.25, 0.6)).normalized()
	_meteor.basis = Basis(way, (-out).cross(way), -out)
	_meteor.visible = true
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		_meteor.position = from + way * 190.0 * t
		_meteor_look.set_shader_parameter("strength", sin(t * PI) * 0.9), 0.0, 1.0, 1.3)
	tween.tween_callback(_meteor.hide)


# --- Crystal shower -------------------------------------------------------------

func _make_shard(number: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "SkyCrystal%d" % number
	body.collision_layer = 0
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.3
	shape.position.y = 0.3
	body.add_child(shape)
	var gem := MeshInstance3D.new()
	gem.mesh = Ruin.gem(0.34, 0.12, Color(0.45, 1.0, 0.95) if number % 2 == 0 else Color(1.0, 0.55, 0.95))
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gem.rotation.z = 0.25
	for part: MeshInstance3D in [gem, glow(1.3, Color(0.45, 0.95, 0.95, 0.8) if number % 2 == 0 else Color(1.0, 0.55, 0.95, 0.8))]:
		part.position.y = 0.42
		part.visibility_range_end = 80.0
		body.add_child(part)
	body.visible = false
	body.set_meta("amount_here", 0)
	_main.building.make_usable(body, _shard_text.bind(body), take_shard.bind(body))
	add_child(body)
	return body


func _shard_text(body: Node3D) -> String:
	return "Pick up the sky crystal" if body.get_meta("amount_here") > 0 else ""


func take_shard(body: Node3D) -> void:
	var amount: int = body.get_meta("amount_here")
	if amount <= 0:
		return
	_main.progress.give("crystal", amount)
	_main.progress.note("gathered crystal", amount)
	_main.progress.note("gathered any", amount)
	if _main.effects:
		_main.effects.gather(body.global_position + Vector3.UP * 0.4, "crystal")
	_put_away(body)


func _put_away(body: Node3D) -> void:
	body.set_meta("amount_here", 0)
	body.visible = false
	body.collision_layer = 0


func _crystals(delta: float) -> void:
	for body in _shards:
		if body.get_meta("amount_here") > 0 and _sky.day > float(body.get_meta("until")):
			_put_away(body)
	if _id != "crystal" or _shown["glitter"] < 0.6:
		return
	var block: int = _sky.calendar.block_of(_sky.day)
	if _shower[0] != block:
		_shower = [block, 0]
	_shard_wait -= delta
	if _shard_wait > 0.0 or _shower[1] >= _shards.size():
		return
	var pause: Array = _sky.rules["shower"]["every"]
	_shard_wait = _rng.randf_range(pause[0], pause[1])
	drop_shard()


## One falls near the player, onto the same island.
func drop_shard() -> StaticBody3D:
	var free := _shards.filter(func(b: Node3D) -> bool: return b.get_meta("amount_here") == 0)
	if free.is_empty():
		return null
	var place: String = _main.discovery.here
	var island: Node3D = _main.discovery.island(place if place != "" else "home")
	var near: Array = _sky.rules["shower"]["near"]
	for attempt in 8:
		var at: Vector3 = _sky.spot_near(island, _main.player.global_position, float(near[0]), float(near[1]), _rng)
		var hit := _ground(at) if at.is_finite() else {}
		if hit.is_empty() or hit["position"].distance_to(at) > 0.8: # a roof or a tree is above
			continue
		var body: StaticBody3D = free[0]
		body.reparent(island if island != _main.world else self, false)
		body.global_position = at
		var most: Array = _sky.rules["shower"]["crystal"]
		body.set_meta("amount_here", _rng.randi_range(int(most[0]), int(most[1])))
		body.set_meta("until", _sky.day + 0.4)
		body.visible = true
		body.collision_layer = 1
		_shower[1] += 1
		for part in body.get_children():
			if part is MeshInstance3D:
				part.create_tween().tween_property(part, "position:y", 0.42, 1.8).from(32.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		return body
	return null


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "shower": _shower }


func load_data(data: Dictionary) -> void:
	var shower := Save.list(data.get("shower"))
	if shower.size() == 2:
		_shower = [int(Save.number(shower[0], 0)), clampi(int(Save.number(shower[1], 0)), 0, 99)]
	for body in _shards:
		_put_away(body)
