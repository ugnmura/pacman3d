class_name PlayerPostProcessing
extends Node3D
## Port of PlayerPostProcessing.cs. The 3D world is rendered into the player's
## SubViewport (a sibling of the camera); this node drives the uniforms of the
## full-screen post_fx shader (res/shaders/post_fx.gdshader), a canvas_item
## shader on a full-rect ColorRect that samples the viewport texture. It applies
## the Unity pre-stack (DigitalGlitch / AnalogGlitch / ShockWave) plus the
## volume-profile ColorGrading white balance, ChromaticAberration and Vignette.

const DIGITAL_GLITCH_INTENSITY := 0.5
const SCAN_LINE_JITTER_INTENSITY := 0.5
const HORIZONTAL_SHAKE_INTENSITY := 0.5
const COLOR_DRIFT_INTENSITY := 0.5
const NORMAL_WHITE_BALANCE := -50.0
const POWER_PELLET_WHITE_BALANCE := 50.0
const NORMAL_CA := 0.2
const POWER_PELLET_CA := 1.0

@export var post_material: ShaderMaterial

var _glitch_value := 0.0
var _power_pellet := false
var _respawn_anim_time := 0.0
var _respawn_start := -1.0
var _glitch_out := false
var _shock_start := -1.0
var _shock_speed := 1.0
var _view: SubViewport = null


func _ready() -> void:
	# This node lives at Player/WorldView/Main Camera/PlayerPostProcessing, so:
	#   "../.."   -> WorldView (the SubViewport)
	#   "../../.." -> the player root (a Node3D in the main world)
	_view = get_node("../..") as SubViewport
	if _view:
		# A SubViewport owns its own world by default; point it at the MAIN
		# world so it renders the whole game (Godot 4.7: SubViewport is a plain
		# Node, so the world must be set explicitly).
		_view.world_3d = (get_node("../../..") as Node3D).get_world_3d()
		if post_material:
			post_material.set_shader_parameter("tex", _view.get_texture())
	Events.power_pellet_collect.connect(_on_power_pellet_start)
	Events.power_pellet_end.connect(_on_power_pellet_end)
	Events.player_die.connect(_on_glitch_out)
	set_glitch_intensity(0)
	_apply_static()


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_pellet_start):
		Events.power_pellet_collect.disconnect(_on_power_pellet_start)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)
	if Events.player_die.is_connected(_on_glitch_out):
		Events.player_die.disconnect(_on_glitch_out)


func _process(_delta: float) -> void:
	if _view:
		var root_size := get_tree().root.size
		if root_size.x > 0 and root_size.y > 0 and _view.size != root_size:
			_view.size = root_size
	if post_material == null:
		return

	var dig := 0.0
	var sl := 0.0
	var shake := 0.0
	var drift := 0.0
	var vj_amount := 0.0

	if Events.can_interact and not _glitch_out:
		dig = lerpf(0.0, DIGITAL_GLITCH_INTENSITY, _glitch_value)
		sl = lerpf(0.0, SCAN_LINE_JITTER_INTENSITY, _glitch_value)
		shake = lerpf(0.0, HORIZONTAL_SHAKE_INTENSITY, _glitch_value)
		drift = lerpf(0.0, COLOR_DRIFT_INTENSITY, _glitch_value)
	elif _glitch_out:
		dig = 0.9
		sl = 1.0
		shake = 1.0
		drift = 1.0

	# Respawn animation override (port of ResetPlayer): lerp full glitch to 0
	# over respawnAnimationTime with a *4 easing factor, plus a vertical-jump
	# ping-pong.
	if _respawn_start >= 0.0:
		var x := Time.get_ticks_msec() / 1000.0 - _respawn_start
		var t := clampf(x / maxf(_respawn_anim_time, 0.001), 0.0, 1.0)
		var scale := t * 4.0
		dig = clampf(lerpf(0.9, 0.0, scale), 0.0, 1.0)
		sl = clampf(lerpf(1.0, 0.0, scale), 0.0, 1.0)
		shake = clampf(lerpf(1.0, 0.0, scale), 0.0, 1.0)
		drift = clampf(lerpf(1.0, 0.0, scale), 0.0, 1.0)
		var vj := fmod(t * 2.0, 2.0)
		vj_amount = 1.0 - absf(vj - 1.0)
		if t >= 1.0:
			_respawn_start = -1.0

	_set_glitch_uniforms(dig, sl, shake, drift, vj_amount)

	var now := Time.get_ticks_msec() / 1000.0
	post_material.set_shader_parameter("gl_time", now)
	post_material.set_shader_parameter("dg_time", now)
	# original: verticalJumpTime += dt * vjump * 11.3; here vjump is the
	# respawn ping-pong so we fold its magnitude into the time param.
	post_material.set_shader_parameter("gl_vertical_jump_time", fmod(now * 11.3, 1.0) * vj_amount)
	post_material.set_shader_parameter("gl_color_drift_time", fmod(now * 606.11, 10000.0))

	# ShockWave (port of ShockWave.CreateShockWave / the 1/speed auto-disable).
	if _shock_start >= 0.0:
		var st := now - _shock_start
		if st < 1.0 / maxf(_shock_speed, 0.001):
			post_material.set_shader_parameter("sw_active", 1.0)
			post_material.set_shader_parameter("sw_time", st)
		else:
			post_material.set_shader_parameter("sw_active", 0.0)
			_shock_start = -1.0


