extends RefCounted
## How the dishes look: their icons, what is seen in the hand, and the pot and the skewer over the fire. Also the icons
## for what a meal does. The names are those of data/items.json, data/cooking.json and data/survival.json.

const Props = preload("res://scripts/world/world_props.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const PALM := Vector3(0, -0.075, -0.075) ## up is up the arm, as in world_props.gd in_hand()
const WOOD := Color(0.62, 0.40, 0.22, 0.0)
const CLAY := Color(0.42, 0.50, 0.62, 0.0)
const MEAT := Color(0.72, 0.36, 0.18, 0.0)
const CRUST := Color(0.42, 0.17, 0.09, 0.0)
const BONE := Color(0.98, 0.93, 0.80, 0.0)
const HONEY := Color(1.0, 0.72, 0.20, 0.0)
const RED := Color(1.0, 0.38, 0.40, 0.0)
const ORANGE := Color(1.0, 0.62, 0.24, 0.0)
const GREEN := Color(0.40, 0.78, 0.46, 0.0)
const GLOW := Color(0.30, 0.96, 0.90, 0.0)
const VIOLET := Color(0.70, 0.50, 1.0, 0.0)
const PETAL := Color(1.0, 0.58, 0.78, 0.0)
const IRON := Color(0.24, 0.25, 0.33, 0.0)

static var _models := {}


## Makes all of this known to the game.
static func enter() -> void:
	for id: String in ART:
		Style.more_art[id] = ART[id]
	for id: String in ["roast_meat", "fruit_skewer", "baked_fruit", "honey_roast", "hearty_stew", "berry_tea", "sky_feast", "glowcap_soup", "amber_tea", "tide_broth"]:
		Props.hand_models[id] = in_hand.bind(id)


static func _finish(b: MeshBuilder, id: String) -> Mesh:
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("feather"))
	_models[id] = mesh
	return mesh


## A round body from a profile of [height, radius] around a point. The profile may turn back down on the inside, as in a cup
## (tube() would twist there and close the opening).
static func _turned(b: MeshBuilder, at: Vector3, profile: Array, low: Color, high: Color, sides := 14) -> void:
	var first := b.verts.size()
	for i in profile.size():
		var before: Array = profile[maxi(i - 1, 0)]
		var after: Array = profile[mini(i + 1, profile.size() - 1)]
		var slope := Vector2(float(after[0]) - float(before[0]), float(before[1]) - float(after[1])).normalized()
		var color := low.lerp(high, float(i) / (profile.size() - 1))
		for s in sides + 1:
			var angle := TAU * (s % sides) / sides
			var out := Vector3(cos(angle), 0, sin(angle))
			b.add(at + Vector3.UP * float(profile[i][0]) + out * float(profile[i][1]), (out * slope.x + Vector3.UP * slope.y).normalized(), color, Vector2(float(s) / sides, float(profile[i][0])), Vector2(0.0, 1.0))
		if i > 0:
			b.join_rows(first + (i - 1) * (sides + 1), first + i * (sides + 1), sides)


static func _bar(b: MeshBuilder, from: Vector3, to: Vector3, radius: float, low: Color, high: Color, sides := 7) -> void:
	b.tube(PackedVector3Array([from, from.lerp(to, 0.001), from.lerp(to, 0.999), to]), PackedFloat32Array([0.0, radius, radius, 0.0]), sides, low, high)


static func _ball(b: MeshBuilder, at: Vector3, size: Vector3, color: Color, rings := 6, sides := 10) -> void:
	b.ball(at, size, rings, sides, color.lightened(0.12), color.darkened(0.28))


static func _bowl(b: MeshBuilder, at: Vector3, wide: float, soup: Color) -> void:
	_turned(b, at, [[-0.050, 0.0], [-0.049, wide * 0.55], [-0.020, wide * 0.88], [0.022, wide], [0.028, wide * 0.94], [0.014, wide * 0.90]], CLAY.darkened(0.25), CLAY.lightened(0.2))
	_turned(b, at, [[0.010, wide * 0.92], [0.014, wide * 0.6], [0.016, 0.0]], soup, soup.lightened(0.12))


