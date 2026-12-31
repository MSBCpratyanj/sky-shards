extends RefCounted
## The materials of the ancient builders, see shaders/world/ancient.gdshader. There is one for each place (the five ruins and
## home), all with the same shader and textures: they differ in the colour of the stone, the moss, and in how much energy flows.

const STONE := 0
const PALE := 1
const DARK := 2
const BRONZE := 3
const ENERGY := 4
const LEAF := 5
const CYAN := 6
const VIOLET := 7
const WOOD := 8
const IRON := 9
const BARK := 10
const SOIL := 11
const EMBER := 12
const DUST := 13 ## sand, snow, ash, petals: soft heaps
const GROWTH := 14 ## mushrooms, coral, bones, ice, salt
const GLOW := 15 ## the parts of them that shine

const TIMBER_LAYER := 0
const ASHLAR_LAYER := 1
const SLATE_LAYER := 2
const FORGED_LAYER := 3

## In the order of the numbers above: [layer, tiles per metre, tint, spread between pieces, metallic, worn edges]
const LOOKS := [
	[ASHLAR_LAYER, 0.46, Color(0.72, 0.655, 0.665), 0.13, 0.0, 0.85],
	[ASHLAR_LAYER, 0.46, Color(0.86, 0.79, 0.785), 0.09, 0.0, 0.95],
	[ASHLAR_LAYER, 0.46, Color(0.52, 0.465, 0.49), 0.12, 0.0, 0.75],
	[FORGED_LAYER, 0.9, Color(0.66, 0.485, 0.335), 0.12, 0.32, 1.0],
	[-1, 1.0, Color.WHITE, 0.0, 0.0, 0.0],
	[-2, 1.0, Color.WHITE, 0.0, 0.0, 0.0],
	[-3, 1.0, Color(0.42, 0.96, 0.95), 0.0, 0.0, 0.0],
	[-3, 1.0, Color(0.78, 0.55, 1.0), 0.0, 0.0, 0.0],
	[TIMBER_LAYER, 0.75, Color(0.66, 0.51, 0.39), 0.14, 0.0, 0.6],
	[FORGED_LAYER, 1.5, Color(0.30, 0.29, 0.34), 0.06, 0.35, 0.8],
	[TIMBER_LAYER, 0.55, Color(0.62, 0.42, 0.46), 0.12, 0.0, 0.0],
	[SLATE_LAYER, 1.3, Color(0.36, 0.24, 0.20), 0.05, 0.0, 0.0],
	[-3, 1.0, Color(1.0, 0.66, 0.32), 0.0, 0.0, 0.0],
	[-4, 0.30, Color(0.80, 0.70, 0.52), 0.05, 0.0, 0.95],
	[-4, 0.55, Color(0.86, 0.80, 0.70), 0.10, 0.05, 0.6],
	[-4, 0.50, Color(0.60, 0.95, 0.85), 0.10, 0.7, 0.4],
]

## For the soft looks (layer -4) the last two are how much it shines and how rough it is.

