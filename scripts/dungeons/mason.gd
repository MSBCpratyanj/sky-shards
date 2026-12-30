extends "res://scripts/ruins/ruin_builder.gd"
## Builds the rooms of the dungeons from the ancient kit: closed halls with vaults, columns, niches, doorways and paving, the
## lamps in them, and soft shapes (lathe, heap) for what the biome brings in, see dressing.gd.
##
## A cell of a dungeon is a box: its way in is at (0, 0, 0) and one walks in to +Z. Its walls are T thick and belong to it.
## Everything here only fills lists, so that it can run on another thread; scripts/dungeons/cell.gd makes nodes of it.
##
## The light of the lamps is worked out here for each point of the mesh (bake), so a room may have twenty lamps and
## costs no more than with one. Only the few nearest ones are real lights as well, for the player and the creatures.

const T := 1.0
const DOOR := Vector2(3.4, 4.3)
const ROUND := 10 ## pieces of a vault

const FRONT_WALL := "front" ## where one comes in
const BACK_WALL := "back"
const LEFT_WALL := "left" ## -x
const RIGHT_WALL := "right" ## +x

var biome := "dunes"
var wide := 1.0 ## how large heaps may be, set by dressing.gd
var fire := Color(1.0, 0.6, 0.25)
var energy := Color(0.2, 0.9, 0.9)
var lamps: Array[Dictionary] = [] ## { at, color, reach, power, flicker }
var flames: Array[Vector4] = [] ## place and size
var shafts: Array[Dictionary] = [] ## { at, wide, tall, color, strength }
var falls: Array[Dictionary] = [] ## { from, to, wide, kind }
var waters: Array[Dictionary] = [] ## { rect, y }
var corners: Array[Vector3] = [] ## for dressing: corners of the floor
var feet: Array[Array] = [] ## places at the foot of the walls: [place, turn]
var bays: Array[Array] = [] ## places high on the walls under the cornice: [place, turn, width]
var ribs: Array[Array] = [] ## [z, half width, height, rise]
var niches: Array[Array] = [] ## [place on its floor, turn]


## All patterns of blocks at once, on the main thread: afterwards other threads only read them.
static func warm() -> void:
	for hidden in 128:
		_pattern(hidden)


## Turn of something that stands at a wall and looks into the room.
static func looking(wall_: String) -> float:
	return { FRONT_WALL: PI, BACK_WALL: 0.0, RIGHT_WALL: PI * 0.5, LEFT_WALL: -PI * 0.5 }[wall_]


# --- Halls ------------------------------------------------------------------

## A closed hall. how:
##  "doors": [[wall, offset along the wall in x or z, height of its floor], ...]
##  "rise": height of the vault over the walls, "low": where the walls begin, "bay": width of a bay
##  "floors": [[x0, x1, z0, z1, y], ...], or nothing for one floor at 0
##  "niches": what stands in the niches, one after the other: "fire", "crystal", "urn", "none" (no niche), "empty"
##  "path": false for no channel from door to door, "plain": calm walls (corridors)
func hall(w: float, d: float, h: float, how := {}) -> void:
	var rise: float = how.get("rise", clampf(w * 0.26, 1.7, 5.0))
	var low: float = how.get("low", 0.0)
	var doors: Array = how.get("doors", [[FRONT_WALL, 0.0, 0.0], [BACK_WALL, 0.0, 0.0]])
	var bay: float = how.get("bay", 4.4)
	var things: Array = how.get("niches", ["none"])
	var top := h + rise
	var next := 0
	for wall_: String in [LEFT_WALL, RIGHT_WALL, FRONT_WALL, BACK_WALL]:
		var side := wall_ == LEFT_WALL or wall_ == RIGHT_WALL
		var long := d if side else w
		var at: Vector3 = { FRONT_WALL: Vector3(0, 0, 0), BACK_WALL: Vector3(0, 0, d), LEFT_WALL: Vector3(-w * 0.5, 0, d * 0.5), RIGHT_WALL: Vector3(w * 0.5, 0, d * 0.5) }[wall_]
		var turn := looking(wall_)
		var mine := []
		for door: Array in doors:
			if door[0] == wall_: # along the wall x runs to -z on the right, to +z on the left, to -x in front
				var off: float = { FRONT_WALL: -1.0, BACK_WALL: 1.0, RIGHT_WALL: -1.0, LEFT_WALL: 1.0 }[wall_] * (float(door[1]) - (d * 0.5 if side else 0.0))
				mine.append([off, door[2], door[3] if door.size() > 3 else DOOR])
		var before := enter(at, turn)
		next = _side(long, low, h, top if not side else h, mine, bay, things, next, how)
		leave(before)
	_vault(w, d, h, rise, bay, how)
	var floors: Array = how.get("floors", [[-w * 0.5, w * 0.5, 0.0, d, 0.0]])
	for one: Array in floors:
		paving(one[0], one[1], one[2], one[3], one[4], how)
	solid(Vector3(0, h + rise * 0.8 + 0.5, d * 0.5), Vector3(w + T * 2.0, 1.0, d + T * 2.0))
	for x: float in [-1.0, 1.0]:
		for z: float in [0.0, d]:
			corners.append(Vector3(x * w * 0.5, 0, z))


