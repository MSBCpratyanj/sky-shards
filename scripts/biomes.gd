extends RefCounted
## What grows and stands on the isles of the outer sky. Each biome has a file scripts/biomes/<biome>.gd, which is only
## loaded when one of its isles is in the sky of this home. It has
##
##   static func kinds(world: Node3D) -> Dictionary    name -> [resource, title, variants, least, most], as in world.gd _make_kinds().
##                                                     resource "" = it only stands there. A variant: { near, far, shadow, distant, mass,
##                                                     shapes, contact, seen, glow }, see world.gd and land_field.gd
##   static func plants() -> Dictionary                name -> ArrayMesh, small plants for the meadows, as in _make_small_plants()
##   const LOOKS := { title: [shape, [colours], metres] }   optional, how the map draws what stands there, see map_picture.gd
##
## Names must not be used by another biome or by world.gd; begin them with the biome: "dunes_palm".

const FOLDER := "res://scripts/biomes/"

static var _kinds := {} ## biome -> kinds, so that a second isle or home does not build them again
static var _plants := {}


static func exists(biome: String) -> bool:
	return ResourceLoader.exists(FOLDER + biome + ".gd")


static func kinds(biome: String, world: Node3D) -> Dictionary:
	if not _kinds.has(biome):
		_kinds[biome] = load(FOLDER + biome + ".gd").kinds(world) if exists(biome) else {}
	return _kinds[biome]


static func plants(biome: String) -> Dictionary:
	if not _plants.has(biome):
		_plants[biome] = load(FOLDER + biome + ".gd").plants() if exists(biome) else {}
	return _plants[biome]


static func looks(biome: String) -> Dictionary:
	return load(FOLDER + biome + ".gd").get_script_constant_map().get("LOOKS", {}) if exists(biome) else {}
