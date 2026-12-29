extends "res://scripts/ancient/kit.gd"
## What the ruins of all five islands share, made from the modules of the kit: the court with its channels, the way in
## with its gate, the cradle of the core with its six claws, the reset stone and the niche of the relic.

const FLAT := DOWN | AROUND ## only its top is seen


## The turn with which something at `at` looks to the middle of the court.
static func inward(at: Vector3) -> float:
	return atan2(at.x, at.z)


## A place at `angle` from the back of the court.
static func around(angle: float, radius: float, y := 0.0) -> Vector3:
	return Vector3(sin(angle) * radius, y, cos(angle) * radius)


## The round floor, level at 0. A channel runs from its middle to each of the `ports`.
func court(radius: float, ports: Array) -> void:
	for half in 2:
		var plate := PackedVector3Array()
		for y: float in [-0.5, 0.0]:
			for c: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				plate.append(Vector3(c[0] * radius * 0.72, y, c[1] * radius * 0.72).rotated(Vector3.UP, PI * 0.25 * half))
		solid_wedge(plate)
	ring(DARK, Vector3.ZERO, 0.2, radius + 0.1, -0.3, -0.045, 0.0, TAU, 16, 0.0, 0.0, FLAT)
	socket(Vector3(0, 0.004, 0), 0.62)
	ring(PALE, Vector3.ZERO, 0.62, 1.50, -0.2, 0.0, 0.0, TAU, 8, 0.012, 0.022, DOWN, PANEL)
	ring(BRONZE, Vector3.ZERO, 1.50, 1.68, -0.2, 0.004, 0.0, TAU, 24, 0.0, 0.0, FLAT)
	ring(STONE, Vector3.ZERO, 1.70, 3.60, -0.2, 0.0, 0.13, TAU + 0.13, 12, 0.012, 0.025)
	for i in 18:
		ring(DARK if i % 3 != 0 else STONE, Vector3.ZERO, 3.62, 5.80, -0.2, 0.0, TAU * i / 18.0, TAU * (i + 1) / 18.0, 1, 0.012, 0.025, DOWN, SIGN if i % 3 == 0 else PLAIN)
	ring(BRONZE, Vector3.ZERO, 5.82, 5.96, -0.2, 0.006, 0.0, TAU, 32, 0.0, 0.0, FLAT)
	ring(ENERGY, Vector3.ZERO, 5.96, 6.20, -0.2, -0.002, 0.0, TAU, 32, 0.0, 0.0, FLAT)
	ring(BRONZE, Vector3.ZERO, 6.20, 6.34, -0.2, 0.006, 0.0, TAU, 32, 0.0, 0.0, FLAT)
	ring(STONE, Vector3.ZERO, 6.36, 8.25, -0.2, 0.0, 0.06, TAU + 0.06, 24, 0.014, 0.028, DOWN, PANEL)
	ring(BRONZE, Vector3.ZERO, 8.27, 8.42, -0.2, 0.004, 0.0, TAU, 24, 0.0, 0.0, FLAT)
	ring(PALE, Vector3.ZERO, 8.44, radius + 0.35, -0.35, -0.006, 0.0, TAU, 32, 0.014, 0.03, DOWN | FRONT, PLAIN, 0.03, 0.12)
	for port: Vector3 in ports:
		var way := Vector3(port.x, 0, port.z).normalized()
		var side := way.cross(Vector3.UP) * 0.0
		channel(way * 1.68 + side + Vector3.UP * 0.02, way * 5.82 + side + Vector3.UP * 0.02, 0.15, 0.07)
		channel(way * 6.34 + Vector3.UP * 0.02, way * minf(Vector2(port.x, port.z).length(), radius + 0.3) + Vector3.UP * 0.02, 0.15, 0.07)
		if Vector2(port.x, port.z).length() > radius + 0.5:
			var far := Vector2(port.x, port.z).length()
			channel(way * (radius + 0.3) + Vector3.UP * 0.02, way * far + Vector3.UP * minf(port.y + 0.01, 0.02), 0.15, 0.07)


## Paved ground around something that stands beside the court.
func dais(at: Vector3, radius: float, turn := 0.0) -> void:
	ring(PALE, at, radius * 0.45, radius, -0.35, 0.02, turn, turn + TAU, 8, 0.012, 0.035, DOWN, PLAIN, 0.04, 0.1)
	ring(BRONZE, at, radius * 0.36, radius * 0.45, -0.2, 0.024, turn, turn + TAU, 8, 0.0, 0.0, FLAT)
	ring(DARK, at, radius * 0.06, radius * 0.36, -0.2, 0.016, turn, turn + TAU, 8, 0.0, 0.0, FLAT)