static func _haunch(b: MeshBuilder, at: Vector3, color: Color) -> void:
	_bar(b, at + Vector3(0, -0.085, 0), at + Vector3(0, 0.02, 0), 0.013, BONE, BONE)
	for x: float in [-0.012, 0.012]:
		_ball(b, at + Vector3(x, -0.090, 0), Vector3.ONE * 0.017, BONE, 5, 8)
	_ball(b, at + Vector3(0, 0.055, 0), Vector3(0.060, 0.072, 0.054), color, 8, 12)


static func in_hand(id: String) -> Mesh:
	if _models.has(id):
		return _models[id]
	var b := MeshBuilder.new()
	var at := PALM
	match id:
		"roast_meat":
			_haunch(b, at, MEAT)
			for i in 3: # stripes all around, where it lay over the flames
				var points := PackedVector3Array()
				var radii := PackedFloat32Array()
				for k in 17:
					var angle := TAU * k / 16.0
					var y := -0.026 + 0.027 * i + 0.010 * sin(angle)
					var wide := sqrt(1.0 - pow(y / 0.072, 2.0))
					points.append(at + Vector3(0.060 * wide * cos(angle), 0.055 + y, 0.054 * wide * sin(angle)))
					radii.append(0.0055)
				b.tube(points, radii, 5, CRUST, CRUST)
		"honey_roast":
			_haunch(b, at, Color(0.86, 0.46, 0.14, 0.0))
			_ball(b, at + Vector3(0, 0.092, 0), Vector3(0.048, 0.036, 0.044), HONEY)
			for spot: Array in [[0.4, 0.050], [2.2, 0.036], [4.1, 0.056], [5.3, 0.040]]:
				var out := Vector3(cos(spot[0]), 0, sin(spot[0]))
				_ball(b, at + out * 0.050 + Vector3.UP * float(spot[1]), Vector3(0.013, 0.026, 0.013), HONEY, 5, 8)
		"fruit_skewer":
			_bar(b, at + Vector3(0, -0.11, 0), at + Vector3(0, 0.21, 0), 0.006, WOOD, WOOD.lightened(0.2))
			for i in 5:
				_ball(b, at + Vector3(0, 0.015 + 0.040 * i, 0), Vector3(0.031, 0.023, 0.031), [RED, ORANGE, GREEN, RED, ORANGE][i])
		"baked_fruit":
			_bowl(b, at, 0.068, HONEY.darkened(0.12))
			for i in 4:
				var angle := TAU * i / 4.0
				var spot := at + (Vector3(cos(angle), 0, sin(angle)) * 0.031 if i < 3 else Vector3.UP * 0.026) + Vector3.UP * 0.028
				_ball(b, spot, Vector3(0.028, 0.025, 0.028), [ORANGE.darkened(0.15), RED.darkened(0.1), ORANGE, RED][i])
			_ball(b, at + Vector3(0, 0.076, 0), Vector3(0.019, 0.010, 0.019), HONEY, 5, 8)
		"hearty_stew":
			_bowl(b, at, 0.076, Color(0.66, 0.30, 0.13, 0.0))
			for spot: Array in [[0.3, MEAT], [1.7, ORANGE], [2.9, GREEN], [4.0, MEAT], [5.2, RED]]:
				_ball(b, at + Vector3(cos(spot[0]) * 0.040, 0.020, sin(spot[0]) * 0.040), Vector3(0.018, 0.012, 0.018), spot[1], 5, 8)
			_bar(b, at + Vector3(0.02, 0.012, 0.0), at + Vector3(0.095, 0.085, 0.01), 0.007, WOOD, WOOD.lightened(0.15))
		"berry_tea":
			_turned(b, at, [[-0.060, 0.0], [-0.059, 0.036], [-0.010, 0.046], [0.040, 0.050], [0.044, 0.045], [0.026, 0.043]], CLAY.darkened(0.2), CLAY.lightened(0.25))
			_turned(b, at, [[0.024, 0.045], [0.027, 0.0]], Color(0.90, 0.32, 0.42, 0.0), Color(0.98, 0.48, 0.50, 0.0))
			for i in 6: # the handle
				var from := -1.25 + 0.42 * i
				_bar(b, at + Vector3(0.044 + 0.030 * cos(from), 0.030 * sin(from) - 0.004, 0), at + Vector3(0.044 + 0.030 * cos(from + 0.44), 0.030 * sin(from + 0.44) - 0.004, 0), 0.007, CLAY, CLAY, 6)
			b.blade(at + Vector3(0.0, 0.028, 0), Vector3(0.5, 0.35, -0.3).normalized(), Vector3.UP, 0.055, 0.030, GREEN, Vector3.UP, 0.0, 1.0)
		"sky_feast":
			_turned(b, at, [[-0.030, 0.0], [-0.029, 0.060], [-0.010, 0.105], [-0.004, 0.105], [-0.010, 0.085], [-0.011, 0.0]], WOOD.darkened(0.1), WOOD.lightened(0.25), 18)
			_ball(b, at + Vector3(-0.022, 0.030, 0.010), Vector3(0.056, 0.044, 0.044), Color(0.84, 0.44, 0.16, 0.0), 7, 12)
			_bar(b, at + Vector3(-0.070, 0.030, 0.010), at + Vector3(-0.115, 0.052, 0.012), 0.010, BONE, BONE)
			_ball(b, at + Vector3(-0.118, 0.054, 0.012), Vector3.ONE * 0.016, BONE, 5, 8)
			for spot: Array in [[Vector3(0.050, 0.014, -0.030), RED], [Vector3(0.062, 0.014, 0.018), ORANGE], [Vector3(0.036, 0.014, 0.054), RED], [Vector3(0.048, 0.042, -0.002), GREEN]]:
				_ball(b, at + spot[0], Vector3.ONE * 0.026, spot[1])
			b.blade(at + Vector3(-0.02, 0.066, 0.01), Vector3(0.5, 0.7, -0.4).normalized(), Vector3.UP, 0.055, 0.030, GREEN, Vector3.UP, 0.0, 1.0)
		"glowcap_soup":
			_bowl(b, at, 0.074, Color(0.20, 0.72, 0.74, 0.0))
			for spot: Array in [[0.4, 0.036, 0.030, GLOW], [2.5, 0.040, 0.024, VIOLET], [4.4, 0.034, 0.027, GLOW]]: # caps that swim in it
				var foot := at + Vector3(cos(spot[0]) * float(spot[1]), 0.016, sin(spot[0]) * float(spot[1]))
				_bar(b, foot, foot + Vector3.UP * 0.022, 0.008, BONE, BONE)
				_turned(b, foot, [[0.018, 0.0], [0.016, float(spot[2])], [0.026, float(spot[2]) * 0.92], [0.042, float(spot[2]) * 0.5], [0.047, 0.0]], (spot[3] as Color).lightened(0.35), spot[3], 12)
		"amber_tea":
			_turned(b, at, [[-0.060, 0.0], [-0.059, 0.030], [-0.050, 0.034], [-0.020, 0.046], [0.040, 0.054], [0.044, 0.049], [0.026, 0.046]], Color(0.90, 0.84, 0.78, 0.0), Color(1.0, 0.95, 0.88, 0.0))
			_turned(b, at, [[0.034, 0.050], [0.038, 0.0]], HONEY.darkened(0.1), HONEY)
			for i in 5: # petals on it
				var turn := TAU * i / 5.0
				b.blade(at + Vector3(0, 0.040, 0), Vector3(cos(turn), 0.30, sin(turn)).normalized(), Vector3.UP, 0.040, 0.026, PETAL.lightened(0.12 * (i % 2)), Vector3.UP, 0.0, 1.0)
			_ball(b, at + Vector3(0, 0.046, 0), Vector3.ONE * 0.009, HONEY, 5, 8)
		"tide_broth":
			_bowl(b, at, 0.076, Color(0.30, 0.66, 0.70, 0.0))
			for spot: Array in [[0.3, MEAT.lightened(0.15)], [1.9, RED], [3.3, MEAT.lightened(0.15)], [4.9, GREEN]]:
				_ball(b, at + Vector3(cos(spot[0]) * 0.040, 0.020, sin(spot[0]) * 0.040), Vector3(0.018, 0.012, 0.018), spot[1], 5, 8)
			for i in 3: # grains of prism salt at the rim
				var turn := 3.6 + i * 0.55
				_bar(b, at + Vector3(cos(turn) * 0.040, 0.010, sin(turn) * 0.040), at + Vector3(cos(turn) * 0.050, 0.062, sin(turn) * 0.050), 0.008, [Color(1.0, 0.72, 0.90, 0.0), Color(0.72, 0.90, 1.0, 0.0), Color(1.0, 0.95, 0.70, 0.0)][i], Color(1, 1, 1, 0), 5)
	return _finish(b, id)


