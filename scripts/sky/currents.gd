extends Node3D
## Rivers of air. Each route leaves the shore of home, turns in front of the place where an island drifts and comes
## back. It runs above the hills and trees of every island that could dock beside it, so it does not matter where the
## islands are now. Rings mark the way, updrafts carry gliders up to the first ring.
##
## Whoever flies or glides asks flow() how the air moves. Passing the first ring starts a race
## against the time in data/sky.json. One route is hidden until somebody comes near it.

const Save = preload("res://scripts/saves/save_game.gd")
const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const START := 19.0 ## height of the first and the last ring over the ground there, above any tree
const ABOVE := 21.0 ## metres over the shore of an island
const TALL := 29.0 ## metres over the hills of an island: giant trees and stone needles stand there
const STEP := 42.0 ## metres between the points of a route
const SIDE := 0.28 ## the way out and the way back leave home this far from the direction of the island
const TURN := 16.0 ## radius of the turn before the island
const FIND := 24.0

var routes: Array[Dictionary] = [] ## { id, name, curve, length, rings: [Transform3D], bounds, hidden, time, ... }
var updrafts: Array[Dictionary] = [] ## { foot: Vector3, top }
var best := {} ## route -> seconds
var run := {} ## the way through the rings that is going on: { route, next, timed, left, total }

var _sky: Node3D
var _main: Node
var _rule: Dictionary
var _open := false
var _wait := 0.0
var _before := Vector3.INF
var _passed := {} # "route ring" -> time
var _clock := 0.0
var _down := 0.0 # seconds on the ground
var _ring: ArrayMesh
var _homes: Array[Array] = [] # [island, where it would lie] for all places where islands dock


func setup(sky: Node3D) -> void:
	_sky = sky
	_main = sky.main
	_rule = sky.rules["currents"]


func _ready() -> void:
	_ring = _ring_mesh(float(_rule["ring"]))
	if _main.anchor:
		for island: Node3D in _main.world.sky_islands:
			if island.outer:
				continue
			for berth: float in _main.world.berths():
				_homes.append([island, _main.anchor.dock_place(island, berth)])
	for info: Dictionary in _rule["routes"]:
		_add_route(info)
	for info: Dictionary in _rule["updrafts"]:
		var island := _drift(info["at"])
		var side := Vector3(-island["way"].z, 0, island["way"].x)
		var foot: Vector3 = island["at"] - side * (float(island["radius"]) + 2.0)
		_add_updraft(Vector3(foot.x, island["at"].y - 8.0, foot.z), float(info["top"]), Color.html("c0a5ff"))
	var rng := RandomNumberGenerator.new() # always the same places on the hills of home
	rng.seed = 5
	for i in int(_rule["inland"]["count"]):
		var turn := TAU * i / float(_rule["inland"]["count"]) + 0.5
		var far: float = _main.world.home_rim(turn) * float(_rule["inland"]["share"])
		var at := Vector3.ZERO
		for attempt in 40: # no tree may stand in it
			at = _main.world.land.open_spot(rng, 0.0, 14.0 + attempt * 0.5, Vector2.from_angle(turn) * far)
			if _main.world.land.field.room(Vector2(at.x, at.z)) > float(_rule["updraft_radius"]) + 1.0:
				break
		_add_updraft(at - Vector3.UP, at.y + float(_rule["inland"]["height"]), Color.html("9df2ff"))
	_show()


# --- Where they run -----------------------------------------------------------

## Where an island drifts when nobody has pulled it, and the direction from home.
func _drift(id: String) -> Dictionary:
	for island: Node3D in _main.world.sky_islands:
		if island.info["id"] == id:
			var p: Array = island.info["position"]
			var at := Vector3(p[0], p[1], p[2])
			return { "at": at, "way": (at * Vector3(1, 0, 1)).normalized(), "radius": island.radius }
	return {}


## The highest ground of home around a place.
func _highest(at: Vector3, reach: float) -> float:
	var top := -100.0
	for x in range(-2, 3):
		for z in range(-2, 3):
			var p := at + Vector3(x, 0, z) * reach * 0.5
			if _main.world.land.inside(p.x, p.z, 1.0):
				top = maxf(top, _main.world.ground_height(p.x, p.z))
	return top


