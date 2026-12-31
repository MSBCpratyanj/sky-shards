extends Node3D
## Sun, moon, sky, fog and every Environment setting. Runs the day and night cycle.
##
## `time_of_day` can be changed at any moment. The look of each hour is in KEYS.

const Gfx := preload("res://scripts/core/gfx.gd")

const SUNRISE := 5.4
const SUNSET := 19.0
const SUN_HEIGHT := 62.0 ## degrees above the horizon at noon
const MOONRISE := 18.4
const MOONSET := 6.0
const MOON_HEIGHT := 40.0
## The lights never shine flatter than this. Lower angles stretch shadows until they flicker.
const MIN_LIGHT_ANGLE := 12.0
## The sun, the sky and the fog move in steps of this many hours. Moving them every frame would
## make the shadow edges crawl and would rebuild the ambient light all the time.
const STEP_HOURS := 0.01

const COLUMNS: Array[String] = ["hour", "zenith", "middle", "horizon_sun", "horizon_far", "sun_color",
	"cloud_lit", "cloud_shade", "ambient", "sun_energy", "ambient_energy", "coverage"]
const KEYS := [
	[0.0, "070b22", "121b45", "2c3f78", "222c60", "ffb27a", "6277b4", "161d42", "7f92dc", 0.0, 1.90, 0.44],
	[4.6, "0b1030", "20235a", "55508c", "2b3168", "ffb27a", "6a78b4", "1c2149", "8792d8", 0.0, 1.90, 0.46],
	[5.4, "22306f", "655a9c", "f09a78", "7a6aa4", "ffa060", "e0a0a0", "4d487f", "a49ad6", 1.0, 1.60, 0.50],
	[6.2, "3558a4", "8f92c8", "ffc98a", "dba4b4", "ffb870", "ffd9b0", "7d78ac", "b7aede", 2.1, 1.15, 0.50],
	[8.5, "2b68c0", "6caee4", "f6dab4", "bcd4e4", "ffdfae", "fff4e2", "8093c4", "acc2ee", 2.0, 0.70, 0.46],
	[12.0, "2060c4", "57aee6", "bfe6ea", "aedcea", "fff0d8", "ffffff", "7f9fcc", "a8c6f0", 1.9, 0.66, 0.45],
	[15.0, "2a55b6", "6c9cdc", "f8d2ac", "d8c0d4", "ffdcaa", "ffeed8", "7f8cc2", "b0b8ec", 2.2, 0.74, 0.48],
	[16.5, "2c40a2", "7f74c8", "ffae72", "ee9aa0", "ffbe78", "ffdcb4", "7468aa", "b0a4e2", 2.8, 0.92, 0.50],
	[17.8, "2c3592", "8a62b4", "ffa468", "e28ca0", "ffac6c", "ffc49a", "76609f", "ac94da", 2.6, 1.05, 0.52],
	[18.6, "272a7c", "844c9e", "ff8a5c", "c86c98", "ff8c54", "ff9e84", "63498c", "b4a0d8", 2.2, 1.35, 0.52],
	[19.4, "171a50", "4c357e", "c85c7c", "5f4688", "ff7a50", "a8689c", "382f68", "a49cd4", 0.0, 1.95, 0.48],
	[20.6, "0a0e2c", "1a2152", "3a4684", "283068", "ffb27a", "6478b4", "1a2048", "808fdc", 0.0, 1.90, 0.44],
]

static var _clock_registered := false

var time_of_day := 16.5 ## hours, 0 to 24
var day_minutes := 20.0 ## real minutes for a full day, 0 stops the clock
var picture_hour := -1.0 ## the hour that is shown while a picture is taken, see photo_mode.gd; the clock does not change. -1 = none

## What the weather adds, see set_weather(). With zeros everything looks as KEYS says.
var overcast := 0.0 ## below 0 the sky is clearer than usual
var mist := 0.0
var indoors := {} ## fog, density, ambient, strength of a dungeon while one is in there; {} = under the sky
var breeze := 0.0 ## on top of the usual wind; -0.5 = still air
var flash := 0.0 ## the light of a distant bolt
var wind_way := Vector2(0.85, 0.53) ## where the wind blows
var gust := 0.0 ## -1..1, the slow breathing of the wind

