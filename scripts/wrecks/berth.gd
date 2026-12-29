extends RefCounted
## Looks for a free place beside home where a wreck can lie, and for a way there that hits nothing.
## Islands and their ruins are upright drums: [middle, radius, lowest, highest].

const AROUND := 288 ## directions that are tried
const SHORES := 240 ## points along the shore of home
const GAPS := [10.0, 13.0, 16.0] ## metres of air between the shore and the deck
const RISES := [1.8, 3.6] ## of the deck above the landing
const HIGH := 25.0 ## above the landing, when home is crowded
const SPACE := 3.0 ## to the next island
const BESIDE_SHORE := 1.0
const HEADLAND := 0.36 ## this far to both sides of a place where an island can dock nothing else may lie
const DEEP := 16 ## metres from the shore that a landing may be
const MOST_LIFT := 3.4 ## metres that the bridge may begin above the ground, to pass over the rocks of the shore
const RAMP := 0.42 ## how steep it comes down to the ground
const WIDE := 1.25 ## metres that have to be free on both sides of the bridge
const FOOT := 1.5 ## metres around the landing that have to be free
const STEEP := 0.8 ## the most that the ground may rise per metre on the way to the landing

var _main: Node
var _land: Node3D ## the ground of home, null in small tests
var _drums: Array = []
var _shore := PackedVector2Array()
var _start := Vector3.ZERO ## where the player is
var _landings := {} ## angle -> place, see prepare()
var _angle := 0
var _inwards := 0
var _rocks: Array = [] ## what stands near the shore: [middle, reach, into its box, box, top, only a rock]
var _lane: Array = [] ## those of them in the direction that is looked at


func _init(main: Node) -> void:
	_main = main


## `coming` is an island on its way to `goal`.
func look_around(coming: Node3D = null, goal := Transform3D.IDENTITY) -> void:
	_land = _main.world.get("land")
	_start = _main.player.global_position
	if _shore.is_empty():
		for i in SHORES:
			_shore.append(Vector2.from_angle(TAU * i / SHORES) * float(_main.world.home_rim(TAU * i / SHORES)))
	_drums = []
	for island: Node3D in _main.world.sky_islands:
		for place: Transform3D in [island.global_transform] if island != coming else [island.global_transform, goal]:
			_drums.append_array(drums_of(_main, island, place))
	for entry: Array in _main.world.scenery:
		var at: Vector3 = entry[0].global_position
		_drums.append([Vector2(at.x, at.z), entry[1] * 1.2, at.y - entry[1] * 2.0, at.y + 14.0])


## Radians to the nearest headland where an island can dock.
func _to_headland(angle: float) -> float:
	var least := PI
	if _main.world.has_method("berths"):
		for berth: float in _main.world.berths():
			least = minf(least, absf(angle_difference(angle, berth)))
	return least


static func drums_of(main: Node, island: Node3D, place: Transform3D) -> Array:
	var at := place.origin
	var circles: Array = main.ruins.circles(island, place) if main.get("ruins") else [[Vector2(at.x, at.z), island.radius], [Vector2(at.x, at.z) * (1.0 + 22.0 / maxf(Vector2(at.x, at.z).length(), 1.0)), 18.0]]
	return circles.map(func(c: Array) -> Array: return [c[0], c[1] + clampf(c[1] * 0.12, 1.5, 4.0), at.y - 20.0 - c[1] * 0.3, at.y + 15.0 + c[1] * 0.15])


## Metres to the nearest thing for a wreck of this radius at `at`; below 0 it would touch.
func room(at: Vector3, radius: float) -> float:
	return minf(_off_shore(at, radius), _to_islands(at, radius))


func _to_islands(at: Vector3, radius: float) -> float:
	var flat := Vector2(at.x, at.z)
	var least := 40.0
	for drum: Array in _drums:
		if at.y + 9.0 > drum[2] and at.y - 9.0 < drum[3]:
			least = minf(least, flat.distance_to(drum[0]) - drum[1] - radius)
	return least


func _off_shore(at: Vector3, radius: float) -> float:
	var flat := Vector2(at.x, at.z)
	var least := 40.0
	if at.y > 50.0 or flat.length() > 260.0:
		return least
	if flat.length() < float(_main.world.home_rim(flat.angle())):
		return -1.0
	for point in _shore:
		least = minf(least, flat.distance_to(point) - radius)
	return least