## The way in: two large tiles and a gate over them. `foot` is the ground below the gate.
func way_in(foot: float, how := {}) -> void:
	tile(Vector3(0, 0.0, -10.35), 2.9)
	tile(Vector3(0, 0.0, -13.25), 2.9)
	# The ground may lie a little lower beside the tiles: sloping sides, so that nobody stops at their edge.
	solid_wedge(PackedVector3Array([Vector3(-3.3, -1.4, -18.2), Vector3(3.3, -1.4, -18.2), Vector3(3.3, -1.4, -8.7), Vector3(-3.3, -1.4, -8.7),
			Vector3(-1.55, 0, -14.75), Vector3(1.55, 0, -14.75), Vector3(1.55, 0, -8.7), Vector3(-1.55, 0, -8.7)]))
	arch(Vector3(0, foot, -12.3), 3.9, 4.0, 0.0, how)


## The steps and the foot of the core, with an open cradle on it.
func core(at: Vector3) -> void:
	var before := enter(at)
	tier(Vector3.ZERO, 3.06, -0.5, 0.30, 8, { "inner": 2.0, "per": 2 })
	tier(Vector3.ZERO, 2.42, 0.2, 0.60, 8, { "inner": 0.9, "carve": RUNES })
	solid_disc(Vector3.ZERO, 2.95, -0.6, 0.30)
	solid_disc(Vector3.ZERO, 2.35, 0.2, 0.60)
	ring(STONE, Vector3.ZERO, 0.5, 1.20, 0.55, 1.02, PI / 8.0, TAU + PI / 8.0, 8, 0.008, 0.035, DOWN | FRONT, PLAIN, 0.14)
	ring(BRONZE, Vector3.ZERO, 0.60, 1.12, 1.01, 1.12, PI / 8.0, TAU + PI / 8.0, 8, 0.0, 0.025, DOWN)
	socket(Vector3(0, 1.13, 0), 0.62)
	solid_disc(Vector3.ZERO, 1.05, 0.6, 1.15, 8)
	for i in 3: # channels that leave the cradle on three sides
		var turn: float = [PI * 0.5, PI, -PI * 0.5][i] + PI
		var here := enter(Vector3.ZERO, turn)
		sheet(ENERGY, PackedVector3Array([Vector3(-0.11, 0.62, -1.135), Vector3(-0.11, 0.98, -1.03), Vector3(0.11, 0.98, -1.03), Vector3(0.11, 0.62, -1.135)]), Vector3(0, 0.3, -1))
		channel(Vector3(0, 0.62, -1.15), Vector3(0, 0.62, -2.05), 0.2, 0.08)
		channel(Vector3(0, 0.32, -2.28), Vector3(0, 0.32, -2.68), 0.2, 0.08)
		leave(here)
	for s: float in [-1.0, 1.0]: # low walls that lean on the second tier
		for back in 2:
			var turn := s * (0.62 + back * 1.5)
			var here := enter(Vector3.ZERO, turn)
			block(STONE, PackedVector3Array([Vector3(-0.28, 0.28, -2.98), Vector3(0.28, 0.28, -2.98), Vector3(0.28, 0.28, -1.5), Vector3(-0.28, 0.28, -1.5),
					Vector3(-0.24, 0.42, -2.92), Vector3(0.24, 0.42, -2.92), Vector3(0.24, 1.02, -1.4), Vector3(-0.24, 1.02, -1.4)]), 0.035, DOWN, PLAIN, 0.1)
			for x: float in [-0.21, 0.21]:
				block(BRONZE, PackedVector3Array([Vector3(x - 0.055, 0.40, -2.95), Vector3(x + 0.055, 0.40, -2.95), Vector3(x + 0.055, 1.00, -1.4), Vector3(x - 0.055, 1.00, -1.4),
						Vector3(x - 0.055, 0.47, -2.95), Vector3(x + 0.055, 0.47, -2.95), Vector3(x + 0.055, 1.07, -1.4), Vector3(x - 0.055, 1.07, -1.4)]), 0.015, DOWN)
			leave(here)
	stairs(Vector3(0, 0, -3.7), 0.0, 1.8, 3, 0.45, 0.2)
	leave(before)