## How high the air must run here to be above everything that stands or could come to stand below.
func _free_height(at: Vector3) -> float:
	var top := maxf(_highest(at, 24.0), 0.0) + START
	for one in _homes:
		var island: Node3D = one[0]
		var place: Transform3D = one[1]
		var local := place.affine_inverse() * Vector3(at.x, place.origin.y, at.z)
		if Vector2(local.x, local.z).length() > island.radius + 20.0:
			continue
		for x in range(-2, 3):
			for z in range(-2, 3):
				var p := local + Vector3(x, 0, z) * 9.0
				if Vector2(p.x, p.z).length() < island.rim(atan2(p.z, p.x)):
					top = maxf(top, place.origin.y + island.height_at(p.x, p.z) + TALL)
	return top


## A way from `from` to `to` that rises where it has to. Without its last point.
func _over_hills(from: Vector3, to: Vector3) -> PackedVector3Array:
	var count := maxi(ceili(from.distance_to(to) / STEP), 2)
	var heights: Array[float] = []
	for i in count + 1:
		var p := from.lerp(to, i / float(count))
		heights.append(maxf(p.y, _free_height(p)))
	var points := PackedVector3Array()
	for i in count:
		var p := from.lerp(to, i / float(count))
		p.y = maxf(heights[i], (heights[maxi(i - 1, 0)] + heights[i] * 2.0 + heights[mini(i + 1, count)]) / 4.0)
		if i == 0: # one still has to get there
			p.y = from.y
		points.append(p)
	return points


func _way_points(info: Dictionary) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not info.has("island"): # around home, high up
		for i in 9:
			var angle := 2.2 + i * 0.72
			points.append(Vector3(cos(angle) * float(info["radius"]), float(info["height"]) + sin(i * 1.9) * 5.0 + i * 0.6, sin(angle) * float(info["radius"])))
		return points
	var island := _drift(info["island"])
	var at: Vector3 = island["at"]
	var way: Vector3 = island["way"]
	var side := Vector3(-way.z, 0, way.x)
	var middle := at - way * (float(island["radius"]) + TURN + 10.0)
	middle.y = maxf(maxf(at.y, 0.0) + ABOVE, _free_height(middle))
	var angle := atan2(way.z, way.x)
	var ends: Array[Vector3] = []
	for turn: float in [-SIDE, SIDE]:
		var out := Vector3(cos(angle + turn), 0, sin(angle + turn))
		var shore: float = _main.world.home_rim(angle + turn)
		ends.append(out * (shore + 2.0) + Vector3.UP * (START + maxf(_highest(out * (shore - 6.0), 24.0), 0.0)))
	points.append_array(_over_hills(ends[0], middle - side * TURN))
	points.append(middle - side * TURN)
	points.append(middle + (way * 0.80 - side * 0.62) * TURN + Vector3.UP * 1.0)
	points.append(middle + (way * 0.80 + side * 0.62) * TURN + Vector3.UP * 1.0)
	var back := _over_hills(ends[1], middle + side * TURN)
	back.append(middle + side * TURN)
	back.reverse()
	points.append_array(back)
	return points


func _add_route(info: Dictionary) -> void:
	var points := _way_points(info)
	var curve := Curve3D.new()
	curve.bake_interval = 1.0
	for i in points.size():
		var bend := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -bend, bend)
	var length := curve.get_baked_length()
	var gap := float(info.get("gap", _rule["gap"]))
	var count := roundi((length - 3.0) / gap) + 1
	var rings: Array[Transform3D] = []
	for i in count:
		var along := lerpf(1.5, length - 1.5, i / (count - 1.0))
		var way := _way_at(curve, along, length)
		rings.append(Transform3D(Basis.looking_at(way, Vector3.UP), curve.sample_baked(along)))
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in curve.get_baked_points():
		bounds = bounds.expand(point)
	var color := Color.html(info["color"])
	var route := { "id": info["id"], "name": info["name"], "curve": curve, "length": length, "rings": rings, "bounds": bounds.grow(float(_rule["radius"])),
			"hidden": info.get("hidden", false), "time": roundf(float(_rule["ready"]) + length / float(info.get("pace", _rule["pace"]))), "color": color }
	var node := Node3D.new()
	node.name = String(info["id"]).capitalize()
	add_child(node)
	route["node"] = node
	node.add_child(_ribbon(curve, length, color))
	route["marks"] = _show_rings(node, rings, color, bounds)
	routes.append(route)
	if not route["hidden"]:
		_add_updraft(Vector3(points[0].x, points[0].y - START - 15.0, points[0].z), points[0].y + 3.0, color)