## What stands over a campfire: "pot" or "skewer".
static func over_fire(kind: String) -> Mesh:
	if _models.has(kind):
		return _models[kind]
	var b := MeshBuilder.new()
	if kind == "pot":
		var top := Vector3(0, 1.52, 0)
		for i in 3:
			var angle := TAU * i / 3.0 + 0.5
			var foot := Vector3(cos(angle) * 0.72, 0.0, sin(angle) * 0.72)
			_bar(b, foot, top + (top - foot) * 0.07, 0.030, WOOD.darkened(0.35), WOOD)
		_ball(b, top, Vector3(0.065, 0.055, 0.065), Color(0.82, 0.68, 0.42, 0.0), 5, 9)
		_bar(b, top, Vector3(0, 1.17, 0), 0.010, IRON, IRON, 5)
		for side: float in [-1.0, 1.0]:
			_bar(b, Vector3(0, 1.18, 0), Vector3(0.235 * side, 0.94, 0), 0.010, IRON, IRON, 5)
		_turned(b, Vector3.ZERO, [[0.56, 0.0], [0.565, 0.15], [0.64, 0.25], [0.78, 0.28], [0.91, 0.235], [0.95, 0.26], [0.965, 0.24], [0.92, 0.215]], IRON.darkened(0.3), IRON.lightened(0.18), 18)
		_turned(b, Vector3.ZERO, [[0.915, 0.225], [0.925, 0.12], [0.93, 0.0]], Color(0.72, 0.34, 0.14, 0.0), Color(0.86, 0.46, 0.20, 0.0), 18)
		for spot: Array in [[0.4, MEAT], [2.3, ORANGE], [4.2, RED]]:
			_ball(b, Vector3(cos(spot[0]) * 0.12, 0.93, sin(spot[0]) * 0.12), Vector3(0.05, 0.03, 0.05), spot[1])
	else:
		for side: float in [-1.0, 1.0]: # forked sticks
			_bar(b, Vector3(0.74 * side, 0, 0), Vector3(0.70 * side, 0.92, 0), 0.032, WOOD.darkened(0.35), WOOD)
			for z: float in [-0.08, 0.08]:
				_bar(b, Vector3(0.703 * side, 0.86, 0), Vector3(0.70 * side, 1.02, z), 0.022, WOOD.darkened(0.2), WOOD)
		_bar(b, Vector3(-0.90, 0.93, 0), Vector3(0.90, 0.93, 0), 0.016, WOOD.darkened(0.1), WOOD.lightened(0.2))
		for i in 5:
			_ball(b, Vector3(-0.30 + 0.15 * i, 0.93, 0), Vector3(0.085, 0.10, 0.10), [MEAT, RED, MEAT.lightened(0.1), ORANGE, MEAT][i], 7, 11)
	return _finish(b, kind)