## The air of an isle of the outer sky, see outer/climate.gd. With a share of 0 everything looks as KEYS says.
var air_share := 0.0
var air_color := Color.WHITE ## of the fog
var air_light := Color.WHITE ## what sun and sky are multiplied with
var air_fog := 0.0 ## added to the density of the fog

var _sun := DirectionalLight3D.new()
var _moon := DirectionalLight3D.new()
var _env := Environment.new()
var _camera_attributes := CameraAttributesPractical.new()
var _sky_material := ShaderMaterial.new()
var _applied_hour := -1.0
var _hour_before := 0.0
var _clock := 0.0
var _cloud_drift := Vector2.ZERO
var _shadows := true
var _weather_shown := Vector2.ZERO
var _weather_wait := 0.0
var _air_shown := Vector3.ZERO
var _ambient := 1.0
var cave := 0.0 ## how deep in a cave the camera is: less light from the sky
var _cave := 0.0
var _flashed := false


func _init() -> void:
	# The sky shaders need this global before they compile (see sky.gdshaderinc).
	if not _clock_registered and not ProjectSettings.has_setting("shader_globals/sky_clock"):
		_clock_registered = true
		RenderingServer.global_shader_parameter_add("sky_clock", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)


func _ready() -> void:
	for light: DirectionalLight3D in [_sun, _moon]:
		light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		light.directional_shadow_fade_start = 0.75
		add_child(light)
	_moon.light_color = Color("9db8ff")
	_moon.light_specular = 0.7

	_build_environment()
	Gfx.instance.changed.connect(_apply_quality)
	_apply_quality()
	_apply_time()
	_process(0.0)


func _process(delta: float) -> void:
	if day_minutes > 0.0:
		time_of_day = fposmod(time_of_day + delta * 24.0 / (day_minutes * 60.0), 24.0)
	_weather_wait -= delta
	if absf(time_of_day - _applied_hour) >= STEP_HOURS or _weather_wait <= 0.0 and (_weather_shown.distance_to(Vector2(overcast, mist)) > 0.004 or _air_shown.distance_to(_air_now()) > 0.006):
		_apply_time()
	if flash > 0.0 or _flashed or absf(_cave - cave) > 0.002: # only the soft light changes, so the sky need not be drawn again
		_flashed = flash > 0.0
		_cave = lerpf(_cave, cave, minf(delta * 2.5, 1.0))
		_env.ambient_light_energy = _soft_light()
	_clock += delta
	_update_wind(delta)


## Clouds, fog (0..1) and wind that the weather adds. May be called every frame.
func set_weather(clouds: float, fog: float, wind: float) -> void:
	overcast = clouds
	mist = fog
	breeze = wind


## 0 by day, 1 at night, with a smooth change at dusk and dawn.
func night_amount() -> float:
	return _night_at(time_of_day)


## The same for what is seen: lamps ask this one. It only differs while a picture is taken.
func night_shown() -> float:
	return _night_at(_hour_shown())


static func _night_at(hour: float) -> float:
	if hour > 12.0:
		return smoothstep(18.2, 20.2, hour)
	return 1.0 - smoothstep(4.6, 6.3, hour)


func _hour_shown() -> float:
	return picture_hour if picture_hour >= 0.0 else time_of_day


## Shows another hour without changing the clock; -1 for the real one again.
func show_hour(hour: float) -> void:
	if hour >= 0.0:
		if picture_hour < 0.0:
			_hour_before = _applied_hour
		picture_hour = fposmod(hour, 24.0)
		_apply_time()
	elif picture_hour >= 0.0: # exactly as it looked before; from there it goes on in the usual steps
		picture_hour = _hour_before
		_apply_time()
		picture_hour = -1.0
		_applied_hour = _hour_before


func environment() -> Environment:
	return _env


# --- Setup ------------------------------------------------------------------

