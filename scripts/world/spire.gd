extends Node3D
## The Anchor Spire at home: a small sanctuary of the builders with two tiers, four pillars, and a cradle under a broken
## ring. world.gd makes its body ("Beacon"), this script gives it its stones.
## Looking at it begins the story and repairing it wakes the journal. The
## fragments of the Skyheart circle around it as they are found. At the end it gets a frame and
## energy, the last guardian wakes, and the Skyheart is put together over it.
## What has happened is kept as facts in progress.gd, so there is nothing else to save.

signal repaired(at: Vector3)
signal framed(at: Vector3)
signal whole(at: Vector3) ## the Skyheart is one again

const Builder = preload("res://scripts/ruins/ruin_builder.gd")
const Looks = preload("res://scripts/ancient/looks.gd")
const RuinProps = preload("res://scripts/ruins/ruin_props.gd")

const REPAIR := { "wood": 15, "stone": 15, "crystal": 5 }
const FRAME := { "stone": 40, "crystal": 20, "wood": 20 }
const HEIGHT := 7.6 ## of the ring above the ground
const RING := 4.0
const PIECES := 6
const CLAWS := 4
const CRADLE := 1.72 ## height of the cradle

var body: StaticBody3D

var _main: Node
var _progress: Node
var _ring: MultiMesh
var _ring_node: MultiMeshInstance3D
var _order := 0.0 ## 0 = broken pieces, 1 = a ring
var _fragments: Array[MeshInstance3D] = []
var _heart: MeshInstance3D
var _pillar: MeshInstance3D
var _claws: MultiMesh
var _seed: MeshInstance3D ## the small crystal in the cradle, there since the repair
var _rise := 0.0 ## 0 = the claws have fallen apart, 1 = they stand
var _power := 0.0
var _joining := -1.0 ## seconds since the fragments began to join
var _time := 0.0
var _wait := 0.0


func setup(game: Node) -> void:
	_main = game
	_progress = game.progress


func _ready() -> void:
	body = _main.world.get_node("Beacon")
	position = body.position
	_main.building.make_usable(body, _text, _use)
	_build_sanctuary()
	_build_ring()
	for one: Node3D in _main.ruins.sanctums:
		var gem := MeshInstance3D.new()
		gem.mesh = RuinProps.gem(0.7, 0.2, Color.html(one.info["color"]))
		add_child(gem)
		_fragments.append(gem)
	_heart = MeshInstance3D.new()
	_heart.mesh = RuinProps.gem(1.9, 0.55, Color(0.75, 1.0, 0.95))
	_heart.position.y = HEIGHT
	add_child(_heart)
	_pillar = MeshInstance3D.new()
	var light := CylinderMesh.new()
	light.top_radius = 2.6
	light.bottom_radius = 0.7
	light.height = 90.0
	light.radial_segments = 24
	light.rings = 1
	light.cap_top = false
	light.cap_bottom = false
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/effects/light_pillar.gdshader")
	light.material = look
	_pillar.mesh = light
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar.position.y = HEIGHT + 45.0
	add_child(_pillar)
	_main.guardians.calmed.connect(func(id: String) -> void:
		if id == "skyheart":
			refresh())
	_progress.changed.connect(refresh)
	refresh()


