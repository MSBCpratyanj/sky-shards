extends RefCounted
## The 3D models of the energy equipment and machines, see part_shapes.gd for the rules.
## The models are made in scripts/machines/ (forge.gd builds, look.gd colours, life.gd moves them);
## here is what they have in common with the rest of the game: the solids to walk into, which never
## change because players' homes stand on them, and the ports that cables start from.

const Builder = preload("res://scripts/building/part_builder.gd")
const Forge = preload("res://scripts/machines/forge.gd")
const Look = preload("res://scripts/machines/look.gd")
const Energy = preload("res://scripts/machines/energy_models.gd")
const Utility = preload("res://scripts/machines/utility_models.gd")

## Middle and size of each solid.
const SOLIDS := {
	"workbench": [[Vector3(0, 0.48, 0), Vector3(1.9, 0.96, 0.82)], [Vector3(0, 1.28, -0.38), Vector3(1.84, 0.68, 0.08)]],
	"vault": [[Vector3(0, 0.52, 0), Vector3(1.3, 1.06, 0.95)]],
	"generator": [[Vector3(0, 0.33, 0), Vector3(1.3, 0.66, 1.3)], [Vector3(0, 1.3, 0), Vector3(0.8, 1.3, 0.8)]],
	"relay": [[Vector3(0, 1.1, 0), Vector3(0.42, 2.2, 0.42)]],
	"energy_lamp": [[Vector3(0, 1.2, 0), Vector3(0.36, 2.4, 0.36)]],
	"battery": [[Vector3(0, 0.75, 0), Vector3(0.9, 1.5, 0.9)]],
	"sun_leaf": [[Vector3(0, 0.9, 0), Vector3(0.5, 1.8, 0.5)], [Vector3(0, 1.85, 0), Vector3(1.7, 0.4, 1.7)]],
	"storm_rod": [[Vector3(0, 1.0, 0), Vector3(0.8, 2.0, 0.8)], [Vector3(0, 3.2, 0), Vector3(0.3, 2.8, 0.3)]],
	"garden_bed": [[Vector3(0, 0.16, 0), Vector3(2.0, 0.34, 2.0)]],
	"crusher": [[Vector3(0, 0.8, 0), Vector3(1.5, 1.6, 1.1)]],
	"harvester": [[Vector3(0, 0.95, 0), Vector3(1.0, 1.9, 1.0)]],
	"purifier": [[Vector3(0, 0.5, 0), Vector3(1.4, 1.0, 1.4)], [Vector3(0, 1.4, 0), Vector3(0.6, 0.9, 0.6)]],
	"wind_catcher": [[Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.8)], [Vector3(0, 2.4, 0), Vector3(0.3, 2.6, 0.3)]],
	"wind_wheel": [],
	"crystal_bench": [[Vector3(0, 0.5, 0), Vector3(1.96, 1.0, 0.92)], [Vector3(0, 1.42, -0.38), Vector3(1.7, 0.86, 0.14)]],
	"lift": [[Vector3(0, 0.05, 0), Vector3(2.2, 0.10, 2.2)], [Vector3(0, 0.55, -1.22), Vector3(0.7, 1.1, 0.34)]],
	"lift_plate": [[Vector3.ZERO, Vector3(1.9, 0.16, 1.9)]],
}

