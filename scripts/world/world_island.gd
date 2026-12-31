extends RefCounted
## Builds the shell of a floating island: a rounded top that flows into a layered,
## craggy underside with hanging rock spikes. Used for the home and the distant islands.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")


## height(x, z) -> float and rim(angle) -> float describe the top. Returns smooth mesh arrays;
## colours are left for the caller, who knows the splat weights.
static func shell(rings: int, height: Callable, rim: Callable, depth: float, layers: int, rng_seed: int, spikes: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var noise := FastNoiseLite.new()
	noise.seed = rng_seed
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	var b := MeshBuilder.new()

	# Top: hexagonal rings (6k points), so all triangles have about the same size.
	b.add(Vector3(0.0, height.call(0.0, 0.0), 0.0), Vector3.UP, Color.BLACK)
	var count := rings * 6
	var rims := PackedFloat32Array()
	for i in count:
		rims.append(rim.call(TAU * i / count))
	var previous := 0
	for ring in range(1, rings + 1):
		var first := b.verts.size()
		var fraction := float(ring) / rings
		for i in ring * 6:
			var angle := TAU * i / (ring * 6)
			var r: float = fraction * lerpf(rims[0], rim.call(angle), smoothstep(0.1, 0.7, fraction))
			var x := cos(angle) * r
			var z := sin(angle) * r
			b.add(Vector3(x, height.call(x, z), z), Vector3.UP, Color.BLACK)
		var inner_count := (ring - 1) * 6
		for sector in 6:
			for i in ring:
				var out_a := first + sector * ring + i
				var out_b := first + (sector * ring + i + 1) % (ring * 6)
				var in_a := previous + ((sector * (ring - 1) + i) % inner_count if inner_count > 0 else 0)
				b.indices.append_array([out_a, out_b, in_a])
				if i < ring - 1:
					var in_b := previous + (sector * (ring - 1) + i + 1) % inner_count
					b.indices.append_array([out_b, in_b, in_a])
		previous = first

	# Underside: each layer is a bulging wall and a ledge that steps inwards.
	var rim_y := PackedFloat32Array()
	for i in count:
		rim_y.append(b.verts[previous + i].y)
	var y_top := 0.0
	for layer in layers:
		var from := float(layer) / layers
		var to := (layer + 1.0) / layers
		var y_bottom := -depth * pow(to, 1.25) * rng.randf_range(0.93, 1.05)
		var width := _profile(from)
		var slip := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * from * 0.10
		for row in 3:
			var v: float = [0.12, 0.5, 0.93][row]
			var bulge: float = [0.97, 1.03, 0.95][row]
			if layer == 0:
				bulge = [1.005, 0.99, 0.94][row]
			var first := b.verts.size()
			for i in count:
				var angle := TAU * i / count
				var c := cos(angle)
				var s := sin(angle)
				var big := noise.get_noise_3d(c * 1.3, from * 5.0 + 7.0, s * 1.3)
				var small := noise.get_noise_3d(c * 4.5, from * 9.0 + v * 0.8, s * 4.5)
				var rough := smoothstep(0.0, 0.25, from + v * 0.12)
				var k := width * bulge * (1.0 + (big * 0.55 + small * 0.30) * rough)
				var r := rims[i] * minf(k, 0.975 - from * 0.25 if layer > 0 else 1.01) # never past the rim
				var drop := lerpf(y_top, y_bottom, v) + (small * 0.35 + big * 0.5) * depth * 0.10 * rough
				b.add(Vector3(c * r + slip.x * rims[i], rim_y[i] + drop, s * r + slip.y * rims[i]), Vector3.DOWN, Color.BLACK)
			b.join_loops(first, previous, count)
			previous = first
		y_top = y_bottom
	b.add(Vector3(0.0, rim_y[0] - depth * 1.12, 0.0), Vector3.DOWN, Color.BLACK)
	var apex := b.verts.size() - 1
	for i in count:
		b.indices.append_array([apex, previous + (i + 1) % count, previous + i])

	for n in spikes:
		var angle := TAU * (n + rng.randf_range(-0.3, 0.3)) / spikes * 1.0
		var k := rng.randf_range(0.22, 0.74)
		var size := rng.randf_range(0.7, 1.3) * rims[0] / 24.0
		var at := Vector3(cos(angle), 0.0, sin(angle)) * rims[0] * k
		at.y = rim_y[0] - depth * lerpf(0.55, 0.10, k)
		_spike(b, at, size * rng.randf_range(1.5, 2.6), size * rng.randf_range(5.0, 9.5), noise, rng)
	return b.smooth_arrays()


static func _profile(t: float) -> float:
	return 0.5 * pow(1.0 - t, 2.1) + 0.5 * pow(1.0 - t, 0.85)


static func _spike(b: MeshBuilder, at: Vector3, radius: float, length: float, noise: FastNoiseLite, rng: RandomNumberGenerator) -> void:
	const SIDES := 11
	const ROWS := 8
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12)) * length
	var previous := -1
	for row in ROWS + 1:
		var t := float(row) / ROWS
		var r := radius * (pow(1.0 - t, 1.25) + 0.12 * absf(sin(t * 9.0)) * (1.0 - t))
		var first := b.verts.size()
		for i in SIDES:
			var angle := TAU * i / SIDES
			var bump := 1.0 + noise.get_noise_3d(cos(angle) * 1.4 + at.x, t * 3.0, sin(angle) * 1.4 + at.z) * 0.8
			b.add(at + lean * t * t + Vector3(cos(angle) * r * bump, -length * t, sin(angle) * r * bump), Vector3.DOWN, Color.BLACK)
		if previous >= 0:
			b.join_loops(first, previous, SIDES)
		previous = first