func _build_environment() -> void:
	_sky_material.set_shader_parameter("shape_noise", _noise_texture(FastNoiseLite.TYPE_CELLULAR, 0.012, 7))
	_sky_material.set_shader_parameter("detail_noise", _noise_texture(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.016, 21))
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL # spreads each update over several frames

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.55
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 6.0
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.02
	_env.adjustment_saturation = 0.94

	# Only values above the threshold glow: crystals, lamps and the sun.
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_env.glow_intensity = 0.35
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.15
	_env.glow_hdr_scale = 1.5
	_env.glow_hdr_luminance_cap = 8.0
	# Every further level costs another blur pass, so stop at a halo of moderate width.
	var levels: Array[float] = [0.0, 0.9, 0.7, 0.45, 0.0, 0.0, 0.0]
	for i in levels.size():
		_env.set_glow_level(i, levels[i])

	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_aerial_perspective = 0.7
	_env.fog_sky_affect = 0.0
	_env.fog_height = -5.0
	_env.fog_height_density = 0.035

	_env.ssao_radius = 1.1
	_env.ssao_intensity = 1.8
	_env.ssao_power = 1.5
	_env.ssr_max_steps = 32
	_env.ssr_fade_in = 0.2
	_env.ssr_fade_out = 1.5
	_env.sdfgi_cascades = 4
	_env.sdfgi_min_cell_size = 0.25
	_env.sdfgi_use_occlusion = true
	_env.volumetric_fog_length = 72.0
	_env.volumetric_fog_detail_spread = 2.0
	_env.volumetric_fog_anisotropy = 0.5
	_env.volumetric_fog_ambient_inject = 0.25
	_env.volumetric_fog_sky_affect = 0.15

	_camera_attributes.dof_blur_far_distance = 70.0
	_camera_attributes.dof_blur_far_transition = 90.0
	_camera_attributes.dof_blur_amount = 0.015

	if Gfx.is_forward():
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 30.0, 80.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 3, 30.0, 80.0)
		RenderingServer.environment_set_ssr_half_size(true)
		RenderingServer.gi_set_use_half_resolution(true)
		RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_8)
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
		RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_LOW, false)

	var world_environment := WorldEnvironment.new()
	world_environment.environment = _env
	if Gfx.is_forward():
		world_environment.camera_attributes = _camera_attributes
	add_child(world_environment)