## One wall, seen from -z, with its inner face at z = 0.
func _side(long: float, low: float, h: float, top: float, doors: Array, bay: float, things: Array, next: int, how: Dictionary) -> int:
	var half := long * 0.5
	var plain: bool = how.get("plain", false)
	var count := maxi(roundi(long / bay), 1)
	var wide := long / count
	var holes := [] # [from, to, low, high]
	for door: Array in doors:
		var size: Vector2 = door[2]
		holes.append([door[0] - size.x * 0.5, door[0] + size.x * 0.5, door[1], door[1] + size.y])
	for i in count: # niches
		var u := -half + wide * (i + 0.5)
		if low < -0.1 or wide < 3.4 or holes.any(func(hole: Array) -> bool: return u + 1.6 > hole[0] and u - 1.6 < hole[1]):
			continue
		var thing: String = things[next % things.size()]
		next += 1
		if thing == "none":
			feet.append([place * Vector3(u, 0, 0), _turn_of()])
			continue
		holes.append([u - 0.95, u + 0.95, 0.52, 3.7])
		_niche(u, 0.52, 3.7, thing)
	# The stones, course by course.
	var y := low
	var course := 0
	while y < top - 0.05:
		var tall := 0.52 if course == 0 else 1.06
		if y < h - 0.05 and y + tall > h - 0.45:
			tall = h - y
		tall = minf(tall, top - y)
		var u := -half
		while u < half - 0.02:
			var to := minf(u + random(1.25, 2.3) * (0.6 if u == -half and course % 2 == 1 else 1.0), half)
			if half - to < 0.5:
				to = half
			for span: Array in _spans(u, to, y, y + tall, holes):
				var long_: float = span[1] - span[0]
				if long_ < 0.05:
					continue
				var out := -0.14 if course == 0 else random(-0.045, 0.03)
				var look := DARK if course == 0 or random(0, 1) < 0.10 else (PALE if random(0, 1) < 0.16 else STONE)
				box(look, Vector3((span[0] + span[1]) * 0.5, (float(span[2]) + float(span[3])) * 0.5, out + 0.2), Vector3(long_ - 0.012, float(span[3]) - float(span[2]) - 0.008, 0.4), 0.035, 0.0, BACK,
						PANEL if long_ > 1.5 and tall > 0.9 and random(0, 1) < 0.16 and not plain else PLAIN, 0.10 if course == 0 else 0.0)
			u = to
		y += tall
		course += 1
	# Columns between the bays, and the cornice on which the vault rests.
	for i in range(0 if long > 6.0 and top <= h + 0.1 else 1, count + 1 if long > 6.0 and top <= h + 0.1 else count):
		var u := clampf(-half + wide * i, -half + 0.35, half - 0.35)
		if doors.any(func(door: Array) -> bool: return absf(u - float(door[0])) < door[2].x * 0.5 + 1.0):
			continue
		if plain:
			_pilaster(u, low, h)
		else:
			var before := enter(Vector3(u, low, -0.10))
			pillar(Vector3.ZERO, h - low - 0.1, 0.92, 0.0, { "soft": true, "moss": 0.02 })
			leave(before)
			solid_taper(Vector3(u, low, 0.1), Vector2(1.45, 1.75), Vector2(1.1, 1.3), h - low)
	for i in maxi(roundi(long / 2.4), 1):
		var step := long / maxi(roundi(long / 2.4), 1)
		var u := -half + step * (i + 0.5)
		if not holes.any(func(hole: Array) -> bool: return hole[3] > h - 0.6 and u > hole[0] and u < hole[1]):
			box(DARK, Vector3(u, h - 0.26, -0.02), Vector3(step - 0.012, 0.52, 0.62), 0.03, 0.0, BACK, ANGLES)
	box(BRONZE, Vector3(0, h - 0.56, -0.10), Vector3(long, 0.10, 0.60), 0.02, 0.0, BACK | LEFT | RIGHT)
	box(STONE, Vector3(0, h + 0.09, -0.10), Vector3(long, 0.20, 0.86), 0.05, 0.0, BACK | LEFT | RIGHT)
	box(BRONZE, Vector3(0, h + 0.22, -0.06), Vector3(long, 0.07, 0.72), 0.02, 0.0, BACK | LEFT | RIGHT)
	for i in count:
		bays.append([place * Vector3(-half + wide * (i + 0.5), h - 0.62, -0.16), _turn_of(), wide])
	# What one cannot walk through.
	var edges := [-half - T, half + T]
	for door: Array in doors:
		edges.append_array([door[0] - door[2].x * 0.5, door[0] + door[2].x * 0.5])
		doorway(door[0], door[1], door[2])
		var over: float = door[1] + door[2].y
		solid(Vector3(door[0], (over + top) * 0.5 + 0.5, T * 0.5), Vector3(door[2].x, top - over + 1.0, T))
		if door[1] > low + 0.1:
			solid(Vector3(door[0], (low + door[1]) * 0.5 - 0.5, T * 0.5), Vector3(door[2].x, door[1] - low + 1.0, T))
	edges.sort()
	for i in range(0, edges.size(), 2):
		var from: float = edges[i]
		var to: float = edges[i + 1]
		if to - from > 0.02:
			solid(Vector3((from + to) * 0.5, (low + top) * 0.5, T * 0.5), Vector3(to - from, top - low + 2.0, T))
	return next