## Takes the place of the old beacon, and is hardly wider: players have built around it. Its stairs look towards the
## middle of home.
func _build_sanctuary() -> void:
	for old in body.get_children():
		if old is CollisionShape3D:
			old.free()
		elif old is MeshInstance3D and not old in _main.world._floating:
			old.queue_free()
	var b: Builder = Builder.new(70)
	b.split = true
	var turn := b.inward(position)
	b.enter(Vector3.ZERO, turn)
	b.tier(Vector3.ZERO, 2.62, -0.7, 0.42, 8, { "inner": 1.5, "per": 1, "carve": b.SIGN, "moss": 0.04 })
	b.tier(Vector3.ZERO, 1.80, 0.3, 0.95, 8, { "inner": 0.8, "carve": b.RUNES })
	b.solid_disc(Vector3.ZERO, 2.60, -0.6, 0.42, 8)
	b.solid_disc(Vector3.ZERO, 1.78, -0.6, 0.95, 8)
	b.stairs(Vector3(0, 0, -3.28), 0.0, 1.7, 3, 0.30, 0.14)
	b.stairs(Vector3(0, 0.42, -2.40), 0.0, 1.7, 4, 0.19, 0.1325, false)
	# The cradle: a foot with lit windows, a head of bronze.
	b.ring(b.STONE, Vector3.ZERO, 0.4, 1.12, 0.9, 1.54, PI / 8.0, TAU + PI / 8.0, 8, 0.008, 0.04, b.DOWN | b.FRONT, b.PLAIN, 0.16)
	b.ring(b.BRONZE, Vector3.ZERO, 0.42, 1.06, 1.53, 1.68, PI / 8.0, TAU + PI / 8.0, 8, 0.0, 0.03, b.DOWN)
	b.socket(Vector3(0, 1.69, 0), 0.46)
	b.solid_disc(Vector3.ZERO, 1.05, -0.6, 3.2, 8) # with the claws; nothing to stand on, nothing to be caught in
	for i in 2: # and what is between it and the pillars, where nobody fits
		b.solid(Vector3(0, 1.0, 0), Vector3(0.9, 3.2, 4.0), PI * 0.25 + i * PI * 0.5)
	for i in 4:
		var here := b.enter(Vector3.ZERO, i * PI * 0.5)
		b.sheet(b.ENERGY, PackedVector3Array([Vector3(-0.12, 0.98, -1.045), Vector3(-0.12, 1.48, -0.90), Vector3(0.12, 1.48, -0.90), Vector3(0.12, 0.98, -1.045)]), Vector3(0, 0.3, -1))
		for s: float in [-1.0, 1.0]:
			b.block(b.BRONZE, PackedVector3Array([Vector3(s * 0.13, 0.94, -1.12), Vector3(s * 0.21, 0.94, -1.12), Vector3(s * 0.21, 0.94, -1.0), Vector3(s * 0.13, 0.94, -1.0),
					Vector3(s * 0.13, 1.52, -0.95), Vector3(s * 0.21, 1.52, -0.95), Vector3(s * 0.21, 1.52, -0.83), Vector3(s * 0.13, 1.52, -0.83)]), 0.015, b.DOWN)
		if i > 0:
			b.channel(Vector3(0, 0.97, -1.08), Vector3(0, 0.97, -1.58), 0.16, 0.07)
			b.channel(Vector3(0, 0.44, -1.74), Vector3(0, 0.44, -2.36), 0.16, 0.07)
		b.leave(here)
	# Four thick pillars.
	for i in 4:
		var at := b.around(PI * 0.25 + i * PI * 0.5, 2.12)
		var high := 4.7 if i == 0 or i == 3 else 2.3 # the two in front leave the view of the cradle free
		b.pillar(at + Vector3.UP * 0.40, high, 0.78, b.inward(at) + PI, { "faces": [0.0, PI], "moss": 0.05 })
		var out := Vector3(at.x, 0, at.z).normalized()
		var side := out.cross(Vector3.UP)
		if i != 1:
			b.ivy(at + out * 0.52 - side * 0.4 + Vector3.UP * (high + 0.4), at + out * 0.52 + side * 0.4 + Vector3.UP * (high + 0.4), 1.1, out)
		b.tuft(at + out * 0.7 + Vector3.UP * 0.1, 0.35, 12)
	b.ivy(Vector3(-2.35, 0.42, 0.9), Vector3(-2.35, 0.42, -0.9), 0.5, Vector3.LEFT)
	b.ivy(Vector3(0.9, 0.42, 2.35), Vector3(-0.9, 0.42, 2.35), 0.5, Vector3.BACK)
	b.leave(Transform3D.IDENTITY)
	for chunk: Array in [[Vector3(2.75, 0.16, 0.9), 0.55], [Vector3(-2.6, 0.14, 1.7), 0.46], [Vector3(1.3, 0.12, -2.8), 0.42]]: # what fell from the ring
		b.tilted(b.STONE, Transform3D(Basis.from_euler(Vector3(0.3, chunk[1] * 9.0, 0.2)), chunk[0]), Vector3(1.5, 0.9, 1.0) * float(chunk[1]), 0.05, 0, b.PANEL, 0.2)
	b.add_models(body)
	b.add_solids(body)
	var claw: Builder = Builder.new(72)
	claw.claw(1.42)
	_claws = MultiMesh.new()
	_claws.transform_format = MultiMesh.TRANSFORM_3D
	_claws.mesh = claw.mesh()
	_claws.instance_count = CLAWS
	var claws := MultiMeshInstance3D.new()
	claws.multimesh = _claws
	claws.position.y = CRADLE - 0.05
	claws.rotation.y = turn + PI * 0.25
	add_child(claws)
	_seed = MeshInstance3D.new()
	_seed.mesh = RuinProps.gem(2.5, 0.52, Color(0.55, 1.0, 0.98))
	_seed.position.y = CRADLE + 1.35
	add_child(_seed)
	# What still circles above it: a crystal and the splinters of the ring.
	var pieces: Array = _main.world._floating
	if pieces.size() > 1:
		pieces[0].mesh = RuinProps.gem(1.5, 0.36, Color(0.45, 1.0, 0.95))
		var bits: Builder = Builder.new(73)
		for i in 7:
			var angle := i * 0.92
			bits.tilted(bits.STONE if i % 3 > 0 else bits.BRONZE, Transform3D(Basis.from_euler(Vector3(i * 1.3, i * 0.7, i * 2.1)), Vector3(cos(angle) * (1.5 + 0.25 * (i % 3)), 0.5 * sin(i * 2.4), sin(angle) * (1.5 + 0.25 * (i % 3)))), Vector3(0.42, 0.28, 0.3) * (1.0 - 0.09 * i), 0.03)
		pieces[1].mesh = bits.mesh()