func _set_glitch_uniforms(dig: float, sl: float, shake: float, drift: float, vj_amount: float) -> void:
	post_material.set_shader_parameter("dg_intensity", dig)
	# AnalogGlitch param mapping from AnalogGlitchRenderer.cs:
	#   sl_thresh = clamp01(1 - jitter*1.2);  sl_disp = 0.002 + jitter^3 * 0.05
	var sl_thresh := clampf(1.0 - sl * 1.2, 0.0, 1.0)
	var sl_disp := 0.002 + pow(sl, 3.0) * 0.05
	post_material.set_shader_parameter("gl_scanline_thresh", sl_thresh)
	post_material.set_shader_parameter("gl_scanline_jitter", sl_disp)
	post_material.set_shader_parameter("gl_vertical_jump_amount", vj_amount)
	post_material.set_shader_parameter("gl_horizontal_shake", shake * 0.2)
	post_material.set_shader_parameter("gl_color_drift_amount", drift * 0.04)


func set_glitch_intensity(glitch_value: float) -> void:
	_glitch_value = clampf(glitch_value, 0.0, 1.0)


func reset_player() -> void:
	_respawn_anim_time = Events.respawn_animation_time
	_respawn_start = Time.get_ticks_msec() / 1000.0
	_glitch_out = false


func _on_glitch_out(_lives_left: int) -> void:
	_glitch_out = true


func create_shock_wave() -> void:
	_shock_start = Time.get_ticks_msec() / 1000.0
	_shock_speed = 3.0
	post_material.set_shader_parameter("sw_focal_x", 0.5)
	post_material.set_shader_parameter("sw_focal_y", 0.5)
	post_material.set_shader_parameter("sw_size", 0.5)
	post_material.set_shader_parameter("sw_magnification", -0.2)
	post_material.set_shader_parameter("sw_speed", 3.0)


func _on_power_pellet_start() -> void:
	_power_pellet = true
	_apply_static()


func _on_power_pellet_end() -> void:
	_power_pellet = false
	_apply_static()


func _apply_static() -> void:
	if post_material == null:
		return
	post_material.set_shader_parameter("white_balance", POWER_PELLET_WHITE_BALANCE if _power_pellet else NORMAL_WHITE_BALANCE)
	post_material.set_shader_parameter("chromatic_aberration", POWER_PELLET_CA if _power_pellet else NORMAL_CA)
	post_material.set_shader_parameter("vignette_intensity", 0.2)
	post_material.set_shader_parameter("vignette_smoothness", 1.0)
