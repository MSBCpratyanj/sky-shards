extends Node
## Graphics settings and quality presets. Created first by main.gd.
##
## Use from anywhere:
##   const Gfx = preload("res://scripts/core/gfx.gd")
##   Gfx.instance.value("ssao")
##   Gfx.instance.changed.connect(_on_gfx_changed)   # emitted after any change
##
## This node applies viewport-level settings (resolution scale, anti-aliasing, shadow
## map quality, LOD). atmosphere.gd applies Environment and sun settings, world.gd
## applies vegetation, effects.gd applies particles, player.gd applies fov.

signal changed
signal sound_changed(key: String) ## one of SOUND, see sound.gd

const SAVE_PATH := "user://graphics.cfg"
const PRESET_NAMES: Array[String] = ["low", "medium", "high", "ultra"]

## Keys marked F+ only do something on the Forward+ renderer.
## No preset uses SDFGI: its light changes in steps around the camera, and nobody has seen it on the large islands yet.
const PRESETS := {
	"low": {
		"render_scale": 0.75, "aa": "fxaa", "shadows": true, "shadow_size": 1024, "shadow_distance": 25.0,
		"shadow_splits": 1, "shadow_filter": 1, "ssao": false, "ssil": false, "ssr": false,
		"sdfgi": false, "volumetric_fog": false, "contact_shadows": false, "glow": false, "dof": false,
		"clouds": 1, "grass_density": 0.3, "grass_distance": 18.0, "particles": 0.4, "lod_threshold": 4.0,
	},
	"medium": {
		"render_scale": 0.85, "aa": "fxaa", "shadows": true, "shadow_size": 2048, "shadow_distance": 35.0,
		"shadow_splits": 1, "shadow_filter": 2, "ssao": false, "ssil": false, "ssr": false,
		"sdfgi": false, "volumetric_fog": false, "contact_shadows": false, "glow": true, "dof": false,
		"clouds": 1, "grass_density": 0.6, "grass_distance": 28.0, "particles": 0.7, "lod_threshold": 2.0,
	},
	"high": {
		"render_scale": 1.0, "aa": "taa", "shadows": true, "shadow_size": 4096, "shadow_distance": 60.0,
		"shadow_splits": 4, "shadow_filter": 3, "ssao": true, "ssil": true, "ssr": false,
		"sdfgi": false, "volumetric_fog": true, "contact_shadows": true, "glow": true, "dof": false,
		"clouds": 2, "grass_density": 1.0, "grass_distance": 45.0, "particles": 1.0, "lod_threshold": 1.0,
	},
	"ultra": {
		"render_scale": 1.0, "aa": "taa", "shadows": true, "shadow_size": 4096, "shadow_distance": 90.0,
		"shadow_splits": 4, "shadow_filter": 4, "ssao": true, "ssil": true, "ssr": true,
		"sdfgi": false, "volumetric_fog": true, "contact_shadows": true, "glow": true, "dof": true,
		"clouds": 3, "grass_density": 1.6, "grass_distance": 70.0, "particles": 1.0, "lod_threshold": 0.5,
	},
}
## Settings that are not part of a preset.
const OTHER := { "fov": 72.0, "mouse_sensitivity": 1.0, "vsync": true, "fps_limit": 0, "fullscreen": false, "show_fps": true,
	"ui_scale": 1.0, "hud_items": "recent", "hud_less": false, "tips": true, # see hud.gd
	"manual_scale": false } # manual_scale: the player picked render_scale, so use it exactly
## Kept in the same file, but nothing is drawn again when they change.
const SOUND := { "volume_master": 0.8, "volume_music": 0.7, "volume_effects": 0.8, "volume_ambience": 0.8, "volume_interface": 0.7, "mute_background": true }
const FORWARD_ONLY: Array[String] = ["ssil", "ssr", "sdfgi", "volumetric_fog", "contact_shadows"]

const AIDS := 1 << 18 ## layer of what is only there to help the player (bars, outlines, the light over a goal): pictures leave it out

static var instance: Node

var preset := "medium" ## "custom" once a single preset value was changed
var _values := {}


func _init() -> void:
	instance = self
	for key in OTHER:
		_values[key] = OTHER[key]
	_values.merge(SOUND)
	_values.merge(PRESETS[_detect_preset()], true)
	preset = _detect_preset()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var forced := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--preset="):
			forced = arg.trim_prefix("--preset=")
	if PRESETS.has(forced):
		apply_preset(forced)
	else:
		_load()
		_apply()
	get_viewport().size_changed.connect(_apply_scale)