## One of the claws around the fragment. It stands at +z and turns about its foot.
func claw(size := 1.0) -> void:
	# distance from the middle of the cradle, height, half width, thickness
	var line_ := [[0.40, 0.0, 0.36, 0.32], [0.70, 0.46, 0.42, 0.34], [0.84, 0.98, 0.32, 0.28], [0.62, 1.48, 0.17, 0.20], [0.40, 1.78, 0.06, 0.10]]
	for i in line_.size() - 1:
		var a: Array = line_[i]
		var b: Array = line_[i + 1]
		var corners := PackedVector3Array()
		for p: Array in [a, b]:
			for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0.72, 1), Vector2(-0.72, 1)]:
				corners.append(Vector3(c.x * p[2], p[1], p[0] + c.y * p[3]) * size)
		block(STONE if i < 3 else BRONZE, corners, 0.03 * size, DOWN if i > 0 else 0)
		if i < 3:
			for s: float in [-1.0, 1.0]: # bronze along the outer edges, and light between them
				var edge := PackedVector3Array()
				for p: Array in [a, b]:
					for c: Vector2 in [Vector2(0.50, 0.93), Vector2(0.80, 0.80), Vector2(0.84, 1.1), Vector2(0.50, 1.16)]:
						edge.append(Vector3(s * c.x * p[2], p[1], p[0] + c.y * p[3]) * size)
				block(BRONZE, edge, 0.012 * size, DOWN | UP)
			var x := 0.20
			sheet(ENERGY, PackedVector3Array([Vector3(-x * a[2], a[1], a[0] + a[3] + 0.012) * size, Vector3(-x * b[2], b[1], b[0] + b[3] + 0.012) * size,
					Vector3(x * b[2], b[1], b[0] + b[3] + 0.012) * size, Vector3(x * a[2], a[1], a[0] + a[3] + 0.012) * size]), Vector3(0, 0.0, 1))


func reset_stone() -> void:
	pedestal(Vector3(0, -0.05, 0), 0.92, 0.52)
	socket(Vector3(0, 0.92, 0), 0.17)


## The niche of a relic; it looks to -z. Its lid is niche_lid().
func niche() -> void:
	box(STONE, Vector3(0, 0.12, 0), Vector3(1.75, 0.76, 1.5), 0.045, 0.0, DOWN, PLAIN, 0.14)
	for x: float in [-0.60, 0.60]:
		box(STONE, Vector3(x, 1.03, 0), Vector3(0.34, 1.12, 1.12), 0.035, 0.0, DOWN)
		box(BRONZE, Vector3(x, 1.03, -0.57), Vector3(0.12, 1.12, 0.06), 0.012, 0.0, DOWN | UP | BACK)
	box(DARK, Vector3(0, 1.03, 0.46), Vector3(0.9, 1.12, 0.2), 0.0, 0.0, DOWN | UP | BACK)
	box(BRONZE, Vector3(0, 1.62, 0), Vector3(1.66, 0.10, 1.30), 0.025)
	box(STONE, Vector3(0, 1.80, 0), Vector3(1.78, 0.30, 1.42), 0.05, 0.0, DOWN, ANGLES, 0.16)
	taper(STONE, Vector3(0, 1.94, 0), Vector2(1.3, 1.0), Vector2(0.7, 0.5), 0.24, 0.04, DOWN, PLAIN, Vector3.ZERO, 0.2)
	diamond(Vector3(0, 1.80, -0.73), 0.14)
	tuft(Vector3(0.35, 1.97, -0.3), 0.35, 14)


func niche_lid() -> void:
	box(DARK, Vector3.ZERO, Vector3(0.84, 1.10, 0.14), 0.02, 0.0, 0, PANEL)
	diamond(Vector3(0, 0.05, -0.09), 0.22)


## A round basin with a stone rim. The water is not part of it.
func basin(at: Vector3, radius: float, high := 0.34) -> void:
	ring(STONE, at, radius - 0.12, radius + 0.36, -0.4, high - 0.08, 0.2, TAU + 0.2, maxi(int(radius * 7.0), 8), 0.010, 0.04, DOWN, PANEL, 0.06, 0.14)
	ring(BRONZE, at, radius - 0.08, radius + 0.14, high - 0.10, high, 0.2, TAU + 0.2, maxi(int(radius * 7.0), 8), 0.0, 0.02, DOWN)
	ring(DARK, at, radius * 0.1, radius, -0.3, -0.02, 0.0, TAU, 8, 0.0, 0.0, FLAT)


## A beam between the tops of two pillars.
func lintel(from: Vector3, to: Vector3, high := 0.55, deep := 0.9, over := 0.4) -> void:
	var way := (to - from).normalized()
	var turn := atan2(-way.z, way.x)
	var long := from.distance_to(to) + over * 2.0
	var before := enter((from + to) * 0.5, turn)
	for i in 2:
		box(STONE, Vector3((i - 0.5) * long * 0.5, high * 0.5, 0), Vector3(long * 0.5 - 0.012, high, deep), 0.045, 0.0, 0, ANGLES, 0.05)
	coping(Vector3(0, high + 0.05, 0), long + 0.06, deep * 1.16, 0.12, 0.14)
	solid(Vector3(0, high * 0.5, 0), Vector3(long, high, deep))
	leave(before)
