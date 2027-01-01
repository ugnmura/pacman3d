class_name GhostGraphics
extends Node3D
## Drives the sculpted 3D ghost visuals:
## - Smooth floating hover bob & subtle banking sway
## - Colored corridor OmniLight3D glow
## - Subtle player-tracking eye/pupil gaze
## - Frightened state (deep glowing blue body, hides brows, reveals wavy scared
##   mouth, blinks white/blue in final 3.5s)
## - Eaten state (hides body/brows/mouth, keeps iconic floating eyes visible)

@export var frightened_material: Material
@export var glow_color: Color = Color(1.0, 0.2, 0.2, 1.0)

var _renderer: Node3D = null
var _body: MeshInstance3D = null
var _sclera: MeshInstance3D = null
var _pupils: MeshInstance3D = null
var _frightened_mouth: MeshInstance3D = null
var _orig_material: Material = null
var _orig_pupil_material: Material = null
var _frightened_pupil_material: ShaderMaterial = null
var _frightened_instance: Material = null
var _movement: GhostMovement = null
var _glow_light: OmniLight3D = null
var _base_y := 0.0
var _base_pupils_pos := Vector3.ZERO
var _phase := 0.0
var _is_frightened := false
var _is_eaten := false


func _ready() -> void:
	_renderer = get_node_or_null("Ghost Renderer") as Node3D
	if _renderer:
		_base_y = _renderer.position.y
		_body = _renderer.get_node_or_null("Body") as MeshInstance3D
		_sclera = _renderer.get_node_or_null("Sclera") as MeshInstance3D
		_pupils = _renderer.get_node_or_null("Pupils") as MeshInstance3D
		_frightened_mouth = _renderer.get_node_or_null("FrightenedMouth") as MeshInstance3D
		if _pupils:
			_base_pupils_pos = _pupils.position
		if _frightened_mouth:
			_frightened_mouth.visible = false
	if _body:
		var m := _body.get_surface_override_material(0)
		if m:
			_orig_material = m.duplicate()
			_body.set_surface_override_material(0, _orig_material)
	if _pupils:
		var pm := _pupils.get_surface_override_material(0)
		if pm:
			_orig_pupil_material = pm.duplicate()
			_pupils.set_surface_override_material(0, _orig_pupil_material)
			_frightened_pupil_material = _orig_pupil_material.duplicate() as ShaderMaterial
			if _frightened_pupil_material:
				_frightened_pupil_material.set_shader_parameter("albedo_color", Color(0.95, 0.98, 1.0, 1.0))
				_frightened_pupil_material.set_shader_parameter("emission_strength", 1.1)
	if frightened_material:
		_frightened_instance = frightened_material.duplicate()

	_phase = randf() * TAU

	_glow_light = OmniLight3D.new()
	_glow_light.name = "GhostGlow"
	_glow_light.light_color = glow_color
	_glow_light.light_energy = 0.65
	_glow_light.omni_range = 4.5
	_glow_light.omni_attenuation = 1.8
	_glow_light.shadow_enabled = false
	_glow_light.position = Vector3(0, 0.15, 0)
	add_child(_glow_light)

	var current := get_parent()
	while current and not (current is GhostMovement):
		current = current.get_parent()
	_movement = current as GhostMovement
	if _movement:
		_movement.ghost_recover.connect(_on_ghost_recover)
		_movement.ghost_eaten.connect(_on_ghost_eaten)
	Events.power_pellet_collect.connect(_on_power_pellet_start)
	Events.power_pellet_end.connect(_on_power_pellet_end)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_pellet_start):
		Events.power_pellet_collect.disconnect(_on_power_pellet_start)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)
	if _movement:
		if _movement.ghost_recover.is_connected(_on_ghost_recover):
			_movement.ghost_recover.disconnect(_on_ghost_recover)
		if _movement.ghost_eaten.is_connected(_on_ghost_eaten):
			_movement.ghost_eaten.disconnect(_on_ghost_eaten)


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if _renderer:
		_renderer.position.y = _base_y + sin(t * 4.2 + _phase) * 0.08
		_renderer.rotation.z = sin(t * 2.8 + _phase) * 0.045

	# Subtle pupil gaze tracking toward the player when within sight
	if _pupils and _renderer and PlayerRef.player != null:
		var local_to_player := _renderer.to_local(PlayerRef.player.global_position)
		var target_offset := Vector3(
			clampf(local_to_player.x * 0.015, -0.045, 0.045),
			clampf((local_to_player.y - 0.25) * 0.012, -0.03, 0.03),
			0.0
		)
		_pupils.position = _pupils.position.lerp(_base_pupils_pos + target_offset, clampf(delta * 8.0, 0.0, 1.0))

	# Warning blink in final 3.5 seconds of Power Pellet mode
	if _is_frightened and not _is_eaten and _frightened_instance is ShaderMaterial:
		var sm := _frightened_instance as ShaderMaterial
		if Events.power_pellet_time_left > 0.0 and Events.power_pellet_time_left <= 3.5:
			var blink := 1.0 if sin(t * 16.0) > 0.0 else 0.0
			sm.set_shader_parameter("flash_amount", blink * 0.82)
			if _glow_light:
				_glow_light.light_color = Color(0.95, 0.98, 1.0) if blink > 0.5 else Color(0.15, 0.35, 1.0)
		else:
			sm.set_shader_parameter("flash_amount", 0.0)


func _set_body_material(mat: Material) -> void:
	if _body:
		_body.set_surface_override_material(0, mat)


func _on_power_pellet_start() -> void:
	if _is_eaten:
		return
	_is_frightened = true
	if _frightened_instance:
		_set_body_material(_frightened_instance)
	if _sclera:
		_sclera.visible = false
	if _pupils and _frightened_pupil_material:
		_pupils.set_surface_override_material(0, _frightened_pupil_material)
	if _frightened_mouth:
		_frightened_mouth.visible = true
	if _glow_light:
		_glow_light.light_color = Color(0.15, 0.35, 1.0)
		_glow_light.light_energy = 1.05


func _on_power_pellet_end() -> void:
	_is_frightened = false
	if _frightened_instance is ShaderMaterial:
		(_frightened_instance as ShaderMaterial).set_shader_parameter("flash_amount", 0.0)
	_set_body_material(_orig_material)
	if _pupils and _orig_pupil_material:
		_pupils.set_surface_override_material(0, _orig_pupil_material)
	if not _is_eaten:
		if _sclera:
			_sclera.visible = true
		if _frightened_mouth:
			_frightened_mouth.visible = false
		if _glow_light:
			_glow_light.light_color = glow_color
			_glow_light.light_energy = 0.85


func _on_ghost_eaten() -> void:
	_is_eaten = true
	_is_frightened = false
	_set_body_material(_orig_material)
	if _pupils and _orig_pupil_material:
		_pupils.set_surface_override_material(0, _orig_pupil_material)
	if _body:
		_body.visible = false
	if _frightened_mouth:
		_frightened_mouth.visible = false
	if _sclera:
		_sclera.visible = true
	if _pupils:
		_pupils.visible = true
	if _glow_light:
		_glow_light.light_color = Color(0.75, 0.92, 1.0)
		_glow_light.light_energy = 0.55


func _on_ghost_recover() -> void:
	_is_eaten = false
	if _body:
		_body.visible = true
	if _frightened_mouth:
		_frightened_mouth.visible = false
	if _sclera:
		_sclera.visible = true
	if _pupils:
		_pupils.visible = true
	if _glow_light:
		_glow_light.light_color = glow_color
		_glow_light.light_energy = 0.85