func _turn_of() -> float:
	return place.basis.get_euler().y


## What is left of a stone after the openings are cut out: [from, to, low, high].
static func _spans(from: float, to: float, low: float, high: float, holes: Array) -> Array:
	var list := [[from, to, low, high]]
	for hole: Array in holes:
		var rest := []
		for one: Array in list:
			if hole[0] >= one[1] or hole[1] <= one[0] or hole[2] >= one[3] - 0.02 or hole[3] <= one[2] + 0.02:
				rest.append(one)
				continue
			if hole[0] > one[0]:
				rest.append([one[0], hole[0], one[2], one[3]])
			if hole[1] < one[1]:
				rest.append([hole[1], one[1], one[2], one[3]])
			var a := maxf(one[0], hole[0])
			var b := minf(one[1], hole[1])
			if hole[3] < one[3] - 0.03:
				rest.append([a, b, hole[3], one[3]])
			if hole[2] > one[2] + 0.03:
				rest.append([a, b, one[2], hole[2]])
		list = rest
	return list


func _pilaster(u: float, low: float, h: float) -> void:
	box(STONE, Vector3(u, low + 0.35, -0.10), Vector3(0.95, 0.7, 0.6), 0.05, 0.0, DOWN | BACK, PLAIN, 0.1)
	box(BRONZE, Vector3(u, low + 0.74, -0.10), Vector3(0.80, 0.09, 0.50), 0.02, 0.0, BACK)
	var y := low + 0.78
	while y < h - 0.75:
		var to := minf(y + 1.5, h - 0.7)
		box(STONE, Vector3(u, (y + to) * 0.5, -0.08), Vector3(0.66, to - y - 0.01, 0.42), 0.04, 0.0, BACK)
		y = to
	box(BRONZE, Vector3(u, h - 0.66, -0.12), Vector3(0.84, 0.12, 0.58), 0.025, 0.0, BACK)
	sheet(ENERGY, PackedVector3Array([Vector3(u - 0.05, low + 1.0, -0.30), Vector3(u - 0.05, h - 1.0, -0.30), Vector3(u + 0.05, h - 1.0, -0.30), Vector3(u + 0.05, low + 1.0, -0.30)]), Vector3.FORWARD)
	for s: float in [-1.0, 1.0]:
		box(BRONZE, Vector3(u + s * 0.09, (low + h) * 0.5, -0.29), Vector3(0.05, h - low - 1.9, 0.07), 0.012, 0.0, BACK)


## A recess with a round top, and what stands in it.
func _niche(u: float, low: float, high: float, thing: String) -> void:
	var deep := 0.92
	var r := 0.95
	var spring := high - r
	for s: float in [-1.0, 1.0]:
		box(STONE, Vector3(u + s * (r + 0.02), (low + spring) * 0.5, deep * 0.5 + 0.04), Vector3(0.3, spring - low, deep), 0.0, 0.0, BACK | UP | DOWN)
		box(BRONZE, Vector3(u + s * (r - 0.05), (low + spring) * 0.5, -0.03), Vector3(0.10, spring - low, 0.10), 0.02, 0.0, BACK | DOWN | UP)
	box(DARK, Vector3(u, (low + high) * 0.5, deep + 0.1), Vector3(r * 2.3, high - low, 0.2), 0.0, 0.0, BACK | AROUND & ~FRONT, PANEL)
	box(PALE, Vector3(u, low - 0.06, deep * 0.5 - 0.10), Vector3(r * 2.2, 0.16, deep + 0.36), 0.03, 0.0, BACK | DOWN)
	vault(STONE, Vector3(u, spring, deep * 0.5), r, r + 0.35, deep, 0.0, PI, 6, 0.008, 0.0, UP | BACK)
	vault(BRONZE, Vector3(u, spring, -0.03), r - 0.10, r, 0.10, 0.0, PI, 8, 0.0, 0.015, BACK)
	for s: float in [-1.0, 1.0]: # the corners over the round top
		block(STONE, PackedVector3Array([Vector3(u + s * r * 0.55, high - 0.17, 0.02), Vector3(u + s * (r + 0.02), spring + 0.3, 0.02), Vector3(u + s * (r + 0.02), spring + 0.3, 0.3), Vector3(u + s * r * 0.55, high - 0.17, 0.3),
				Vector3(u + s * r * 0.55, high + 0.01, 0.02), Vector3(u + s * (r + 0.02), high + 0.01, 0.02), Vector3(u + s * (r + 0.02), high + 0.01, 0.3), Vector3(u + s * r * 0.55, high + 0.01, 0.3)]), 0.0, BACK)
	diamond(Vector3(u, high + 0.42, -0.06), 0.16)
	var at := Vector3(u, low + 0.02, deep * 0.44)
	niches.append([place * at, _turn_of()])
	match thing:
		"fire":
			bowl(at, 0.42, 0.55)
		"crystal":
			cluster(at, 0.75)
		"urn":
			urn(at, 0.95)