## { place, shore, high }: where the wreck lies (its +z looks at home) and where the bridge begins.
func find(radius: float, dock: float, seed_: int) -> Dictionary:
	while not prepare():
		pass
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var choices := []
	for angle: float in _landings:
		var liking := rng.randf() * 6.0
		var rim: float = _main.world.home_rim(angle)
		var way := Vector2(_start.x, _start.z).distance_to(Vector2.from_angle(angle) * rim)
		liking += minf(_to_headland(angle), 0.63) * 12.0 - way * 0.06 # in the middle of a gap, not far to walk
		choices.append([liking, angle, rim])
	choices.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for choice: Array in choices:
		var shore: Vector3 = _landings[choice[1]]
		_look_along(choice[1])
		for rise: float in RISES:
			for gap: float in GAPS:
				var spot := _spot(choice[1], choice[2] + gap + dock, shore, rise)
				var middle: Vector3 = spot["place"].origin
				if _to_islands(middle, radius) < SPACE or _off_shore(middle, radius) < BESIDE_SHORE:
					continue
				var lift := _lift(shore, spot["place"] * Vector3(0, 0, dock), choice[2])
				if lift > MOST_LIFT:
					continue
				spot["shore"] += Vector3.UP * lift
				if not foot(spot["shore"]).is_finite():
					continue
				if _is_free(spot, radius, dock):
					return spot
	return _find_high(radius, dock, atan2(_start.z, _start.x))


## Looks for landings along the shore, a little with every call, as this takes a while. True when done.
func prepare() -> bool:
	if _angle == 0 and _inwards == 0:
		_land = _main.world.get("land")
		_note_rocks()
	var begin := Time.get_ticks_usec()
	while _angle < AROUND and Time.get_ticks_usec() - begin < 1500:
		var angle := TAU * _angle / AROUND
		var at := Vector2.from_angle(angle) * (float(_main.world.home_rim(angle)) - 2.0 - _inwards)
		if _inwards == 0:
			_look_along(angle)
		_inwards += 1
		var found := Vector3.INF
		if _to_headland(angle) < HEADLAND or _inwards > DEEP or _top(at) == INF:
			_inwards = DEEP + 1
		else:
			found = _landing(at, angle)
		if found.is_finite():
			_landings[angle] = found
		if found.is_finite() or _inwards > DEEP:
			_angle += 1
			_inwards = 0
	return _angle >= AROUND


## Everything that stands along the shore, as rocks there are much wider than their feet.
func _note_rocks() -> void:
	if _land == null or _land.field == null:
		return
	for item: Dictionary in _land.field.items:
		var place: Transform3D = item["at"]
		var flat := Vector2(place.origin.x, place.origin.z)
		if flat.length() < float(_main.world.home_rim(flat.angle())) - 34.0:
			continue
		var box: AABB = (item["variant"]["near"] as Mesh).get_aabb()
		var loose: bool = item["kind"][0] != ""
		var reach: float = float(item["variant"]["contact"]) * float(item["size"]) if loose else Vector2(box.size.x, box.size.z).length() * 0.55 * float(item["size"])
		_rocks.append([flat, reach, place.affine_inverse(), box.grow(WIDE / float(item["size"])), place.origin.y + box.end.y * float(item["size"]), not loose])


func _look_along(angle: float) -> void:
	var out := Vector2.from_angle(angle)
	_lane = _rocks.filter(func(rock: Array) -> bool: return rock[0].dot(out) > 0.0 and absf(rock[0].cross(out)) < rock[1] + WIDE)


## The highest thing at a point beside the bridge: the ground or a rock. INF for what cannot be passed over.
func _top(at: Vector2) -> float:
	return maxf(_main.world.ground_height(at.x, at.y), _rock_top(at))


func _rock_top(at: Vector2) -> float:
	var high := -99.0
	for rock: Array in _lane:
		if rock[0].distance_to(at) > rock[1] + WIDE:
			continue
		if not rock[5]:
			return INF
		var local: Vector3 = rock[2] * Vector3(at.x, 0, at.y)
		var box: AABB = rock[3]
		if local.x > box.position.x and local.x < box.end.x and local.z > box.position.z and local.z < box.end.z:
			high = maxf(high, rock[4])
	return high


## Where the ramp in front of the bridge comes down to the ground.
func foot(shore: Vector3) -> Vector3:
	var inwards := Vector3(-shore.x, 0, -shore.z).normalized()
	for i in range(3, 20):
		var at := shore + inwards * i * 0.5
		at.y = _main.world.ground_height(at.x, at.z)
		if shore.y - at.y < i * 0.5 * RAMP:
			return at
	return Vector3.INF


func _spot(angle: float, distance: float, shore: Vector3, rise: float) -> Dictionary:
	var out := Vector3(cos(angle), 0, sin(angle))
	return { "place": Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), out * distance + Vector3.UP * (shore.y + rise)), "shore": shore, "high": false }


## The place itself if it is even, dry ground that one can walk to, else INF.
func _landing(at: Vector2, angle: float) -> Vector3:
	var y: float = _main.world.ground_height(at.x, at.y)
	return Vector3(at.x, y, at.y) if y > -4.0 and y < 16.0 and _top(at) < y + 0.05 and _is_even(at, y) and _way_inland(at, y, angle) else Vector3.INF


func _is_even(at: Vector2, y: float) -> bool:
	for i in 6:
		var way := Vector2.from_angle(i * TAU / 6.0)
		var side := at + way * FOOT
		if absf(_main.world.ground_height(side.x, side.y) - y) > FOOT * 0.42:
			return false
		side = at + way * 9.0 # not beside the waterfall
		if _is_wet(side):
			return false
	return not _is_wet(at)


