extends RefCounted
## Models and icons of the grappling hooks, the charged crystal and the charms. The launcher hangs below the hand by a handle
## at the origin and points along -z, like the harvest tools; the claw has its origin at the ring where the line begins.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Harvest = preload("res://scripts/gathering/harvest_shapes.gd")

const AHEAD := Vector3(0, 0.02, -1) ## not quite straight, as _crystal() cannot make those
const MOUTH := Vector3(0, -0.085, -0.23) ## where the line leaves the launcher
const LOOKS := {
	"hook_1": { "wood": Color(0.62, 0.38, 0.22), "metal": Color(0.80, 0.58, 0.28), "dark": Color(0.36, 0.22, 0.15), "gem": Color(0.30, 0.92, 1.0), "rope": Color(0.93, 0.82, 0.60) },
	"hook_2": { "wood": Color(0.27, 0.22, 0.52), "metal": Color(0.93, 0.76, 0.40), "dark": Color(0.20, 0.15, 0.38), "gem": Color(0.80, 0.62, 1.0), "rope": Color(0.78, 0.70, 1.0) },
}

static var _made := {}


## What is in the hand; `loaded` = with the claw in it.
static func launcher(id: String, loaded: bool) -> ArrayMesh:
	var key := "%s %s" % [id, loaded]
	if not _made.has(key):
		_made[key] = _launcher(LOOKS[id], loaded)
	return _made[key]


static func claw(id: String) -> ArrayMesh:
	if not _made.has(id):
		var soft := MeshBuilder.new()
		var hard := MeshBuilder.new()
		var gems := MeshBuilder.new()
		_claw(hard, gems, LOOKS[id], Vector3.ZERO, 1.7)
		_made[id] = _join(soft, hard, gems)
	return _made[id]


static func _launcher(look: Dictionary, loaded: bool) -> ArrayMesh:
	var soft := MeshBuilder.new()
	var hard := MeshBuilder.new()
	var gems := MeshBuilder.new()
	soft.tube(PackedVector3Array([Vector3(0, -0.075, 0.10), Vector3(0, -0.02, 0.085), Vector3(0, 0.0, 0.04), Vector3(0, 0.0, -0.03), Vector3(0, -0.025, -0.075), Vector3(0, -0.07, -0.09)]),
			PackedFloat32Array([0.014, 0.017, 0.019, 0.018, 0.016, 0.014]), 9, look["dark"], look["dark"])
	soft.tube(PackedVector3Array([Vector3(0, -0.085, 0.15), Vector3(0, -0.085, 0.02), Vector3(0, -0.085, -0.20)]), PackedFloat32Array([0.026, 0.034, 0.027]), 9, look["wood"], look["wood"])
	for z: float in [0.13, -0.08, -0.19]: # bands around the stock
		hard.tube(PackedVector3Array([Vector3(0, -0.085, z + 0.012), Vector3(0, -0.085, z - 0.012)]), PackedFloat32Array([0.040, 0.040]), 10, look["metal"], look["metal"])
	# The drum with the line lies across, below.
	var drum := Vector3(0, -0.135, 0.045)
	soft.tube(PackedVector3Array([drum + Vector3.LEFT * 0.045, drum + Vector3.LEFT * 0.02, drum + Vector3.RIGHT * 0.02, drum + Vector3.RIGHT * 0.045]), PackedFloat32Array([0.046, 0.054, 0.054, 0.046]), 12, look["rope"], look["rope"], 1.0, 0.03)
	for side: float in [-1.0, 1.0]:
		var at := drum + Vector3.RIGHT * side * 0.052
		hard.tube(PackedVector3Array([at - Vector3.RIGHT * 0.007, at - Vector3.RIGHT * 0.006, at + Vector3.RIGHT * 0.006, at + Vector3.RIGHT * 0.007]), PackedFloat32Array([0.0, 0.066, 0.066, 0.0]), 14, look["metal"], look["metal"])
	Props._crystal(gems, Vector3(0, -0.052, 0.08), AHEAD, 0.10, 0.018, look["gem"], _rng())
	if loaded:
		_claw(hard, gems, look, MOUTH, 1.0)
	return _join(soft, hard, gems)