## Where cables leave a device: [place, direction]. PORT_SIZE is the radius of its housings.
const PORTS := {
	"generator": [[Vector3(0.70, 0.32, 0), Vector3.RIGHT], [Vector3(-0.70, 0.32, 0), Vector3.LEFT], [Vector3(0, 0.32, -0.70), Vector3.FORWARD]],
	"relay": [[Vector3(0.33, 0.56, 0), Vector3.RIGHT], [Vector3(-0.33, 0.56, 0), Vector3.LEFT], [Vector3(0, 0.50, 0.34), Vector3.BACK], [Vector3(0, 0.50, -0.34), Vector3.FORWARD]],
	"sun_leaf": [[Vector3(0.50, 0.25, 0), Vector3.RIGHT], [Vector3(-0.50, 0.25, 0), Vector3.LEFT], [Vector3(0, 0.25, -0.50), Vector3.FORWARD]],
	"storm_rod": [[Vector3(0.47, 0.31, 0), Vector3.RIGHT], [Vector3(-0.47, 0.31, 0), Vector3.LEFT], [Vector3(0, 0.31, 0.47), Vector3.BACK], [Vector3(0, 0.31, -0.47), Vector3.FORWARD]],
	"battery": [[Vector3(0.62, 0.98, 0), Vector3.RIGHT], [Vector3(-0.62, 0.98, 0), Vector3.LEFT]],
	"energy_lamp": [[Vector3(0.29, 0.34, 0), Vector3.RIGHT], [Vector3(-0.29, 0.34, 0), Vector3.LEFT]],
	"wind_catcher": [[Vector3(0.45, 0.36, 0), Vector3.RIGHT], [Vector3(-0.45, 0.36, 0), Vector3.LEFT], [Vector3(0, 0.36, -0.45), Vector3.FORWARD]],
	"garden_bed": [[Vector3(1.05, 0.175, 0), Vector3.RIGHT], [Vector3(-1.05, 0.175, 0), Vector3.LEFT], [Vector3(0, 0.175, -1.05), Vector3.FORWARD]],
	"crusher": [[Vector3(0.68, 0.90, 0), Vector3.RIGHT], [Vector3(0, 0.90, -0.50), Vector3.FORWARD]],
	"harvester": [[Vector3(0, 0.36, -0.54), Vector3.FORWARD], [Vector3(0.40, 0.44, 0), Vector3.RIGHT], [Vector3(-0.40, 0.44, 0), Vector3.LEFT]],
	"purifier": [[Vector3(0, 0.44, -0.36), Vector3.FORWARD], [Vector3(0.72, 0.19, 0), Vector3.RIGHT], [Vector3(-0.72, 0.19, 0), Vector3.LEFT]],
	"crystal_bench": [[Vector3(0.95, 0.46, 0), Vector3.RIGHT], [Vector3(-0.95, 0.46, 0), Vector3.LEFT], [Vector3(0, 0.46, -0.36), Vector3.FORWARD]],
	"lift": [[Vector3(0.40, 0.42, -1.22), Vector3.RIGHT], [Vector3(-0.40, 0.42, -1.22), Vector3.LEFT], [Vector3(0, 0.42, -1.44), Vector3.FORWARD]],
}
const PORT_SIZE := { "generator": 0.165, "relay": 0.115, "sun_leaf": 0.12, "storm_rod": 0.125, "battery": 0.17, "energy_lamp": 0.115, "wind_catcher": 0.125,
	"garden_bed": 0.095, "crusher": 0.13, "harvester": 0.085, "purifier": 0.09, "crystal_bench": 0.13, "lift": 0.12 }


static var _meshes := {} # shape/style -> mesh with a plain version for the distance


## The mesh for a device that stands in the world. It looks like that of part_shapes.gd, which cannot
## know about the plain version.
static func world_mesh(shape: String, style: String) -> Mesh:
	var key := shape + "/" + style
	if not _meshes.has(key):
		build(Builder.new(hash(key)), shape, style)
	return _meshes[key]


## Whether this file has a model for the shape. If not, part_shapes.gd uses its older one.
static func has(shape: String) -> bool:
	return SOLIDS.has(shape)


static func build(b: Builder, shape: String, style: String) -> void:
	Look.register(shape)
	var f := Forge.new(b, shape)
	match shape:
		"generator": Energy.generator(f)
		"relay": Energy.relay(f)
		"sun_leaf": Energy.sun_leaf(f)
		"storm_rod": Energy.storm_rod(f)
		"battery": Energy.battery(f)
		"energy_lamp": Energy.energy_lamp(f)
		"wind_catcher": Energy.wind_catcher(f)
		"wind_wheel": Energy.wheel(f, Vector3.ZERO)
		"garden_bed": Utility.garden_bed(f, style)
		"crusher": Utility.crusher(f)
		"harvester": Utility.harvester(f)
		"purifier": Utility.purifier(f)
		"workbench": Utility.workbench(f)
		"crystal_bench": Utility.crystal_bench(f)
		"vault": Utility.vault(f)
		"lift": Utility.lift(f)
		"lift_plate": Utility.lift_plate(f)
	for port: Array in PORTS.get(shape, []):
		f.port(port[0], port[1], PORT_SIZE[shape], PORT_SIZE[shape] * 1.1)
	for entry: Array in SOLIDS[shape]:
		b.solid(entry[0], entry[1])
	_meshes[shape + "/" + style] = f.finished(Look.PartMaterials.get_material)