func _is_wet(at: Vector2) -> bool:
	return _land != null and _land.water_at(at.x, at.y) > -100.0


## Whether one gets there on foot from further inside, looking a short way ahead.
func _way_inland(at: Vector2, y: float, angle: float) -> bool:
	for turn: float in [0.0, 0.35, -0.35, 0.8, -0.8]:
		var way := -Vector2.from_angle(angle + turn)
		var last := y
		var fine := true
		for i in 26:
			var here := at + way * (i + 1.0)
			var h: float = _main.world.ground_height(here.x, here.y)
			if absf(h - last) > STEEP or _is_wet(here) or i < 9 and turn == 0.0 and _top(here) > h + 0.05 or _land and _land.field and _land.field.room(here) < 0.5:
				fine = false
				break
			last = h
		if fine:
			return true
	return false


## How much higher than the ground the bridge has to begin to pass over the edge and its rocks.
func _lift(shore: Vector3, end: Vector3, rim: float) -> float:
	var way := end - shore
	var out := Vector2(way.x, way.z).normalized()
	var length := Vector2(way.x, way.z).length()
	var lift := 0.0
	for i in range(1, ceili(length)):
		var at := shore + way * (i / length)
		var flat := Vector2(at.x, at.z)
		var high := -INF
		if flat.length() < rim + 6.0:
			high = _top(flat) if flat.length() < rim else _rock_top(flat)
		if flat.length() < rim - 0.3:
			for s: float in [-1.2, 1.2]:
				high = maxf(high, _main.world.ground_height(flat.x - out.y * s, flat.y + out.x * s))
		if high > -20.0:
			lift = maxf(lift, (high + 0.05 - at.y) / (1.0 - i / length))
	return lift


## Home is full of islands: it lies above them and a light carries people up.
func _find_high(radius: float, dock: float, start: float) -> Dictionary:
	var spot := {}
	var angles := _landings.keys()
	angles.sort_custom(func(a: float, b: float) -> bool: return absf(angle_difference(a, start)) < absf(angle_difference(b, start)))
	if angles.is_empty():
		angles = [start]
	for angle: float in angles: # the closest first
		var rim: float = _main.world.home_rim(angle)
		var found := _landings.has(angle)
		var at := Vector2.from_angle(angle) * (rim - 6.0)
		var shore: Vector3 = _landings[angle] if found else Vector3(at.x, _main.world.ground_height(at.x, at.y), at.y)
		if spot.is_empty() or found:
			spot = _spot(angle, rim + dock + 4.0, shore, HIGH)
			spot["high"] = true
			if found and room(spot["place"].origin, radius) > 0.0 and _is_free(spot, radius, dock):
				return spot
	return spot


## No part, tree or tower at the landing, along the bridge or where the wreck comes to lie.
func _is_free(spot: Dictionary, radius: float, dock: float) -> bool:
	var place: Transform3D = spot["place"]
	var shore: Vector3 = spot["shore"]
	var end: Vector3 = place * Vector3(0, 0, dock) if not spot["high"] else shore + Vector3.UP * 4.0
	for part: Node3D in _main.building.placed_parts():
		var at := part.global_position
		if at.distance_to(place.origin) < radius + 4.0 or at.distance_to(Geometry3D.get_closest_point_to_segment(at, shore, end)) < 3.0:
			return false
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.1
	query.shape = ball
	query.collision_mask = 1
	query.exclude = [_main.player.get_rid()]
	var space: PhysicsDirectSpaceState3D = _main.world.get_world_3d().direct_space_state
	for i in 7:
		query.transform.origin = shore.lerp(end, i / 7.0) + Vector3.UP * 1.9
		if not space.intersect_shape(query, 1).is_empty():
			return false
	return true


## A way between the berth and a place far away.
func route(place: Transform3D, radius: float, seed_: int) -> Curve3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out := Vector3(place.origin.x, 0, place.origin.z).normalized()
	var best: Curve3D
	var most := -INF
	for lift: float in [14.0, 32.0, 60.0]:
		for i in 7:
			var side := (rng.randf() - 0.5) * 2.0
			var curve := Curve3D.new()
			curve.bake_interval = 1.5
			var far := out.rotated(Vector3.UP, side * 0.75)
			curve.add_point(place.origin + far * 170.0 + Vector3.UP * lift, Vector3.ZERO, -far * 60.0)
			curve.add_point(place.origin, out * 34.0 + Vector3.UP * minf(lift * 0.6, 30.0), Vector3.ZERO)
			var least := INF
			for n in 17: # the end of the way has been looked at already
				least = minf(least, room(curve.sample_baked(curve.get_baked_length() * n / 18.0), radius))
			if least > most:
				most = least
				best = curve
			if most > 3.0:
				return best
		if most > 1.0:
			break
	return best