## The opening of a door in the wall: its lining through the wall, a frame with lit lines, a sign over it.
func doorway(u: float, y: float, size := DOOR) -> void:
	var a := size.x * 0.5
	var cut := 0.55
	var before := enter(Vector3(u, y, 0))
	for s: float in [-1.0, 1.0]:
		box(STONE, Vector3(s * (a + 0.2), size.y * 0.5, T * 0.5), Vector3(0.4, size.y, T + 0.1), 0.03, 0.0, BACK)
		var x := s * (a + 0.42)
		box(DARK, Vector3(x, 0.42, -0.22), Vector3(0.92, 0.84, 0.66), 0.045, 0.0, DOWN | BACK, PANEL, 0.06)
		taper(STONE, Vector3(x, 0.84, -0.17), Vector2(0.76, 0.52), Vector2(0.68, 0.44), size.y - 0.84, 0.04, DOWN | BACK)
		box(BRONZE, Vector3(x, 0.88, -0.2), Vector3(0.86, 0.10, 0.60), 0.02, 0.0, BACK)
		sheet(ENERGY, PackedVector3Array([Vector3(x - 0.06, 1.15, -0.445), Vector3(x - 0.06, size.y - 0.3, -0.42), Vector3(x + 0.06, size.y - 0.3, -0.42), Vector3(x + 0.06, 1.15, -0.445)]), Vector3.FORWARD)
		block(STONE, PackedVector3Array([Vector3(s * a, size.y - cut, -0.1), Vector3(s * (a + 0.05), size.y - cut, -0.1), Vector3(s * (a + 0.05), size.y - cut, T), Vector3(s * a, size.y - cut, T),
				Vector3(s * (a - cut), size.y, -0.1), Vector3(s * (a + 0.05), size.y, -0.1), Vector3(s * (a + 0.05), size.y, T), Vector3(s * (a - cut), size.y, T)]), 0.0, UP)
		solid_taper(Vector3(x, 0, 0.05), Vector2(0.98, 1.15), Vector2(0.86, 0.9), size.y + 0.6)
	box(DARK, Vector3(0, size.y + 0.36, -0.2), Vector3(size.x + 1.9, 0.72, 0.64), 0.05, 0.0, BACK, ANGLES)
	box(STONE, Vector3(0, size.y + 0.2, T * 0.5), Vector3(size.x, 0.4, T), 0.0, 0.0, UP | BACK)
	box(BRONZE, Vector3(0, size.y + 0.78, -0.22), Vector3(size.x + 2.1, 0.13, 0.78), 0.03, 0.0, BACK)
	band(BRONZE, PackedVector2Array([Vector2(-a, 0.0), Vector2(-a, size.y - cut), Vector2(-a + cut, size.y), Vector2(a - cut, size.y), Vector2(a, size.y - cut), Vector2(a, 0.0)]), -0.10, -0.10, 0.16, false, 0.02)
	_keystone(Vector3(0, size.y + 0.42, 0.1), 0.52, 0.72)
	for i in 2: # the sill
		box(PALE, Vector3((i - 0.5) * a, -0.15, T * 0.5), Vector3(a - 0.012, 0.3, T + 0.02), 0.02, 0.0, DOWN)
	solid(Vector3(0, -0.5, T * 0.5), Vector3(size.x + 0.4, 1.0, T))
	leave(before)