## Three curved prongs around a crystal point.
static func _claw(hard: MeshBuilder, gems: MeshBuilder, look: Dictionary, at: Vector3, size: float) -> void:
	hard.tube(PackedVector3Array([at + Vector3(0, 0, 0.03) * size, at, at + Vector3(0, 0, -0.05) * size]), PackedFloat32Array([0.012 * size, 0.022 * size, 0.018 * size]), 8, look["metal"], look["metal"])
	for i in 3:
		var angle := PI * 0.5 + TAU * i / 3.0
		var out := Vector3(cos(angle), sin(angle), 0)
		hard.tube(PackedVector3Array([at + Vector3(0, 0, -0.035) * size, at + (out * 0.045 + Vector3(0, 0, -0.095)) * size, at + (out * 0.088 + Vector3(0, 0, -0.085)) * size, at + (out * 0.112 + Vector3(0, 0, -0.035)) * size, at + (out * 0.106 + Vector3(0, 0, 0.005)) * size]),
				PackedFloat32Array([0.012 * size, 0.013 * size, 0.012 * size, 0.009 * size, 0.002 * size]), 7, look["metal"], look["metal"].lightened(0.25))
	Props._crystal(gems, at + Vector3(0, 0, -0.045) * size, AHEAD, 0.12 * size, 0.019 * size, look["gem"], _rng())


static func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	return rng


static func _join(soft: MeshBuilder, hard: MeshBuilder, gems: MeshBuilder) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	gems.add_raw(mesh, Props.material("prop_crystal"))
	if not soft.verts.is_empty():
		soft.add_raw(mesh, Harvest._surface(0.0, 0.62))
	hard.add_raw(mesh, Harvest._surface(0.6, 0.34))
	return mesh


## A bundle of violet crystals that stands in the ground, for a place where lightning struck. The foot is at the origin.
static func charged() -> ArrayMesh:
	if not _made.has("charged"):
		var gems := MeshBuilder.new()
		var rng := _rng()
		for spike: Array in [[Vector3(0, -0.06, 0), Vector3(0.10, 1, 0.05), 0.72, 0.115], [Vector3(0.10, -0.05, 0.04), Vector3(0.75, 1, 0.25), 0.44, 0.075], [Vector3(-0.09, -0.05, 0.06), Vector3(-0.60, 1, 0.45), 0.50, 0.080],
				[Vector3(-0.03, -0.05, -0.10), Vector3(-0.2, 1, -0.8), 0.38, 0.070]]:
			Props._crystal(gems, spike[0], spike[1], spike[2], spike[3], Color(0.66, 0.48, 1.0) if spike[2] > 0.45 else Color(1.0, 0.90, 0.45), rng)
		var mesh := ArrayMesh.new()
		gems.add_raw(mesh, Props.material("prop_crystal"))
		_made["charged"] = mesh
	return _made["charged"]


# --- Icons ------------------------------------------------------------------