## Broken: two claws lean outwards, two lie beside the cradle. Repaired: they hold the crystal.
func _place_claws(rise: float) -> void:
	for i in CLAWS:
		var lean: float = lerpf([0.42, 1.25, 0.34, 0.95][i], 0.02, rise)
		_claws.set_instance_transform(i, Transform3D(Basis(Vector3.UP, TAU * i / CLAWS) * Basis(Vector3.RIGHT, lean), Vector3.ZERO))


## How much energy flows through the channels.
func strength() -> float:
	if _progress.has("skyheart"):
		return 1.0
	if not _progress.has("repaired spire"):
		return 0.08
	return 0.42 + 0.06 * _progress.fragments() + (0.15 if _progress.has("frame") else 0.0) + (0.1 if spinning() else 0.0)


## Six pieces of a stone ring with lit channels. They hang in the air without collision, so they are
## never in the way of what the player has built below.
func _build_ring() -> void:
	var b: Builder = Builder.new(77)
	var half := PI / PIECES * 0.965
	b.halo(Vector3.ZERO, RING, 1.15, 0.86, -half, half, 3, { "moss": 0.05 })
	for i in 3:
		var a := (i - 1) * half * 0.62
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		if i != 1:
			b.ivy(out * (RING + 0.62) - side * 0.45 + Vector3.UP * 0.42, out * (RING + 0.62) + side * 0.45 + Vector3.UP * 0.42, 1.5, out)
		else:
			b.ivy(out * (RING - 0.6) - side * 0.5 + Vector3.DOWN * 0.40, out * (RING - 0.6) + side * 0.5 + Vector3.DOWN * 0.40, 0.9, -out)
	_ring = MultiMesh.new()
	_ring.transform_format = MultiMesh.TRANSFORM_3D
	_ring.mesh = b.mesh()
	_ring.instance_count = PIECES
	_ring_node = MultiMeshInstance3D.new()
	_ring_node.multimesh = _ring
	_ring_node.position.y = HEIGHT
	add_child(_ring_node)


func _place_ring(order: float) -> void:
	for i in PIECES:
		var turn := TAU * i / PIECES
		var loose := Transform3D(Basis(Vector3.UP, 0.35 * sin(i * 2.6)) * Basis(Vector3(cos(i * 1.9), 0, sin(i * 1.9)), 0.26 + 0.20 * sin(i * 4.0)),
				Vector3(sin(i * 5.1) * 0.8, [-0.8, 0.7, -0.4, 1.0, -1.3, 0.3][i], cos(i * 3.3) * 0.8))
		if i in [2, 4] and order < 0.5: # two of them are missing until the frame is raised
			loose = loose.scaled_local(Vector3.ONE * 0.001)
		_ring.set_instance_transform(i, loose.interpolate_with(Transform3D.IDENTITY, order) * Transform3D(Basis(Vector3.UP, -turn), Vector3.ZERO))


## What is there now.
func refresh() -> void:
	var done: bool = _progress.has("skyheart") and _joining < 0.0
	for i in _fragments.size():
		_fragments[i].visible = _progress.has("fragment " + _main.ruins.sanctums[i].id) and not done
	_heart.visible = done
	_pillar.visible = done
	for piece: Node3D in _main.world._floating: # the splinter that circled there until now
		piece.visible = not _progress.has("frame")
	if not _progress.has("frame"):
		_order = 0.0
	_place_ring(_order)
	_place_claws(ease(_rise, -1.8))
	_seed.visible = _progress.has("repaired spire")