func _vault(w: float, d: float, h: float, rise: float, bay: float, how: Dictionary) -> void:
	var line_ := func(inside: float, count: int) -> PackedVector2Array:
		var list := PackedVector2Array()
		for i in count + 1:
			var t := PI * i / count
			list.append(Vector2(cos(t) * (w * 0.5 + 0.1 - inside), h + 0.24 + sin(t) * (rise - inside)))
		return list
	var skin: PackedVector2Array = line_.call(0.0, ROUND)
	var count := maxi(roundi(d / bay), 1)
	var wide := d / count
	for i in count:
		for half in 2:
			var z0 := wide * (i + half * 0.5) + 0.006
			var z1 := wide * (i + half * 0.5 + 0.5) - 0.006
			for k in ROUND:
				var a: Vector2 = skin[k]
				var b: Vector2 = skin[k + 1]
				var out := Vector2(b.y - a.y, a.x - b.x).normalized() * 0.3
				block(STONE if (k + half) % 4 != 1 else DARK, PackedVector3Array([Vector3(b.x, b.y, z0), Vector3(a.x, a.y, z0), Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1),
						Vector3(b.x + out.x, b.y + out.y, z0), Vector3(a.x + out.x, a.y + out.y, z0), Vector3(a.x + out.x, a.y + out.y, z1), Vector3(b.x + out.x, b.y + out.y, z1)]), 0.0, UP | AROUND, PANEL if (k + i) % 3 == 0 else PLAIN)
	for i in range(0, count + 1):
		var z := clampf(wide * i, 0.35, d - 0.35)
		band(STONE, line_.call(0.34, ROUND), 0.5, z, 0.74, false, 0.05)
		band(BRONZE, line_.call(0.40, ROUND), 0.12, z, 0.30, false, 0.02)
		ribs.append([z, w * 0.5 - 0.3, h, rise - 0.4])
	if not how.get("plain", false): # a beam along the top holds the ribs together
		box(DARK, Vector3(0, h + rise + 0.02, d * 0.5), Vector3(0.9, 0.44, d), 0.04, 0.0, UP | FRONT | BACK, ANGLES)


## Paving with an aisle of pale stone and a channel in its middle.
func paving(x0: float, x1: float, z0: float, z1: float, y := 0.0, how := {}) -> void:
	var path: bool = how.get("path", true) and x0 < -1.7 and x1 > 1.7
	var size := 2.2
	var strips := [[x0, x1]] if not path else [[x0, -1.55], [1.55, x1]]
	for strip: Array in strips:
		var across := maxi(roundi((strip[1] - strip[0]) / size), 1)
		var along := maxi(roundi((z1 - z0) / size), 1)
		var sx: float = (strip[1] - strip[0]) / across
		var sz := (z1 - z0) / along
		for i in across:
			for k in along:
				var x: float = strip[0] + sx * (i + 0.5)
				var z := z0 + sz * (k + 0.5)
				var look := STONE if (i + k) % 2 == 0 else (DARK if random(0, 1) < 0.24 else (PALE if random(0, 1) < 0.4 else STONE))
				if random(0, 1) < 0.22: # some are laid in halves
					for half in 2:
						box(look, Vector3(x, y - 0.1 + random(-0.012, 0.0), z + (half - 0.5) * sz * 0.5), Vector3(sx - 0.016, 0.2, sz * 0.5 - 0.016), 0.022, 0.0, DOWN, PLAIN)
				else:
					box(look, Vector3(x, y - 0.1 + random(-0.012, 0.0), z), Vector3(sx - 0.016, 0.2, sz - 0.016), 0.022, 0.0, DOWN, PANEL if (i * 3 + k) % 7 == 0 else PLAIN)
	if path:
		var count := maxi(roundi((z1 - z0) / 1.5), 1)
		var step := (z1 - z0) / count
		for k in count:
			for s: float in [-1.0, 1.0]:
				box(PALE, Vector3(s * 0.80, y - 0.1, z0 + step * (k + 0.5)), Vector3(1.22, 0.2, step - 0.014), 0.022, 0.0, DOWN)
		for s: float in [-1.0, 1.0]:
			box(BRONZE, Vector3(s * 1.48, y - 0.05, (z0 + z1) * 0.5), Vector3(0.11, 0.108, z1 - z0), 0.012, 0.0, DOWN | FRONT | BACK)
		channel(Vector3(0, y + 0.012, z0), Vector3(0, y + 0.012, z1), 0.16, 0.08)
	solid(Vector3((x0 + x1) * 0.5, y - 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.4, 1.0, z1 - z0 + 0.4))


## The same steps, but the feet follow their edges: the slope begins one step earlier and is level with the floor above before
## that begins. Otherwise the edge of the floor stops who walks up.
func stairs(at: Vector3, turn: float, width: float, count: int, deep: float, rise: float, cheeks := true) -> void:
	super(at, turn, width, count, deep, rise, cheeks)
	var before := enter(at, turn)
	var w := width * 0.5
	var high := rise * count
	var from := -deep * 1.1
	var to := deep * (count - 1.1)
	solid_wedge(PackedVector3Array([Vector3(-w, -0.3, from), Vector3(w, -0.3, from), Vector3(w, -0.3, deep * count + 0.1), Vector3(-w, -0.3, deep * count + 0.1),
			Vector3(-w, 0, from), Vector3(w, 0, from), Vector3(w, high, to), Vector3(-w, high, to), Vector3(w, high, deep * count + 0.1), Vector3(-w, high, deep * count + 0.1)]))
	leave(before)