## A round pendant on a cord; the sign goes into the middle.
const PENDANT := '''<path d="M14 5 Q17 20 27 24 M50 5 Q47 20 37 24" stroke="#4a2c1a" stroke-width="6" fill="none" stroke-linecap="round"/><path d="M14 5 Q17 20 27 24 M50 5 Q47 20 37 24" stroke="#d79a55" stroke-width="2.5" fill="none" stroke-linecap="round"/>
<circle cx="32" cy="40" r="20" fill="#e3b45e" stroke="#4a2c08" stroke-width="3"/><circle cx="32" cy="40" r="15" fill="%s" stroke="#7a4f1d" stroke-width="2"/><path d="M17 33 Q21 25 29 23" stroke="#fff3cf" stroke-width="2.500" fill="none" stroke-linecap="round"/>%s'''
const SIGNS := {
	"charm_root": ["#2f6b46", '<path d="M32 51 V38 M32 44 Q24 43 23 35 M32 41 Q40 40 41 32 M32 51 Q27 50 24 52 M32 51 Q37 50 40 52" stroke="#c9f5a0" stroke-width="3.5" fill="none" stroke-linecap="round"/>'],
	"charm_bell": ["#6b5a86", '<path d="M23 46 Q25 42 25 37 Q26 29 32 29 Q38 29 39 37 Q39 42 41 46Z" fill="#ffd479" stroke="#4a2c08" stroke-width="2" stroke-linejoin="round"/><circle cx="32" cy="49" r="2.800" fill="#ffd479" stroke="#4a2c08" stroke-width="1.500"/>'],
	"charm_pearl": ["#1f5f78", '<circle cx="32" cy="40" r="8.500" fill="#fff3ea" stroke="#0d3345" stroke-width="2"/><circle cx="29" cy="37" r="2.600" fill="#ffffff"/><path d="M37 45 Q40 42 39 38" stroke="#ffb0a0" stroke-width="2.500" fill="none" stroke-linecap="round"/>'],
	"charm_needle": ["#22355f", '<path d="M41 30 L35 43 L29 37Z" fill="#ff6a5a" stroke="#101a33" stroke-width="1.500" stroke-linejoin="round"/><path d="M23 50 L29 37 L35 43Z" fill="#f6f3ec" stroke="#101a33" stroke-width="1.500" stroke-linejoin="round"/><circle cx="32" cy="40" r="2" fill="#101a33"/>'],
	"charm_ring": ["#3d6fae", '<path d="M21 37 Q27 31 32 39 Q37 31 43 37 Q37 36 32 45 Q27 36 21 37Z" fill="#f4fbff" stroke="#14284a" stroke-width="2" stroke-linejoin="round"/><path d="M25 48 Q32 52 39 48" stroke="#9fe4ff" stroke-width="2.500" fill="none" stroke-linecap="round"/>'],
	"charm_voice": ["#7a3f8f", '<path d="M32 28 L35 37 L44 40 L35 43 L32 52 L29 43 L20 40 L29 37Z" fill="#c8fff4" stroke="#2a0f38" stroke-width="1.800" stroke-linejoin="round"/>'],
	"charm_seed": ["#5a3a1c", '<path d="M32 29 Q42 37 38 46 Q32 52 26 46 Q22 37 32 29Z" fill="#ffd86a" stroke="#5a2f08" stroke-width="2"/><path d="M31 34 Q28 39 29 44" stroke="#fffbe0" stroke-width="2.500" fill="none" stroke-linecap="round"/>'],
	"charm_spring": ["#4d4a63", '<path d="M25 49 H39 M25 45 L39 41 M25 41 L39 37 M32 35 V28 M27 32 L32 27 L37 32" stroke="#ffc27a" stroke-width="3" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'],
	"charm_rain": ["#1b4f8a", '<path d="M32 28 Q42 40 38 47 Q32 53 26 47 Q22 40 32 28Z" fill="#6fd4ff" stroke="#0c2a52" stroke-width="2"/><path d="M28 42 Q28 46 31 48" stroke="#f2fcff" stroke-width="2.500" fill="none" stroke-linecap="round"/>'],
	"charm_quiet": ["#2c2a4a", '<path d="M24 47 Q20 40 26 35 Q32 30 38 34 Q45 40 40 47 Q32 51 24 47Z" fill="#b8b1d0" stroke="#151330" stroke-width="2"/><path d="M27 40 Q32 37 37 40" stroke="#5ff0e0" stroke-width="2.500" fill="none" stroke-linecap="round"/>'],
	"charm_rime": ["#1c4c86", '<path d="M32 27 V53 M20.700 33.500 L43.300 46.500 M43.300 33.500 L20.700 46.500" stroke="#dff6ff" stroke-width="3" stroke-linecap="round"/><path d="M28.500 30 L32 33 L35.500 30 M28.500 50 L32 47 L35.500 50" stroke="#8fd8ff" stroke-width="2.200" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="M32 34.500 L36.500 40 L32 45.500 L27.500 40Z" fill="#8fdcff" stroke="#0c2a52" stroke-width="1.500"/>'],
	"charm_hearth": ["#3a1512", '<path d="M33 27 Q43 36 41 45 Q38 53 32 53 Q24 52 23 44 Q23 38 27 35 Q28 39 30 39 Q34 34 33 27Z" fill="#ff7a2c" stroke="#5a1608" stroke-width="2" stroke-linejoin="round"/><path d="M32.500 39 Q37 43 36 47 Q34 50 32 50 Q28 49 28.500 45 Q31 44 32.500 39Z" fill="#ffe08a"/>'],
	"charm_sail": ["#2b6f9a", '<path d="M24 51 Q21 32 39 28 Q43 41 24 51Z" fill="#ff9cc6" stroke="#7a2250" stroke-width="2" stroke-linejoin="round"/><path d="M24 51 Q33 47 44 47 Q42 40 39 38" fill="#ffd3e6" stroke="#7a2250" stroke-width="2" stroke-linejoin="round"/><path d="M25 49 Q29 38 37 31" stroke="#fff0f7" stroke-width="1.800" fill="none" stroke-linecap="round"/>'],
	"charm_feather": ["#2f7d86", '<path d="M25 50 Q24 36 41 29 Q43 44 27 47" fill="#fff6d8" stroke="#123a40" stroke-width="2" stroke-linejoin="round"/><path d="M24 52 L37 35" stroke="#123a40" stroke-width="2" stroke-linecap="round"/>'],
}
const MASK := '''<path d="M12 27 Q3 24 4 14 M52 27 Q61 24 60 14" stroke="#6b2a4a" stroke-width="6.500" fill="none" stroke-linecap="round"/><path d="M12 27 Q3 24 4 14 M52 27 Q61 24 60 14" stroke="#ffc07a" stroke-width="3" fill="none" stroke-linecap="round"/>
<path d="M10 24 Q32 12 54 24 Q58 44 44 54 Q32 61 20 54 Q6 44 10 24Z" fill="#ff9cc6" stroke="#6b2a4a" stroke-width="3" stroke-linejoin="round"/><path d="M12 31 Q32 22 52 31 M12 40 Q32 33 52 40 M17 49 Q32 44 47 49" stroke="#d65f97" stroke-width="2.200" fill="none" stroke-linecap="round"/><path d="M15 26 Q23 20 32 20" stroke="#fff0f7" stroke-width="3" fill="none" stroke-linecap="round"/>
<circle cx="32" cy="40" r="8.500" fill="#ffb02e" stroke="#6b3a08" stroke-width="2.500"/><path d="M32 33 V47 M25 40 H39" stroke="#6b3a08" stroke-width="1.800"/><circle cx="29" cy="37" r="2" fill="#fff3cf"/>'''
const WING := '''<path d="M4 34 Q14 10 32 9 Q50 10 60 34 L49 31 L42 37 L32 31 L22 37 L15 31Z" fill="%s" stroke="#2a1a33" stroke-width="3" stroke-linejoin="round"/><path d="M32 9 V31 M20 14 L22 36 M44 14 L42 36" stroke="%s" stroke-width="2.500" fill="none"/>
<path d="M12 23 Q20 13 30 12" stroke="%s" stroke-width="3" fill="none" stroke-linecap="round"/><path d="M32 31 L25 52 H39Z" fill="none" stroke="#7a4a22" stroke-width="3.500" stroke-linejoin="round"/><path d="M22 52 H42" stroke="#e3b45e" stroke-width="5" stroke-linecap="round"/>'''
const HOOK := '''<path d="M8 58 Q30 60 27 43 Q25 33 34 28" stroke="#3a2013" stroke-width="7.500" fill="none" stroke-linecap="round"/><path d="M8 58 Q30 60 27 43 Q25 33 34 28" stroke="%s" stroke-width="3.500" fill="none" stroke-linecap="round" stroke-dasharray="5 3"/>
<g transform="rotate(40 40 22)" stroke-linejoin="round" stroke-linecap="round"><path d="M40 30 V8 M40 12 Q24 12 23 27 M40 12 Q56 12 57 27" stroke="#4a2c08" stroke-width="9" fill="none"/><path d="M40 30 V8 M40 12 Q24 12 23 27 M40 12 Q56 12 57 27" stroke="%s" stroke-width="4.500" fill="none"/>
<path d="M40 -4 L46 6 L40 15 L34 6Z" fill="%s" stroke="#1d3d55" stroke-width="2.500"/><circle cx="40" cy="32" r="4" fill="none" stroke="#4a2c08" stroke-width="3"/></g>'''
const CHARGED := '''<path d="M10 40 L19 27 L27 38 L27 57 L16 57Z" fill="#8a6be0" stroke="#2a1a55" stroke-width="2.500" stroke-linejoin="round"/><path d="M54 38 L46 26 L37 38 L38 57 L49 57Z" fill="#6f52c8" stroke="#2a1a55" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M32 5 L43 21 L40 58 H24 L21 21Z" fill="#b79bff" stroke="#2a1a55" stroke-width="3" stroke-linejoin="round"/><path d="M32 5 L21 21 L29 25 L31 57 H24" fill="#e2d6ff" opacity="0.850"/><path d="M36 19 L26 37 H33 L28 52 L41 32 H33.500Z" fill="#fff07a" stroke="#6b4a08" stroke-width="2" stroke-linejoin="round"/>'''


static func icons() -> Dictionary:
	var art := { "charged_crystal": CHARGED, "charm_mask": MASK, "hook_1": HOOK % ["#f3d9a4", "#e3b45e", "#7deff0"], "hook_2": HOOK % ["#c9b4ff", "#ffd479", "#d3b6ff"],
			"glider_2": WING % ["#5fae5a", "#e9d08a", "#d8f5a8"], "glider_3": WING % ["#4b3fa0", "#ffd479", "#a9b4ff"] }
	for id: String in SIGNS:
		art[id] = PENDANT % SIGNS[id]
	return art