static func _way_at(curve: Curve3D, along: float, length: float) -> Vector3:
	return (curve.sample_baked(minf(along + 0.8, length)) - curve.sample_baked(maxf(along - 0.8, 0.0))).normalized()


func route(id: String) -> Dictionary:
	for one in routes:
		if one["id"] == id:
			return one
	return {}


## Whether the player knows of it.
func known(one: Dictionary) -> bool:
	return _open and (not one["hidden"] or _main.progress.has("current " + one["id"]))


# --- What the air does ----------------------------------------------------------

## The speed that currents and updrafts give to whoever flies at this place. Zero outside.
func flow(at: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	if not _open:
		return sum
	var strong := 1.0 + float(_main.progress.bonus("current"))
	var reach := float(_rule["radius"])
	for one in routes:
		if not one["bounds"].has_point(at):
			continue
		var curve: Curve3D = one["curve"]
		var along := curve.get_closest_offset(at)
		var middle := curve.sample_baked(along)
		var gap := middle.distance_to(at)
		if gap >= reach or along > one["length"] - 0.5 or along < 0.05:
			continue
		var share := 1.0 - smoothstep(0.65, 1.0, gap / reach)
		sum += (_way_at(curve, along, one["length"]) * float(_rule["speed"]) * strong + (middle - at) * 1.1) * share
		break # they do not add up where two of them cross
	var wide := float(_rule["updraft_radius"])
	for one in updrafts:
		var foot: Vector3 = one["foot"]
		var away := Vector2(at.x - foot.x, at.z - foot.z)
		if away.length() < wide and at.y > foot.y and at.y < one["top"]:
			var share := (1.0 - smoothstep(0.6, 1.0, away.length() / wide)) * smoothstep(0.0, 5.0, float(one["top"]) - at.y)
			sum += Vector3(-away.x * 0.5, float(_rule["updraft_speed"]) * strong, -away.y * 0.5) * share
	return sum


# --- Rings -----------------------------------------------------------------------

func _in_the_air() -> bool:
	var player: CharacterBody3D = _main.player
	return player.flying or player.gliding > 0.3 or player.mount != null and player.riding.gliding() > 0.3


func _physics_process(delta: float) -> void:
	_clock += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_show()
	if not _open:
		return
	var player: CharacterBody3D = _main.player
	var now := player.global_position + Vector3.UP * 1.1
	var from := _before if _before.is_finite() and _before.distance_to(now) < 6.0 else now
	_before = now
	if _in_the_air():
		_down = 0.0
		_look_for_rings(from, now)
	else:
		_down += delta
	if not run.is_empty():
		_go_on(delta, now)


func _look_for_rings(from: Vector3, to: Vector3) -> void:
	if from.is_equal_approx(to):
		return
	var wide := float(_rule["ring"]) + 0.5
	for one in routes:
		if not one["bounds"].has_point(to):
			continue
		var rings: Array[Transform3D] = one["rings"]
		for i in rings.size():
			var ring := rings[i]
			if ring.origin.distance_squared_to(to) > 60.0:
				continue
			var a := (from - ring.origin).dot(-ring.basis.z)
			var b := (to - ring.origin).dot(-ring.basis.z)
			if a < 0.0 and b >= 0.0 and from.lerp(to, a / (a - b)).distance_to(ring.origin) < wide:
				_pass(one, i)
				return


func _pass(one: Dictionary, i: int) -> void:
	var goes_on: bool = not run.is_empty() and run["route"] == one["id"] and run["next"] == i
	if not goes_on:
		if not run.is_empty() and run["timed"] and run["route"] == one["id"] and i > run["next"]:
			_sky.tell("A ring was missed")
		stop()
		var total: float = one["time"] * (1.0 if _main.player.flying else float(_rule["glide_time"]))
		run = { "route": one["id"], "next": i, "timed": i == 0, "left": total, "total": total }
	run["next"] = i + 1
	var key := "%s %d" % [one["id"], i]
	if _clock - float(_passed.get(key, -1000.0)) > float(_rule["ring_pause"]):
		_passed[key] = _clock
		_main.progress.note("rings", 1.0, float(_rule["most_rings"]))
	_light_rings(one, i)
	if run["next"] >= one["rings"].size():
		if run["timed"]:
			_finish(one)
		stop()


func _finish(one: Dictionary) -> void:
	var id: String = one["id"]
	var took: float = run["total"] - run["left"]
	var record: bool = took < float(best.get(id, INF))
	if record:
		best[id] = snappedf(took, 0.01)
	if _main.progress.claim("race " + id): # each route counts and pays once
		_main.progress.note("races")
		_main.progress.learn(int(_rule["reward"]["knowledge"]), "%s in %.1f seconds" % [one["name"], took])
		for thing: String in _rule["reward"]["items"]:
			_main.progress.give(thing, int(_rule["reward"]["items"][thing]))
	else:
		_sky.tell("%s in %.1f seconds%s" % [one["name"], took, ", your best" if record else ""])


func _go_on(delta: float, at: Vector3) -> void:
	var one := route(run["route"])
	var next: Transform3D = one["rings"][mini(run["next"], one["rings"].size() - 1)]
	if _down > 1.0 or next.origin.distance_to(at) > float(_rule["lost"]):
		stop()
		return
	if not run["timed"]:
		return
	run["left"] -= delta
	if run["left"] <= 0.0:
		_sky.tell("The current was faster this time")
		run["timed"] = false
		_sky.bar("race", "")
		return
	_sky.bar("race", "%s: ring %d of %d, %.1f s" % [one["name"], run["next"], one["rings"].size(), run["left"]], run["left"] / run["total"], one["color"])


func stop() -> void:
	if run.is_empty():
		return
	var one := route(run["route"])
	run = {}
	_light_rings(one, -1)
	_sky.bar("race", "")


# --- Looks -------------------------------------------------------------------------

## They wake with the spire. The hidden one shows itself to those who come close, and in rare nights.
func _show() -> void:
	_open = _main.progress.has("journal")
	var at: Vector3 = _main.player.global_position
	for one in routes:
		if _open and one["hidden"] and not known(one):
			var curve: Curve3D = one["curve"]
			if curve.get_closest_point(at).distance_to(at) < FIND and _main.progress.mark("current " + one["id"]):
				_main.progress.learn_once("current " + one["id"], int(_rule["hidden_knowledge"]))
				_main.progress.notice.emit("island", one["name"], "A current that is on no map. Not many have been up here.")
		one["node"].visible = _open and (known(one) or _sky.weather_now() == "celestial")
	for one in updrafts:
		one["node"].visible = _open
		var far := clampf(_sky.visibility(), 0.0, 1.0) # their light ignores the fog
		(one["node"].material_override as ShaderMaterial).set_shader_parameter("strength", 0.30 * lerpf(-0.15, 1.0, far))


func _show_rings(node: Node3D, rings: Array[Transform3D], color: Color, bounds: AABB) -> MultiMesh:
	var marks := MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.use_custom_data = true
	marks.mesh = _ring
	marks.instance_count = rings.size()
	for i in rings.size():
		marks.set_instance_transform(i, rings[i].rotated_local(Vector3.BACK, i * 0.35))
		marks.set_instance_custom_data(i, Color(1, 0, 0, 0))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = marks
	shown.custom_aabb = bounds.grow(4.0)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/sky/sky_ring.gdshader")
	look.set_shader_parameter("color", color)
	shown.material_override = look
	node.add_child(shown)
	return marks


## The next ring is brighter, those behind are dark; `passed` -1 shows all as usual.
func _light_rings(one: Dictionary, passed: int) -> void:
	var marks: MultiMesh = one["marks"]
	for i in marks.instance_count:
		marks.set_instance_custom_data(i, Color(1.0 if passed < 0 or i > passed + 1 else (0.25 if i <= passed else 2.4), 0, 0, 0))


## A thin band of light held by three pieces of carved stone, with a crystal between them.
static func _ring_mesh(radius: float) -> ArrayMesh:
	var b := MeshBuilder.new()
	var light := Color(1, 1, 1, 1)
	_arc(b, radius, 0.0, TAU, 40, 0.055, light)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 3:
		var turn := TAU * i / 3.0
		_arc(b, radius + 0.09, turn + 0.25, turn + 1.25, 9, 0.17, Color(0.44, 0.38, 0.50, 0.0))
		_arc(b, radius + 0.14, turn + 0.42, turn + 1.08, 6, 0.13, Color(0.66, 0.47, 0.24, 0.0))
		var middle := Vector3(cos(turn - 0.28), sin(turn - 0.28), 0)
		for way: float in [1.0, -1.0]:
			Props._crystal(b, middle * (radius + 0.16), middle * way, 0.42, 0.13, light, rng)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh


static func _arc(b: MeshBuilder, radius: float, from: float, to: float, parts: int, thick: float, color: Color) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in parts + 1:
		var angle := lerpf(from, to, float(i) / parts)
		points.append(Vector3(cos(angle), sin(angle), 0) * radius)
		var full := to - from > 6.0
		radii.append(thick if full or i > 0 and i < parts else thick * 0.35)
	b.tube(points, radii, 6, color, color)


func _ribbon(curve: Curve3D, length: float, color: Color) -> MeshInstance3D:
	var b := MeshBuilder.new()
	var parts := int(length / 2.0)
	for i in parts + 1:
		var along := length * i / parts
		for side: float in [-1.0, 1.0]:
			b.add(curve.sample_baked(along), _way_at(curve, along, length), Color.WHITE, Vector2(side, along))
		if i > 0:
			var n := b.verts.size()
			b.indices.append_array([n - 4, n - 3, n - 2, n - 3, n - 1, n - 2])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/sky/sky_ribbon.gdshader")
	look.set_shader_parameter("color", color)
	look.set_shader_parameter("total", length)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.extra_cull_margin = 4.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _add_updraft(foot: Vector3, top: float, color: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = column(float(_rule["updraft_radius"]) * 0.8, top - foot.y, 1.0)
	node.position = foot
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/sky/sky_updraft.gdshader")
	look.set_shader_parameter("color", color.lerp(Color.WHITE, 0.35))
	look.set_shader_parameter("strength", 0.30)
	node.material_override = look
	node.visibility_range_end = 110.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	updrafts.append({ "foot": foot, "top": top, "node": node })


## The wall of an upright column, for updrafts and marker lights.
static func column(radius: float, height: float, wider := 1.0) -> ArrayMesh:
	const SIDES := 20
	var b := MeshBuilder.new()
	for row in 7:
		var t := row / 6.0
		for i in SIDES + 1:
			var out := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
			b.add(out * radius * lerpf(1.0, wider, t) + Vector3.UP * height * t, out, Color.WHITE, Vector2(float(i) / SIDES, height * t), Vector2(t, 0))
		if row > 0:
			b.join_rows((row - 1) * (SIDES + 1), row * (SIDES + 1), SIDES)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh


# --- Saving ---------------------------------------------------------------------

func save_data() -> Dictionary:
	return { "best": best }


func load_data(data: Dictionary) -> void:
	best.clear()
	stop()
	for one in routes:
		var times: Dictionary = Save._dictionary(data.get("best"))
		var took := Save.number(times.get(one["id"]), 0.0)
		if took > 1.0 and took < 1000.0:
			best[one["id"]] = took
	_show()