# --- Lamps ------------------------------------------------------------------

func lamp(at: Vector3, color: Color, reach: float, strength := 1.0, flicker := false) -> void:
	lamps.append({ "at": place * at, "color": color, "reach": reach, "power": strength, "flicker": flicker })


## A bowl of bronze with a fire. `lit` false: only the bowl, for those that the player lights.
func bowl(at: Vector3, radius: float, high: float, lit := true, reach := 9.5) -> void:
	lathe(BRONZE, at, PackedVector2Array([Vector2(radius * 0.7, 0.0), Vector2(radius * 0.62, high * 0.10), Vector2(radius * 0.28, high * 0.30), Vector2(radius * 0.30, high * 0.52), Vector2(radius * 0.86, high * 0.76), Vector2(radius * 1.06, high), Vector2(radius * 0.92, high), Vector2(radius * 0.7, high * 0.86), Vector2(0.0, high * 0.84)]), 10)
	for i in 5: # coals
		var a := TAU * i / 5.0 + 0.4
		gem(EMBER if lit else DARK, at + Vector3(cos(a) * radius * 0.45, high * 0.93, sin(a) * radius * 0.45), radius * 0.26, radius * 0.4, Basis.from_euler(Vector3(a, a * 2.0, 0.7)), 5)
	if lit:
		var p := place * (at + Vector3(0, high * 0.9, 0))
		flames.append(Vector4(p.x, p.y, p.z, radius * 3.4))
		lamp(at + Vector3(0, high + radius * 1.0, -0.12), fire, reach, 1.0, true)


## A large brazier on three legs that stands on the floor.
func brazier(at: Vector3, high := 1.25, radius := 0.62, lit := true, reach := 12.0) -> void:
	ring(DARK, at, 0.05, radius * 1.25, -0.1, 0.10, 0.0, TAU, 6, 0.0, 0.03, DOWN | FRONT)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var way := Vector3(cos(a), 0, sin(a))
		pipe(BRONZE, PackedVector3Array([at + way * radius * 1.05 + Vector3(0, 0.1, 0), at + way * radius * 0.62 + Vector3(0, high * 0.45, 0), at + way * radius * 0.80 + Vector3(0, high * 0.95, 0)]), PackedFloat32Array([0.07, 0.05, 0.055]), 5)
	bowl(at + Vector3(0, high * 0.42, 0), radius, high * 0.58, lit, reach)
	solid_taper(at, Vector2(radius, radius) * 2.1, Vector2(radius, radius) * 1.7, high)


## Crystals that shine, in a cluster.
func cluster(at: Vector3, size := 1.0, look := CYAN, lit := true, reach := 8.0) -> void:
	for i in 6:
		var a := TAU * i / 6.0 + random(-0.3, 0.3)
		var lean := 0.0 if i == 0 else random(0.25, 0.6)
		var tall := size * (1.25 if i == 0 else random(0.45, 0.85))
		var turn := Basis(Vector3(cos(a), 0, sin(a)), lean)
		gem(look, at + (Vector3.ZERO if i == 0 else Vector3(-sin(a), 0, cos(a)) * -size * 0.26) + turn * Vector3(0, tall * 0.36, 0), size * (0.17 if i == 0 else 0.12), tall, turn)
	if lit:
		lamp(at + Vector3(0, size * 0.8, -0.15), energy, reach, 0.8)


func urn(at: Vector3, high := 1.0) -> void:
	var r := high * 0.34
	lathe(STONE, at, PackedVector2Array([Vector2(r * 0.6, 0), Vector2(r * 0.55, high * 0.06), Vector2(r * 1.0, high * 0.38), Vector2(r * 0.96, high * 0.58), Vector2(r * 0.42, high * 0.80), Vector2(r * 0.62, high * 0.96), Vector2(r * 0.5, high * 0.96), Vector2(r * 0.2, high * 0.8)]), 10)
	lathe(BRONZE, at + Vector3(0, high * 0.42, 0), PackedVector2Array([Vector2(r * 1.0, 0), Vector2(r * 1.07, high * 0.03), Vector2(r * 1.05, high * 0.09), Vector2(r * 0.98, high * 0.12)]), 10)


