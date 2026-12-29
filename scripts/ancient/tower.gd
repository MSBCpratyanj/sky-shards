extends RefCounted
## The anchor tower that players build: a small sanctuary in the style of the spire. A crystal between claws on a stepped
## foot, four pillars, and above it the floating ring from which the chain starts (anchor.gd, _ring()).
## Its solids are in part_shapes.gd and are the ones it always had, because homes stand around it.

const Builder = preload("res://scripts/ruins/ruin_builder.gd")
const Looks = preload("res://scripts/ancient/looks.gd")

const RING := 3.95


static func mesh() -> ArrayMesh:
	Looks.of("tower").set_shader_parameter("power", 0.85) # it works from the first day on
	var b: Builder = Builder.new(91, "tower")
	b.tier(Vector3.ZERO, 1.47, 0.0, 0.30, 4, { "per": 2, "inner": 0.9, "carve": b.SIGN })
	b.tier(Vector3.ZERO, 1.17, 0.26, 0.56, 4, { "per": 2, "inner": 0.45, "carve": b.RUNES })
	for i in 4:
		var turn := i * PI * 0.5
		var at := b.around(PI * 0.25 + turn, 1.03)
		b.pillar(at + Vector3.UP * 0.52, 2.75, 0.36, b.inward(at) + PI, { "soft": true, "faces": [0.0, PI] })
		var here := b.enter(Vector3.ZERO, turn)
		b.channel(Vector3(0, 0.575, -0.46), Vector3(0, 0.575, -0.80), 0.11, 0.05)
		b.box(b.BRONZE, Vector3(0, 0.12, -1.055), Vector3(0.34, 0.20, 0.05), 0.015)
		b.diamond(Vector3(0, 0.13, -1.085), 0.06)
		b.leave(here)
	# The cradle with its crystal.
	b.ring(b.STONE, Vector3.ZERO, 0.12, 0.52, 0.54, 1.02, PI / 8.0, TAU + PI / 8.0, 8, 0.006, 0.025, b.DOWN | b.FRONT, b.PANEL, 0.10)
	b.ring(b.BRONZE, Vector3.ZERO, 0.12, 0.50, 1.01, 1.10, PI / 8.0, TAU + PI / 8.0, 8, 0.0, 0.02, b.DOWN)
	b.socket(Vector3(0, 1.11, 0), 0.24)
	for i in 4:
		var here := b.enter(Vector3(0, 1.06, 0), i * PI * 0.5)
		b.claw(0.62)
		b.leave(here)
	b.gem(b.CYAN, Vector3(0, 2.15, 0), 0.30, 1.75)
	b.halo(Vector3(0, RING, 0), 0.92, 0.34, 0.30, 0.0, TAU, 8, { "sign": false })
	for i in 4: # signs around the ring
		var here := b.enter(Vector3(0, RING, 0), i * PI * 0.5 + PI / 8.0)
		b.diamond(Vector3(0, 0, -1.03), 0.10)
		b.leave(here)
	b.gem(b.CYAN, Vector3(0, 4.55, 0), 0.15, 0.85)
	return b.mesh()