## Seamless noise, made on a background thread.
func _noise_texture(type: FastNoiseLite.NoiseType, frequency: float, noise_seed: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = type
	noise.frequency = frequency
	noise.seed = noise_seed
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.5
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var texture := NoiseTexture2D.new()
	texture.width = 512
	texture.height = 512
	texture.seamless = true
	texture.seamless_blend_skirt = 0.25
	texture.generate_mipmaps = true
	texture.invert = type == FastNoiseLite.TYPE_CELLULAR # round puffs instead of cells
	texture.noise = noise
	return texture


# --- Graphics settings ------------------------------------------------------

func _apply_quality() -> void:
	var gfx := Gfx.instance
	_shadows = gfx.value("shadows")
	for light: DirectionalLight3D in [_sun, _moon]:
		light.directional_shadow_max_distance = gfx.value("shadow_distance")
		match int(gfx.value("shadow_splits")):
			1:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			2:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				light.directional_shadow_split_1 = 0.28
			_:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				light.directional_shadow_split_1 = 0.10
				light.directional_shadow_split_2 = 0.25
				light.directional_shadow_split_3 = 0.52
		light.directional_shadow_blend_splits = int(gfx.value("shadow_splits")) > 1
		# A light with a size gives shadows that soften with distance, but it costs many more
		# samples and needs more bias. The lower presets use an even blur instead.
		var sized := int(gfx.value("shadow_filter")) >= 3 and Gfx.is_forward()
		light.light_angular_distance = 0.4 if sized else 0.0
		light.shadow_blur = 1.0 if sized else 1.5

	_env.ssao_enabled = gfx.value("ssao")
	# Godot has no screen-space contact shadows. Letting a tighter, stronger SSAO also darken
	# direct light gives the same grounding where objects meet the floor.
	var contact: bool = gfx.value("contact_shadows")
	_env.ssao_light_affect = 0.45 if contact else 0.15
	_env.ssao_detail = 1.0 if contact else 0.5
	_env.ssil_enabled = gfx.value("ssil")
	_env.ssr_enabled = gfx.value("ssr")
	# SDFGI renders white, unlit surfaces on the Intel UHD 770 (Godot 4.7.2, stock scene too),
	# so Intel gets wider and stronger SSIL for its bounce light instead.
	var wants_gi: bool = gfx.value("sdfgi")
	var gi_broken := RenderingServer.get_video_adapter_vendor().containsn("intel")
	_env.sdfgi_enabled = wants_gi and not gi_broken
	_env.ssil_radius = 7.0 if wants_gi and gi_broken else 4.0
	_env.ssil_intensity = 1.3 if wants_gi and gi_broken else 0.8
	_env.volumetric_fog_enabled = gfx.value("volumetric_fog")
	_env.glow_enabled = gfx.value("glow")
	if Gfx.is_forward():
		_camera_attributes.dof_blur_far_enabled = gfx.value("dof")

	var clouds := int(gfx.value("clouds"))
	var marched := clouds >= 2 and Gfx.is_forward()
	var shader: Shader = load("res://shaders/sky/sky_high.gdshader" if marched else "res://shaders/sky/sky.gdshader")
	if _sky_material.shader != shader:
		_sky_material.shader = shader
	_sky_material.set_shader_parameter("cloud_steps", [1, 6, 12][clampi(clouds, 1, 3) - 1] if marched else 1)
	_apply_time() # fog density depends on the settings


# --- Time of day ------------------------------------------------------------

## The air as one value, so that going from one isle to another through a gate is noticed too.
func _air_now() -> Vector3:
	return Vector3(air_color.r + air_light.b, air_color.b + air_light.g, 1.0 + air_fog * 100.0) * air_share


func _apply_time() -> void:
	_applied_hour = time_of_day
	_weather_shown = Vector2(overcast, mist)
	_air_shown = _air_now()
	_weather_wait = 0.2
	var hour := _hour_shown()
	var look := _look_at_hour(hour)
	var grey := clampf(overcast, 0.0, 1.0)
	if overcast != 0.0 or mist > 0.0:
		look["coverage"] = lerpf(look["coverage"], 0.86, grey) if overcast > 0.0 else look["coverage"] * (1.0 + overcast)
		for key: String in ["zenith", "middle", "horizon_sun", "horizon_far", "cloud_lit", "cloud_shade"]:
			look[key] = _dull(look[key], maxf(grey, mist * 0.7))
		look["sun_color"] = (look["sun_color"] as Color).lerp(Color("e8ecf4"), 0.6 * grey)
		look["sun_energy"] *= 1.0 - 0.72 * grey - 0.35 * mist * (1.0 - grey)
		look["ambient_energy"] *= 1.0 - 0.12 * grey
	if air_share > 0.0:
		look["sun_color"] = (look["sun_color"] as Color) * Color.WHITE.lerp(air_light, air_share)
		look["ambient"] = (look["ambient"] as Color) * Color.WHITE.lerp(air_light, air_share * 0.7)
		for key: String in ["horizon_sun", "horizon_far"]: # its light is that of the hour, only the hue changes
			var low: Color = look[key]
			look[key] = low.lerp(air_color * (low.get_luminance() / maxf(air_color.get_luminance(), 0.05)), 0.55 * air_share)
	var night := _night_at(hour)

	# The sun crosses the sky from behind the start view to the right of the planet.
	var day_part := (hour - SUNRISE) / (SUNSET - SUNRISE)
	var night_length := 24.0 - (SUNSET - SUNRISE)
	var night_part := fposmod(hour - SUNSET, 24.0) / night_length
	var is_day := day_part >= 0.0 and day_part <= 1.0
	var sun_angle := SUN_HEIGHT * pow(sin(PI * day_part), 1.3) if is_day else -50.0 * sin(PI * night_part)
	var sun_turn := 127.0 - 180.0 * day_part if is_day else -53.0 - 180.0 * night_part
	var sun_dir := _direction(sun_turn, sun_angle)

	var moon_part := fposmod(hour - MOONRISE, 24.0) / fposmod(MOONSET - MOONRISE, 24.0)
	var moon_angle := MOON_HEIGHT * pow(sin(PI * moon_part), 0.6) if moon_part < 1.0 else -30.0
	var moon_dir := _direction(lerpf(20.0, -85.0, moon_part), moon_angle)

	# One light fades out completely before the other starts, so only one casts shadows.
	var sun_energy: float = look["sun_energy"] * smoothstep(-0.4, 3.0, sun_angle)
	var moon_energy := 0.6 * smoothstep(3.0, 14.0, moon_angle) * smoothstep(0.55, 1.0, night) * (1.0 - 0.6 * grey)
	_set_light(_sun, _direction(sun_turn, maxf(sun_angle, MIN_LIGHT_ANGLE)), sun_energy)
	_set_light(_moon, _direction(lerpf(20.0, -85.0, moon_part), maxf(moon_angle, MIN_LIGHT_ANGLE)), moon_energy)
	_sun.light_color = look["sun_color"]
	_sun.light_volumetric_fog_energy = 1.0

	for key: String in ["zenith", "middle", "horizon_sun", "horizon_far", "sun_color", "cloud_lit", "cloud_shade", "coverage"]:
		_sky_material.set_shader_parameter(key, look[key])
	_sky_material.set_shader_parameter("sun_dir", sun_dir)
	_sky_material.set_shader_parameter("moon_dir", moon_dir)
	_sky_material.set_shader_parameter("cloud_light_dir",
			(sun_dir.lerp(moon_dir, smoothstep(0.3, 0.8, night)) + Vector3.UP * 0.15).normalized())
	_sky_material.set_shader_parameter("sun_visible", smoothstep(-7.0, 2.0, sun_angle) * (1.0 - 0.92 * grey))
	_sky_material.set_shader_parameter("night", night)

	_env.ambient_light_color = look["ambient"]
	_ambient = look["ambient_energy"]
	_env.ambient_light_energy = _soft_light()
	var fog: Color = (look["horizon_far"] as Color).lerp(look["horizon_sun"], 0.35).lerp(look["middle"], 0.3)
	if mist > 0.0:
		fog = fog.lerp(Color(1, 1, 1) * (fog.get_luminance() * 1.12), 0.5 * mist)
	if air_share > 0.0:
		fog = fog.lerp(air_color * (fog.get_luminance() / maxf(air_color.get_luminance(), 0.05)), 0.7 * air_share)
	_env.fog_light_color = fog
	_env.fog_sky_affect = 0.85 * smoothstep(0.15, 1.0, mist)
	_env.fog_light_energy = 1.0
	_env.fog_sun_scatter = 0.12 * (1.0 - night) * (1.0 - grey)
	_env.fog_density = (0.00062 if _env.volumetric_fog_enabled else 0.00095) + 0.034 * mist * mist + 0.004 * minf(mist * 4.0, 1.0) * grey + air_fog * air_share
	_env.volumetric_fog_albedo = fog.lerp(Color.WHITE, 0.5)
	var low_sun := 1.0 - smoothstep(10.0, 45.0, sun_angle)
	_env.volumetric_fog_density = lerpf(0.004, 0.008, low_sun) + 0.012 * mist

	_env.background_mode = Environment.BG_SKY if indoors.is_empty() else Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if indoors.is_empty() else Environment.AMBIENT_SOURCE_COLOR
	if not indoors.is_empty():
		_apply_indoors()
	RenderingServer.global_shader_parameter_set("night_amount", night)


## No sun, no moon and no sky in a closed place far from the world: beyond the reach of the shadows they would light its walls.
func _apply_indoors() -> void:
	for light: DirectionalLight3D in [_sun, _moon]:
		light.visible = false
		light.shadow_enabled = false
	_env.background_color = (indoors["fog"] as Color).darkened(0.5)
	_env.ambient_light_color = indoors["ambient"]
	_ambient = indoors["strength"]
	_env.ambient_light_energy = _soft_light()
	_env.fog_light_color = indoors["fog"]
	_env.fog_sky_affect = 1.0
	_env.fog_sun_scatter = 0.0
	_env.fog_density = indoors["density"]
	_env.volumetric_fog_albedo = indoors["fog"]
	_env.volumetric_fog_density = 0.0


## What reaches the water, for underwater.gd: where the light comes from, how strong it is, and the colours of the sky.
func light_in_water() -> Dictionary:
	var sun := _sun if _sun.light_energy >= _moon.light_energy or not _moon.visible else _moon
	var energy := sun.light_energy * (1.0 if Gfx.is_forward() else 2.0) if sun.visible else 0.0
	return { "way": sun.global_basis.z, "light": sun.light_color * clampf(energy / 1.5, 0.0, 1.0), "cave": _cave,
		"sky_high": _sky_material.get_shader_parameter("zenith"), "sky_low": _sky_material.get_shader_parameter("horizon_far") }


func _soft_light() -> float:
	return _ambient * (1.0 + 1.1 * flash * (1.0 - _cave)) * (1.0 - 0.62 * _cave)


## A color under clouds: grey, and a little darker.
static func _dull(color: Color, amount: float) -> Color:
	var light := color.get_luminance()
	return color.lerp(Color(light * 0.92, light * 0.98, light * 1.10), 0.72 * amount) * Color(1.0 - 0.28 * amount, 1.0 - 0.27 * amount, 1.0 - 0.22 * amount)


func _set_light(light: DirectionalLight3D, towards: Vector3, energy: float) -> void:
	light.visible = energy > 0.002
	# Compatibility adds shadowed light after the sRGB conversion, which makes it brighter.
	light.light_energy = energy if Gfx.is_forward() else energy * 0.5
	light.shadow_enabled = _shadows and light.visible
	# Flat light needs more bias against stripes, steep light needs less to keep contact.
	var slope := inverse_lerp(0.85, sin(deg_to_rad(MIN_LIGHT_ANGLE)), clampf(towards.y, 0.0, 0.85))
	light.shadow_bias = lerpf(0.05, 0.10, slope) * (1.0 if Gfx.is_forward() else 1.6)
	light.shadow_normal_bias = lerpf(2.0, 3.6, slope)
	light.basis = Basis.looking_at(-towards, Vector3.UP)


## Unit vector towards a place in the sky. `turn` 0 is +X and -90 is -Z, the start view.
static func _direction(turn: float, angle: float) -> Vector3:
	var flat := cos(deg_to_rad(angle))
	return Vector3(cos(deg_to_rad(turn)) * flat, sin(deg_to_rad(angle)), sin(deg_to_rad(turn)) * flat)


static func _look_at_hour(hour: float) -> Dictionary:
	var next := 0
	while next < KEYS.size() and KEYS[next][0] <= hour:
		next += 1
	var a: Array = KEYS[next - 1]
	var b: Array = KEYS[next % KEYS.size()]
	var end: float = b[0] if next < KEYS.size() else 24.0
	var weight: float = (hour - a[0]) / (end - a[0])
	var look := {}
	for i in range(1, COLUMNS.size()):
		if a[i] is String:
			look[COLUMNS[i]] = Color(a[i] as String).lerp(Color(b[i] as String), weight)
		else:
			look[COLUMNS[i]] = lerpf(a[i], b[i], weight)
	return look


# --- Wind -------------------------------------------------------------------

func _update_wind(delta: float) -> void:
	# Slow sines of unrelated length: calm air with a gust now and then.
	gust = sin(_clock * 0.21) * 0.5 + sin(_clock * 0.53 + 1.7) * 0.3 + sin(_clock * 1.07 + 4.0) * 0.2
	var strength := (0.75 + 0.2 * gust + 0.55 * smoothstep(0.35, 0.95, gust)) * (1.0 + 0.75 * breeze)
	var turn := 0.56 + 0.25 * sin(_clock * 0.037)
	wind_way = Vector2(cos(turn), sin(turn))
	RenderingServer.global_shader_parameter_set("wind", Vector3(wind_way.x, wind_way.y, strength))

	_cloud_drift = (_cloud_drift + Vector2(0.85, 0.53) * delta * 0.0011 * (1.0 + 2.5 * maxf(breeze, 0.0))).posmod(1000.0)
	RenderingServer.global_shader_parameter_set("sky_clock", Vector3(_cloud_drift.x, _cloud_drift.y, fmod(_clock, 3600.0)))