## A lamp on chains from the vault: a ring of bronze with crystals.
func chandelier(at: Vector3, top: float, radius := 1.3, fires := false) -> void:
	ring(BRONZE, at, radius * 0.88, radius, -0.09, 0.09, 0.0, TAU, 12, 0.0, 0.02, 0)
	ring(BRONZE, at, radius * 0.30, radius * 0.40, -0.06, 0.06, 0.0, TAU, 8, 0.0, 0.02, 0)
	for i in 4:
		var a := TAU * i / 4.0
		var way := Vector3(cos(a), 0, sin(a))
		chain(at + way * radius * 0.94, Vector3(at.x, top, at.z) + way * 0.1, 0.0, 0.035)
		pipe(BRONZE, PackedVector3Array([at + way * radius * 0.36, at + way * radius * 0.9]), PackedFloat32Array([0.04, 0.04]), 5)
		if fires:
			bowl(at + way * radius * 0.94 + Vector3(0, 0.05, 0), 0.24, 0.26, false)
			var p := place * (at + way * radius * 0.94 + Vector3(0, 0.28, 0))
			flames.append(Vector4(p.x, p.y, p.z, 0.75))
		else:
			gem(CYAN, at + way * radius * 0.94 + Vector3(0, -0.30, 0), 0.10, 0.62)
	gem(CYAN, at + Vector3(0, -0.35, 0), 0.2, 1.2)
	lamp(at + Vector3(0, -0.5, 0), fire if fires else energy, 13.0, 1.1, fires)


## Light that falls from an eye of bronze in the vault.
func eye(at: Vector3, floor_y: float, radius: float, color: Color, strength := 0.4) -> void:
	ring(BRONZE, at, radius, radius * 1.25, -0.16, 0.05, 0.0, TAU, 12, 0.0, 0.03, UP)
	ring(ENERGY, at, 0.02, radius, -0.05, 0.0, 0.0, TAU, 12, 0.0, 0.0, UP | AROUND)
	var tall := at.y - floor_y
	shafts.append({ "at": place * at, "wide": radius, "tall": tall, "color": color, "strength": strength })
	lamps.append({ "at": place * Vector3(at.x, at.y - 0.8, at.z), "color": color, "reach": tall * 1.5, "power": 0.9, "flicker": false, "still": true })
	lamps.append({ "at": place * Vector3(at.x, floor_y + 1.6, at.z), "color": color, "reach": 5.0 + radius, "power": 0.6, "flicker": false, "still": true })


# --- Soft shapes ------------------------------------------------------------

## A round shape: `profile` has distance from the axis and height, from below to above. Its colour grows lighter upwards.
func lathe(look: int, at: Vector3, profile: PackedVector2Array, sides := 10, turn := Basis.IDENTITY, wobble := 0.0) -> void:
	var h := _small if fine else _bulk
	var all := place * Transform3D(turn, at)
	var first := h.points.size()
	var color := Color(_rng.randf_range(0.02, 1.0), look / 255.0, 0.0, 0.0)
	var phase := random(0.0, TAU)
	var far := 0.0
	for i in profile.size():
		var before := profile[maxi(i - 1, 0)]
		var after := profile[mini(i + 1, profile.size() - 1)]
		var way := (after - before).normalized()
		if i > 0:
			far += profile[i].distance_to(profile[i - 1])
		for k in sides + 1:
			var a := TAU * (k % sides) / sides
			var r := profile[i].x * (1.0 + wobble * sin(a * 3.0 + phase) + wobble * 0.6 * sin(a * 5.0 - phase * 2.0))
			var out := Vector3(cos(a), 0, sin(a))
			h.points.append(all * (out * r + Vector3.UP * profile[i].y))
			h.normals.append((all.basis * (out * way.y - Vector3.UP * way.x)).normalized())
			h.tangents.append_array([0.0, 1.0, 0.0, -1.0])
			h.uvs.append(Vector2(TAU * k / sides * profile[i].x, float(i) / (profile.size() - 1) if look >= DUST else far))
			h.colors.append(color)
			h.edges.append_array([1.0, 1.0, 1.0, 1.0])
	for i in profile.size() - 1:
		for k in sides:
			var a := first + i * (sides + 1) + k
			h.add([a, a + sides + 1, a + sides + 2, a, a + sides + 2, a + 1])