## True on the full desktop renderer; false on the Compatibility and Mobile fallbacks.
static func is_forward() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## Current value. Forward+ only effects read as false on the other renderers.
func value(key: String) -> Variant:
	if key in FORWARD_ONLY and not is_forward():
		return false
	return _values[key]


func set_value(key: String, new_value: Variant) -> void:
	_values[key] = new_value
	if SOUND.has(key):
		sound_changed.emit(key)
		return
	if key == "render_scale":
		_values["manual_scale"] = true
	if PRESETS["low"].has(key):
		preset = "custom"
	_apply()


func apply_preset(preset_name: String) -> void:
	preset = preset_name
	_values.merge(PRESETS[preset_name], true)
	_values["manual_scale"] = false
	_apply()


## Called by the settings menu only, so tests never touch the player's settings.
func save() -> void:
	var file := ConfigFile.new()
	file.set_value("graphics", "preset", preset)
	for key in _values:
		file.set_value("graphics", key, _values[key])
	file.save(SAVE_PATH)


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK:
		return
	preset = file.get_value("graphics", "preset", preset)
	if PRESETS.has(preset): # as it is in this version of the game, not as it was when it was chosen
		_values.merge(PRESETS[preset], true)
	for key in _values:
		if OTHER.has(key) or SOUND.has(key) or not PRESETS.has(preset):
			_values[key] = file.get_value("graphics", key, _values[key])


## How much further than on medium the better models are used.
func reach() -> float:
	var threshold: float = value("lod_threshold")
	return 0.55 if threshold >= 4.0 else (1.0 if threshold > 1.0 else (1.8 if threshold > 0.5 else 2.4))


## Whether models for different distances melt into each other. It costs too much for weak graphics.
func melts() -> bool:
	return is_forward() and float(value("lod_threshold")) <= 1.0


static func _detect_preset() -> String:
	if not is_forward():
		return "low"
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return "high"
	return "medium"


## Models are seen from `from` to `to` metres (0 = without end). The low preset changes to simpler ones sooner, high
## and ultra later.
func show_between(node: GeometryInstance3D, from: float, to: float) -> void:
	node.set_meta("seen", Vector2(from, to))
	node.add_to_group("seen_between")
	_set_range(node)


func _set_range(node: GeometryInstance3D) -> void:
	var share := reach()
	var seen: Vector2 = node.get_meta("seen")
	node.visibility_range_begin = seen.x * share
	node.visibility_range_end = seen.y * (share if seen.y < 400.0 or share > 1.0 else 1.0)


func _apply() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport()
	_apply_scale()
	var aa: String = value("aa")
	view.use_taa = aa == "taa" and is_forward()
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == "fxaa" and is_forward() else Viewport.SCREEN_SPACE_AA_DISABLED
	# The Compatibility renderer has no FXAA/TAA, so it uses 2x MSAA instead.
	view.msaa_3d = Viewport.MSAA_2X if aa == "msaa" or (aa != "off" and not is_forward()) else Viewport.MSAA_DISABLED
	view.mesh_lod_threshold = value("lod_threshold")
	RenderingServer.directional_shadow_atlas_set_size(value("shadow_size"), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(value("shadow_filter"))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value("vsync") and not _benchmarking() else DisplayServer.VSYNC_DISABLED)
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if full != value("fullscreen"):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)
	Engine.max_fps = value("fps_limit")
	for node: GeometryInstance3D in get_tree().get_nodes_in_group("seen_between"):
		_set_range(node)
	changed.emit()


## Integrated and fallback graphics keep drawing the 3D view at about 720p in larger
## windows (the HUD stays sharp), unless the player chose a render resolution.
func _apply_scale() -> void:
	var view := get_viewport()
	var scale: float = value("render_scale")
	var strong := is_forward() and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	if not strong and not value("manual_scale"):
		scale *= minf(720.0 / maxf(view.get_visible_rect().size.y * view.get_screen_transform().get_scale().y, 1.0), 1.0)
	view.scaling_3d_scale = clampf(scale, 0.4, 1.0)
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 and is_forward() else Viewport.SCALING_3D_MODE_BILINEAR


func _benchmarking() -> bool:
	if "--script" in OS.get_cmdline_args(): # tests run hidden, where there is no screen to wait for
		return true
	return "--bench" in OS.get_cmdline_user_args()