func _process(delta: float) -> void:
	_time += delta
	var near: bool = _main.player.global_position.distance_to(global_position) < 120.0
	if _progress.has("frame") and _order < 1.0:
		_order = move_toward(_order, 1.0, delta * 0.28)
		_place_ring(ease(_order, -2.0))
	if not near and _joining < 0.0:
		return
	var whole_claws := 1.0 if _progress.has("repaired spire") else 0.0
	if _rise != whole_claws:
		_rise = move_toward(_rise, whole_claws, delta * 0.4)
		_place_claws(ease(_rise, -1.8))
	var flow := strength()
	if _power != flow:
		_power = move_toward(_power, flow, delta * 0.35)
		Looks.of("home").set_shader_parameter("power", _power)
	_seed.rotation.y = _time * 0.25
	if spinning():
		_ring_node.rotation.y += delta * 0.12
	var closer := 1.0
	if _joining >= 0.0:
		_joining += delta
		closer = 1.0 - smoothstep(0.5, 5.0, _joining)
		if _joining > 5.0:
			_joining = -1.0
			refresh()
			whole.emit(_heart.global_position)
			_progress.notice.emit("fragment", "The Skyheart is whole", "The islands are in tune again. The sky is open.")
	for i in _fragments.size():
		var turn := TAU * i / _fragments.size() + _time * (0.35 + 2.4 * (1.0 - closer))
		_fragments[i].position = Vector3(cos(turn) * 1.7 * closer, lerpf(HEIGHT, 5.6 + 0.18 * sin(_time * 1.3 + i) + (HEIGHT - 5.6) * float(_progress.has("frame")), closer), sin(turn) * 1.7 * closer)
		_fragments[i].rotation.y = _time * 0.8
	_heart.rotation.y = _time * 0.4
	_heart.position.y = HEIGHT + 0.12 * sin(_time * 0.9)


func spinning() -> bool:
	return _order >= 1.0 and (_progress.has("spire powered") or _progress.has("skyheart"))


# --- Using it ---------------------------------------------------------------

func _text() -> String:
	if not _progress.has("visited spire"):
		return "Listen to the spire"
	if not _progress.has("repaired spire"):
		return "Repair the spire: " + _progress.price_text(REPAIR) if _progress.have(REPAIR) == "" else "!The spire needs " + _progress.price_text(REPAIR)
	if _progress.has("skyheart") or _progress.fragments() == 0 or _joining >= 0.0:
		return ""
	if _progress.fragments() < 5:
		return "!The spire holds %d of 5 fragments" % _progress.fragments()
	if not _progress.has("frame"):
		return "Raise the frame: " + _progress.price_text(FRAME) if _progress.have(FRAME) == "" else "!The frame needs " + _progress.price_text(FRAME)
	if not _progress.has("spire powered"):
		return "!The frame needs energy: a network within %d metres with %d energy to spare" % [_main.energy.SPIRE_REACH, _main.energy.SPIRE_USES]
	if not _progress.has("guardian skyheart"):
		return "" if _main.guardians.busy() else "Wake the last guardian"
	return "Put the Skyheart together"


func _use() -> void:
	var text := _text()
	if text == "" or text.begins_with("!"):
		return
	if _progress.mark("visited spire"):
		return
	if not _progress.has("repaired spire"):
		if _progress.pay(REPAIR):
			_progress.mark("repaired spire")
			repaired.emit(global_position + Vector3.UP * 4.0)
	elif not _progress.has("frame"):
		if _progress.pay(FRAME):
			_progress.mark("frame")
			framed.emit(global_position + Vector3.UP * HEIGHT)
	elif not _progress.has("guardian skyheart"):
		_main.guardians.awaken("skyheart", Transform3D(Basis(Vector3.UP, atan2(position.x, position.z)), global_position), 8.0)
	else:
		_joining = 0.0
		_progress.mark("skyheart")


func save_data() -> Dictionary:
	return {}


func load_data(_data: Dictionary) -> void:
	_joining = -1.0
	_order = 0.98 if _progress.has("frame") else 0.0
	_rise = 0.98 if _progress.has("repaired spire") else 0.0
	refresh()