## A heap of sand, snow or petals: highest at `at`, flat at its edge. `cut` leaves away what lies beyond a wall there:
## planes (normal, distance) in the room.
func heap(at: Vector3, wide: Vector2, high: float, look := DUST, turn := 0.0, rough := 0.18) -> void:
	var h := _small if fine else _bulk
	var all := place * Transform3D(Basis(Vector3.UP, turn), at)
	var first := h.points.size()
	var color := Color(_rng.randf_range(0.02, 1.0), look / 255.0, 0.0, 0.0)
	var rings := 5
	var sides := 14
	var bumps := [random(0, TAU), random(0, TAU), random(0, TAU)]
	var height := func(p: Vector2) -> float:
		var r := p.length()
		return high * pow(maxf(1.0 - r, 0.0), 1.35) * (1.0 + rough * sin(p.x * 5.0 + bumps[0]) + rough * sin(p.y * 6.0 + bumps[1])) - (0.05 if r > 0.98 else 0.0)
	for i in rings + 1:
		for k in sides:
			var r := float(i) / rings
			var a := TAU * k / sides
			var edge := 1.0 + 0.16 * sin(a * 3.0 + bumps[2]) + 0.10 * sin(a * 5.0 + bumps[0])
			var p := Vector2(cos(a), sin(a)) * r
			var here := Vector3(p.x * wide.x * edge, height.call(p), p.y * wide.y * edge)
			var e := 0.08
			var slope := Vector3((height.call(p - Vector2(e, 0)) - height.call(p + Vector2(e, 0))) / (2.0 * e * wide.x), 1.0, (height.call(p - Vector2(0, e)) - height.call(p + Vector2(0, e))) / (2.0 * e * wide.y))
			h.points.append(all * here)
			h.normals.append((all.basis * slope).normalized())
			h.tangents.append_array([1.0, 0.0, 0.0, -1.0])
			h.uvs.append(Vector2(0, 1.0 - r * 0.6))
			h.colors.append(color)
			h.edges.append_array([1.0, 1.0, 1.0, 1.0])
	for i in rings:
		for k in sides:
			var a := first + i * sides + k
			var b := first + i * sides + (k + 1) % sides
			h.add([a, a + sides, b + sides, a, b + sides, b])


## A pipe with a gradient from dark to light along its way: stems, ribs, coral.
func limb(look: int, points: PackedVector3Array, radii: PackedFloat32Array, sides := 7) -> void:
	var h := _small if fine else _bulk
	var first := h.points.size()
	pipe(look, points, radii, sides)
	for i in range(first, h.points.size()):
		h.uvs[i] = Vector2(h.uvs[i].x, float((i - first) / (sides + 1)) / maxf(points.size() - 1, 1.0))


# --- Light in the mesh ------------------------------------------------------

const BRIGHT := 1.15 ## light above this is held back


## Works out what all lamps give at each point. Comes last, before the meshes are made.
func bake(ambient := Color(0, 0, 0)) -> void:
	var stone: Color = Looks.PLACES[biome][0] if Looks.PLACES.has(biome) else Color.WHITE
	var gain := 3.3 / pow(clampf(stone.get_luminance(), 0.45, 1.1), 1.4) # dark stone needs more light
	for h: Heap in [_bulk, _small]:
		var lights := PackedFloat32Array()
		lights.resize(h.points.size() * 3)
		var fresh := PackedVector3Array()
		var reach := PackedFloat32Array()
		var tints := PackedVector3Array()
		for one in lamps:
			fresh.append(one["at"])
			reach.append(one["reach"])
			var c: Color = one["color"]
			var tone := Vector3(c.r * c.r, c.g * c.g, c.b * c.b) # squared: about linear
			tints.append(tone.lerp(Vector3.ONE * (tone.x + tone.y + tone.z) / 3.0, 0.42) * float(one["power"]) * gain)
		var count := fresh.size()
		var last := Vector3.INF
		var last_up := Vector3.ZERO
		var sum := Vector3.ZERO
		for i in h.points.size():
			var up := h.normals[i]
			if up == Vector3.ZERO:
				continue
			var at := h.points[i]
			if at != last or up != last_up:
				last = at
				last_up = up
				sum = Vector3(ambient.r, ambient.g, ambient.b) * gain / 3.3
				for k in count:
					var way := fresh[k] - at
					var r := reach[k]
					var far := way.length_squared()
					if far > r * r:
						continue
					var fade := 1.0 - far / (r * r)
					var facing := (way.dot(up) / sqrt(far + 0.04)) * 0.8 + 0.2
					if facing > 0.0:
						sum += tints[k] * (fade * fade * facing / (0.55 + far * 0.05))
			var most := maxf(sum.x, maxf(sum.y, sum.z))
			var soft := (BRIGHT + (most - BRIGHT) * 0.28) / most if most > BRIGHT else 1.0 # nothing beside a lamp turns white
			lights[i * 3] = sum.x * soft
			lights[i * 3 + 1] = sum.y * soft
			lights[i * 3 + 2] = sum.z * soft
		h.lights = lights


func _finish(h: Heap) -> ArrayMesh:
	if h.lights.is_empty():
		return super(h)
	var simpler := {}
	if not h.flat.is_empty() and h.flat.size() < h.indices.size():
		simpler[LOD_FLAT] = h.flat
		if not h.rough.is_empty() and h.rough.size() < h.flat.size():
			simpler[LOD_ROUGH] = h.rough
	var arrays := h.arrays()
	arrays[Mesh.ARRAY_CUSTOM1] = h.lights
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], simpler,
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return result