const ART := {
	"roast_meat": '''
<path d="M38 38 L52 52" stroke="#5a3115" stroke-width="11" stroke-linecap="round"/><path d="M38 38 L52 52" stroke="#fff0d4" stroke-width="6" stroke-linecap="round"/><circle cx="56" cy="50" r="5" fill="#fff0d4" stroke="#5a3115" stroke-width="2.500"/><circle cx="50" cy="56" r="5" fill="#fff0d4" stroke="#5a3115" stroke-width="2.500"/>
<path d="M7 22 Q8 5 26 5 Q46 8 46 28 Q46 45 31 45 Q9 43 7 22Z" fill="#b5602c" stroke="#4a210f" stroke-width="3"/><path d="M14 19 Q17 11 26 11" stroke="#f0ad6c" stroke-width="4" stroke-linecap="round" fill="none"/><path d="M15 29 L28 16 M21 36 L36 21 M30 39 L40 29" stroke="#5c2812" stroke-width="3.500" stroke-linecap="round"/>''',
	"honey_roast": '''
<path d="M38 40 L52 54" stroke="#5a3115" stroke-width="11" stroke-linecap="round"/><path d="M38 40 L52 54" stroke="#fff0d4" stroke-width="6" stroke-linecap="round"/><circle cx="56" cy="52" r="5" fill="#fff0d4" stroke="#5a3115" stroke-width="2.500"/><circle cx="50" cy="58" r="5" fill="#fff0d4" stroke="#5a3115" stroke-width="2.500"/>
<path d="M7 24 Q8 7 26 7 Q46 10 46 30 Q46 47 31 47 Q9 45 7 24Z" fill="#c4652a" stroke="#4a210f" stroke-width="3"/><path d="M8 24 Q8 8 26 8 Q45 10 45 27 Q43 33 40 27 Q36 23 34 31 Q32 41 27 33 Q25 25 20 30 Q17 39 13 32Z" fill="#ffb52e" stroke="#a35a10" stroke-width="2"/><path d="M14 20 Q17 13 25 13" stroke="#fff3c4" stroke-width="4" stroke-linecap="round" fill="none"/>''',
	"fruit_skewer": '''
<path d="M6 58 L58 6" stroke="#5a3115" stroke-width="6" stroke-linecap="round"/><path d="M6 58 L58 6" stroke="#d79a55" stroke-width="2.600" stroke-linecap="round"/>
<circle cx="20" cy="44" r="9.500" fill="#ff5f6d" stroke="#5e1524" stroke-width="2.600"/><circle cx="32" cy="32" r="9.500" fill="#ffab45" stroke="#6b3d1b" stroke-width="2.600"/><circle cx="44" cy="20" r="9.500" fill="#7fd67c" stroke="#1d5b44" stroke-width="2.600"/><path d="M15 42 q1 -4 5 -4 M27 30 q1 -4 5 -4 M39 18 q1 -4 5 -4" stroke="#ffffff" stroke-width="2.600" stroke-linecap="round" fill="none" opacity="0.800"/>''',
	"baked_fruit": '''
<circle cx="21" cy="26" r="11" fill="#ffab45" stroke="#6b3d1b" stroke-width="2.600"/><circle cx="43" cy="26" r="11" fill="#ff5f6d" stroke="#5e1524" stroke-width="2.600"/><circle cx="32" cy="20" r="11" fill="#ff8a4a" stroke="#6b2a1b" stroke-width="2.600"/>
<path d="M21 18 Q32 4 43 18 Q42 27 38 22 Q34 18 32 26 Q29 30 27 22 Q23 19 21 18Z" fill="#ffc73a" stroke="#a35a10" stroke-width="1.800"/><path d="M6 32 H58 Q56 56 32 57 Q8 56 6 32Z" fill="#6f86a8" stroke="#26324a" stroke-width="3" stroke-linejoin="round"/><path d="M12 38 Q15 49 25 52" stroke="#c3d4ea" stroke-width="3.500" stroke-linecap="round" fill="none"/>''',
	"hearty_stew": '''
<path d="M44 26 L58 7" stroke="#5a3115" stroke-width="7" stroke-linecap="round"/><path d="M44 26 L58 7" stroke="#d79a55" stroke-width="3" stroke-linecap="round"/><path d="M20 16 q-5 -5 0 -10 M32 14 q-5 -5 0 -10" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none" opacity="0.700"/>
<ellipse cx="32" cy="30" rx="27" ry="9" fill="#a34b1e" stroke="#26324a" stroke-width="3"/><circle cx="20" cy="29" r="4.500" fill="#e8905a"/><circle cx="31" cy="32" r="4.500" fill="#ff6d6d"/><circle cx="42" cy="29" r="4" fill="#8bd67c"/><path d="M5 31 Q32 46 59 31 Q58 57 32 58 Q6 57 5 31Z" fill="#6f86a8" stroke="#26324a" stroke-width="3" stroke-linejoin="round"/><path d="M12 42 Q15 50 24 53" stroke="#c3d4ea" stroke-width="3.500" stroke-linecap="round" fill="none"/>''',
	"berry_tea": '''
<path d="M20 15 q-5 -5 0 -11 M32 15 q-5 -5 0 -11" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none" opacity="0.750"/><path d="M44 30 Q60 28 58 41 Q55 52 42 49" stroke="#26324a" stroke-width="8" fill="none"/><path d="M44 30 Q60 28 58 41 Q55 52 42 49" stroke="#8ba2c4" stroke-width="3.500" fill="none"/>
<path d="M7 24 H47 L43 56 Q27 63 11 56Z" fill="#6f86a8" stroke="#26324a" stroke-width="3" stroke-linejoin="round"/><ellipse cx="27" cy="24" rx="20" ry="6.500" fill="#f2596a" stroke="#26324a" stroke-width="3"/><path d="M25 23 Q29 13 41 14 Q39 25 25 23Z" fill="#7fd67c" stroke="#1d5b44" stroke-width="2"/><path d="M13 35 L16 51" stroke="#c3d4ea" stroke-width="3.500" stroke-linecap="round"/>''',
	"sky_feast": '''
<ellipse cx="32" cy="46" rx="29" ry="12" fill="#a8683a" stroke="#4a210f" stroke-width="3"/><ellipse cx="32" cy="43" rx="22" ry="7" fill="#d79a55"/><path d="M17 37 L6 28" stroke="#5a3115" stroke-width="8" stroke-linecap="round"/><path d="M17 37 L6 28" stroke="#fff0d4" stroke-width="4" stroke-linecap="round"/>
<path d="M12 36 Q14 20 30 20 Q43 23 42 36 Q36 45 26 44 Q14 44 12 36Z" fill="#c4652a" stroke="#4a210f" stroke-width="3"/><path d="M19 32 Q21 26 28 25" stroke="#ffcf7a" stroke-width="3.500" stroke-linecap="round" fill="none"/><circle cx="46" cy="40" r="7" fill="#ff5f6d" stroke="#5e1524" stroke-width="2.500"/><circle cx="50" cy="30" r="6.500" fill="#ffab45" stroke="#6b3d1b" stroke-width="2.500"/>
<path d="M32 2 L34.500 9 L42 9.500 L36 14 L38 21 L32 17 L26 21 L28 14 L22 9.500 L29.500 9Z" fill="#8df5f0" stroke="#1d5b69" stroke-width="2" stroke-linejoin="round"/>''',
	"glowcap_soup": '''
<path d="M22 15 q-5 -5 0 -11 M34 14 q-5 -5 0 -10" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none" opacity="0.750"/>
<ellipse cx="32" cy="32" rx="27" ry="9.500" fill="#23a7a8" stroke="#26324a" stroke-width="3"/><ellipse cx="32" cy="32" rx="20" ry="5.500" fill="#5feadd"/><path d="M16.5 27 V34 H21.5 V27Z" fill="#f3e6ee" stroke="#0f4a55" stroke-width="1.600"/><path d="M10 28 Q10 16.6 19 16.6 Q28 16.6 28 28 Q19 32 10 28Z" fill="#5ff0dc" stroke="#0f4a55" stroke-width="2.200" stroke-linejoin="round"/><circle cx="15.8" cy="22.9" r="1.8" fill="#f0fffd"/><path d="M42.5 28 V35 H47.5 V28Z" fill="#f3e6ee" stroke="#35206b" stroke-width="1.600"/><path d="M37 29 Q37 18.8 45 18.8 Q53 18.8 53 29 Q45 33 37 29Z" fill="#b48cff" stroke="#35206b" stroke-width="2.200" stroke-linejoin="round"/><circle cx="42.2" cy="24.4" r="1.6" fill="#f0fffd"/><path d="M29.5 30 V37 H34.5 V30Z" fill="#f3e6ee" stroke="#0f4a55" stroke-width="1.600"/><path d="M22 31 Q22 18.5 32 18.5 Q42 18.5 42 31 Q32 35 22 31Z" fill="#8ffff0" stroke="#0f4a55" stroke-width="2.200" stroke-linejoin="round"/><circle cx="28.5" cy="25.5" r="2.0" fill="#f0fffd"/>
<path d="M5 32 Q32 47 59 32 Q56 58 32 59 Q8 58 5 32Z" fill="#6f86a8" stroke="#26324a" stroke-width="3" stroke-linejoin="round"/><path d="M12 43 Q14 51 22 54" stroke="#a9bddb" stroke-width="3" stroke-linecap="round" fill="none"/>''',
	"amber_tea": '''
<path d="M22 15 q-5 -5 0 -11 M34 14 q-5 -5 0 -10" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none" opacity="0.750"/>
<path d="M45 32 Q60 29 58 42 Q55 52 42 49" stroke="#6b4a3a" stroke-width="8" fill="none"/><path d="M45 32 Q60 29 58 42 Q55 52 42 49" stroke="#fff1e0" stroke-width="3.500" fill="none"/>
<path d="M7 26 H47 Q47 50 37 57 H17 Q7 50 7 26Z" fill="#fff1e0" stroke="#6b4a3a" stroke-width="3" stroke-linejoin="round"/><ellipse cx="27" cy="26" rx="20" ry="7" fill="#ffb02e" stroke="#6b4a3a" stroke-width="3"/>
<g fill="#ff9cc6" stroke="#8a2a5e" stroke-width="1.600" stroke-linejoin="round"><path d="M27 25 Q14 27 13 20 Q21 16 27 25Z"/><path d="M27 25 Q19 13 28 11 Q34 16 27 25Z" fill="#ffd0e4"/><path d="M27 25 Q35 13 41 18 Q38 26 27 25Z"/><path d="M27 25 Q37 26 36 31 Q28 32 27 25Z" fill="#ffd0e4"/></g><circle cx="27" cy="25" r="3" fill="#ffd75a" stroke="#8a5a1a" stroke-width="1.300"/>
<path d="M24 40 Q30 34 31 42 Q30 49 25 48 Q21 45 24 40Z" fill="#ffae35" stroke="#8a4a10" stroke-width="1.800"/>''',
	"tide_broth": '''
<path d="M22 15 q-5 -5 0 -11 M34 14 q-5 -5 0 -10" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none" opacity="0.750"/>
<ellipse cx="32" cy="32" rx="27" ry="9.500" fill="#3c97b8" stroke="#26324a" stroke-width="3"/><path d="M10 32 q5.500 -5 11 0 t11 0 t11 0 t11 0" stroke="#bdf3ff" stroke-width="2.600" fill="none" stroke-linecap="round"/><circle cx="22" cy="27.500" r="4.500" fill="#e8905a" stroke="#7a3414" stroke-width="1.500"/><circle cx="41" cy="35" r="4" fill="#ff6d6d" stroke="#7a1424" stroke-width="1.500"/>
<g stroke="#4b3a78" stroke-width="2" stroke-linejoin="round"><path d="M44 30 L42 12 L47 5 L51 13 L50 30Z" fill="#ffc4ee"/><path d="M51 31 L53 17 L58 12 L60 21 L57 32Z" fill="#bfe8ff"/></g><path d="M46 12 V26" stroke="#ffffff" stroke-width="2" stroke-linecap="round"/>
<path d="M5 32 Q32 47 59 32 Q56 58 32 59 Q8 58 5 32Z" fill="#6f86a8" stroke="#26324a" stroke-width="3" stroke-linejoin="round"/><path d="M12 43 Q14 51 22 54" stroke="#a9bddb" stroke-width="3" stroke-linecap="round" fill="none"/>''',
	"glow": '''
<path d="M32 3V11M32 53V61M3 32H11M53 32H61M11.500 11.500L17 17M47 47L52.500 52.500M52.500 11.500L47 17M17 47L11.500 52.500" stroke="#8ffff0" stroke-width="4.500" stroke-linecap="round"/><circle cx="32" cy="32" r="14.500" fill="#4fe0d0" stroke="#0f4a55" stroke-width="3.500"/><circle cx="32" cy="32" r="7.500" fill="#eafffb"/>''',
	"fresh": '''
<path d="M6 24 H38 Q48 24 48 15.500 Q48 8 40.500 8 Q34 8 34 14 M6 34 H52 Q60 34 60 42 Q60 50 52 50 Q45.500 50 45.500 44 M6 44 H30 Q38 44 38 51 Q38 57 31.500 57 Q26 57 26 52" stroke="#123f4a" stroke-width="9" stroke-linecap="round" fill="none"/><path d="M6 24 H38 Q48 24 48 15.500 Q48 8 40.500 8 Q34 8 34 14 M6 34 H52 Q60 34 60 42 Q60 50 52 50 Q45.500 50 45.500 44 M6 44 H30 Q38 44 38 51 Q38 57 31.500 57 Q26 57 26 52" stroke="#c9fff0" stroke-width="4" stroke-linecap="round" fill="none"/>''',
	"tide": '''
<path d="M4 46 Q6 14 34 10 Q56 9 58 28 Q50 20 42 26 Q36 33 44 40 Q52 45 60 42 V56 Q32 62 4 56Z" fill="#3fa9e0" stroke="#0f2f55" stroke-width="3.500" stroke-linejoin="round"/><path d="M12 46 Q14 22 34 17 Q44 16 49 20" stroke="#c9f2ff" stroke-width="4" fill="none" stroke-linecap="round"/><path d="M10 52 q6 -5 12 0 t12 0 t12 0 t10 -1" stroke="#c9f2ff" stroke-width="3" fill="none" stroke-linecap="round"/>''',
	"warmth": '''
<path d="M33 4 Q53 22 51 40 Q49 59 32 60 Q14 59 13 41 Q14 30 22 22 Q23 31 28 32 Q34 20 33 4Z" fill="#ff8a3c" stroke="#5a1f0c" stroke-width="3.500" stroke-linejoin="round"/><path d="M33 28 Q43 38 41 46 Q39 54 32 54 Q24 54 23 46 Q24 41 28 38 Q31 40 33 28Z" fill="#ffd75a"/>''',
	"vigour": '''
<path d="M8 40 Q22 40 26 14 L39 17 Q38 30 46 35 Q58 38 58 50 H10Z" fill="#6fd6a0" stroke="#164a3a" stroke-width="3.500" stroke-linejoin="round"/><path d="M8 50 H59 V57 H8Z" fill="#f6f3ec" stroke="#164a3a" stroke-width="3" stroke-linejoin="round"/><path d="M30 29 L38 27 M29 36 L39 34" stroke="#ffffff" stroke-width="3" stroke-linecap="round"/><path d="M4 16 H16 M2 26 H13" stroke="#c9f5dc" stroke-width="3.500" stroke-linecap="round"/>''',
	"mending": '''
<path d="M32 58 C10 42 5 32 5 22 A13.500 13.500 0 0 1 32 18 A13.500 13.500 0 0 1 59 22 C59 32 54 42 32 58Z" fill="#ff6b78" stroke="#4a0f22" stroke-width="3.500" stroke-linejoin="round"/><path d="M32 23 V45 M21 34 H43" stroke="#ffffff" stroke-width="7" stroke-linecap="round"/>''',
	"content": '''
<path d="M5 31 H59 Q58 57 32 58 Q6 57 5 31Z" fill="#7f97ba" stroke="#26324a" stroke-width="3.500" stroke-linejoin="round"/><path d="M12 30 Q14 17 32 17 Q50 17 52 30Z" fill="#e0934a" stroke="#26324a" stroke-width="3.500" stroke-linejoin="round"/><path d="M22 41 Q32 50 42 41" stroke="#ffffff" stroke-width="4" stroke-linecap="round" fill="none"/><path d="M25 11 q-4 -4 0 -8 M38 11 q-4 -4 0 -8" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none"/>''',
	"asleep": '''
<path d="M44 6 A27 27 0 1 0 58 44 A23 23 0 0 1 44 6Z" fill="#ffe9a8" stroke="#3a3320" stroke-width="3" stroke-linejoin="round"/>''',
}