## place -> [tint of the stone, energy, moss colour, how much moss, { look: its row here instead }]
## "_deep" behind a biome is the same inside its dungeon, where the light of the lamps is part of the mesh.
const PLACES := {
	"home": [Color(1.14, 1.12, 1.08), Color(0.22, 0.95, 1.0), Color(0.42, 0.47, 0.13), 0.60],
	"grove": [Color(1.0, 1.0, 0.98), Color(0.25, 1.0, 0.82), Color(0.36, 0.48, 0.13), 0.74],
	"quarry": [Color(1.10, 1.0, 0.88), Color(0.28, 0.95, 0.95), Color(0.50, 0.46, 0.18), 0.42],
	"marsh": [Color(0.88, 1.0, 1.02), Color(0.22, 0.88, 1.0), Color(0.24, 0.43, 0.20), 0.70],
	"hollow": [Color(0.90, 0.86, 0.98), Color(0.32, 0.86, 1.0), Color(0.20, 0.40, 0.40), 0.40],
	"storm": [Color(0.80, 0.84, 0.94), Color(0.38, 0.90, 1.0), Color(0.36, 0.42, 0.26), 0.36],
	"dunes": [Color(1.34, 1.10, 0.76), Color(0.16, 0.92, 0.90), Color(0.78, 0.60, 0.34), 0.34, { CYAN: [-3, 1.0, Color(0.25, 0.86, 0.92), 0.0, 0.0, 0.0], DUST: [-4, 0.30, Color(0.90, 0.68, 0.40), 0.05, 0.02, 0.95], GROWTH: [-4, 0.5, Color(0.80, 0.52, 0.30), 0.12, 0.0, 0.8], GLOW: [-4, 0.5, Color(1.0, 0.72, 0.34), 0.1, 0.7, 0.5] }],
	"frost": [Color(0.86, 0.98, 1.20), Color(0.38, 0.82, 1.0), Color(0.80, 0.90, 0.98), 0.46, { CYAN: [-3, 1.0, Color(0.55, 0.88, 1.0), 0.0, 0.0, 0.0], DUST: [-4, 0.25, Color(0.86, 0.93, 1.0), 0.03, 0.04, 0.85], GROWTH: [-4, 0.45, Color(0.58, 0.80, 0.94), 0.10, 0.12, 0.12], GLOW: [-4, 0.4, Color(0.50, 0.86, 1.0), 0.1, 0.65, 0.12] }],
	"ember": [Color(0.66, 0.58, 0.60), Color(1.0, 0.42, 0.12), Color(0.24, 0.20, 0.20), 0.36, { CYAN: [-3, 1.0, Color(1.0, 0.50, 0.20), 0.0, 0.0, 0.0], DUST: [-4, 0.32, Color(0.27, 0.23, 0.24), 0.06, 0.0, 0.95], GROWTH: [-4, 0.5, Color(0.30, 0.22, 0.23), 0.14, 0.0, 0.35], GLOW: [-4, 0.5, Color(1.0, 0.44, 0.12), 0.12, 1.2, 0.5] }],
	"mushroom": [Color(0.92, 0.84, 1.02), Color(0.42, 1.0, 0.66), Color(0.34, 0.26, 0.42), 0.58, { CYAN: [-3, 1.0, Color(0.55, 1.0, 0.75), 0.0, 0.0, 0.0], DUST: [-4, 0.32, Color(0.34, 0.26, 0.34), 0.06, 0.0, 0.95], GROWTH: [-4, 0.6, Color(0.84, 0.74, 0.70), 0.12, 0.04, 0.7], GLOW: [-4, 0.5, Color(0.62, 0.40, 1.0), 0.22, 0.75, 0.4] }],
	"coral": [Color(1.10, 0.92, 0.90), Color(0.20, 0.92, 0.95), Color(0.26, 0.50, 0.46), 0.50, { CYAN: [-3, 1.0, Color(0.35, 0.95, 0.90), 0.0, 0.0, 0.0], DUST: [-4, 0.30, Color(0.90, 0.80, 0.64), 0.04, 0.0, 0.9], GROWTH: [-4, 0.7, Color(0.98, 0.42, 0.42), 0.26, 0.08, 0.5], GLOW: [-4, 0.6, Color(1.0, 0.52, 0.70), 0.24, 0.6, 0.4] }],
	"blossom": [Color(1.22, 1.12, 1.10), Color(1.0, 0.52, 0.74), Color(0.52, 0.56, 0.28), 0.46, { CYAN: [-3, 1.0, Color(1.0, 0.62, 0.80), 0.0, 0.0, 0.0], DUST: [-4, 0.8, Color(0.98, 0.66, 0.76), 0.08, 0.05, 0.85], GROWTH: [-4, 0.6, Color(1.0, 0.72, 0.82), 0.10, 0.06, 0.8], GLOW: [-4, 0.5, Color(1.0, 0.60, 0.78), 0.1, 0.65, 0.5] }],
	"bones": [Color(0.94, 0.93, 0.86), Color(0.50, 1.0, 0.62), Color(0.44, 0.44, 0.34), 0.40, { CYAN: [-3, 1.0, Color(0.60, 1.0, 0.70), 0.0, 0.0, 0.0], DUST: [-4, 0.32, Color(0.56, 0.52, 0.44), 0.05, 0.0, 0.95], GROWTH: [-4, 0.8, Color(0.92, 0.86, 0.70), 0.08, 0.02, 0.6], GLOW: [-4, 0.5, Color(0.54, 1.0, 0.62), 0.1, 0.65, 0.5] }],
	"salt": [Color(1.26, 1.10, 1.14), Color(0.86, 0.56, 1.0), Color(0.92, 0.82, 0.84), 0.34, { CYAN: [-3, 1.0, Color(1.0, 0.70, 0.86), 0.0, 0.0, 0.0], DUST: [-4, 0.30, Color(0.98, 0.90, 0.90), 0.04, 0.03, 0.75], GROWTH: [-4, 0.5, Color(0.98, 0.78, 0.82), 0.12, 0.12, 0.15], GLOW: [-4, 0.5, Color(1.0, 0.62, 0.86), 0.14, 0.6, 0.12] }],
	"jungle": [Color(0.86, 0.98, 0.84), Color(0.72, 1.0, 0.30), Color(0.26, 0.46, 0.10), 0.84, { CYAN: [-3, 1.0, Color(0.72, 1.0, 0.42), 0.0, 0.0, 0.0], DUST: [-4, 0.36, Color(0.30, 0.25, 0.15), 0.06, 0.0, 0.95], GROWTH: [-4, 0.6, Color(0.42, 0.62, 0.22), 0.16, 0.02, 0.6], GLOW: [-4, 0.5, Color(1.0, 0.70, 0.30), 0.2, 0.7, 0.4] }],
}

static var _made := {}
static var _deep: Shader ## the same with the light of the lamps from the mesh


## `colours`: a line like those in PLACES for a place that is not among them.
static func of(where: String, colours: Array = []) -> ShaderMaterial:
	if _made.has(where):
		return _made[where]
	var here: Array = colours if not colours.is_empty() else PLACES.get(where.trim_suffix("_deep"), PLACES["home"])
	var own: Dictionary = here[4] if here.size() > 4 else {}
	var tints := PackedColorArray()
	var nature := PackedVector4Array()
	for i in LOOKS.size():
		var look: Array = own.get(i, LOOKS[i])
		var tint: Color = look[2]
		if look[0] == ASHLAR_LAYER:
			tint *= here[0] as Color
		tints.append(Color(tint, look[5]))
		nature.append(Vector4(look[0], look[1], look[3], look[4]))
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/world/ancient.gdshader")
	if where.ends_with("_deep"):
		if _deep == null:
			_deep = Shader.new()
			_deep.code = material.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define LAMPLIT")
		material.shader = _deep
	material.set_shader_parameter("albedo_tex", load("res://assets/textures/build_albedo.png"))
	material.set_shader_parameter("detail_tex", load("res://assets/textures/build_detail.png"))
	material.set_shader_parameter("moss_tex", load("res://assets/textures/moss_albedo.png"))
	material.set_shader_parameter("tints", tints)
	material.set_shader_parameter("nature", nature)
	material.set_shader_parameter("energy", here[1])
	material.set_shader_parameter("moss_tint", here[2])
	material.set_shader_parameter("moss", here[3])
	material.set_shader_parameter("power", 0.5)
	_made[where] = material
	return material
