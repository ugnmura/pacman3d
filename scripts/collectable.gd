class_name Collectable
extends Node3D
## Port of Collectable.cs with gentle arcade spin/hover animation and glowing
## collection particle burst.

@export var score := 0
@export var effect_duration := 1.0
@export var spin_speed := 1.4
@export var bob_amplitude := 0.06
@export var bob_speed := 2.6
@export var pulse_scale := 0.0

var _collected := false
var _visual: Node3D = null
var _base_visual_y := 0.0
var _base_visual_scale := Vector3.ONE
var _phase := 0.0


func _ready() -> void:
	var area := get_node("Area") as Area3D
	if area:
		area.body_entered.connect(_on_body_entered)
	for child in get_children():
		if child is MeshInstance3D and child.name != "Minimap":
			_visual = child
			_base_visual_y = _visual.position.y
			_base_visual_scale = _visual.scale
			break
	_phase = (global_position.x * 0.37 + global_position.z * 0.29)


func _process(delta: float) -> void:
	if _collected or _visual == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	_visual.rotation.y += spin_speed * delta
	_visual.position.y = _base_visual_y + sin(t * bob_speed + _phase) * bob_amplitude
	if pulse_scale > 0.0:
		var s := 1.0 + sin(t * 5.0 + _phase) * pulse_scale
		_visual.scale = _base_visual_scale * s


func _on_body_entered(body: Node3D) -> void:
	if _collected:
		return
	if body.is_in_group("player"):
		_get_collected()


func _get_collected() -> void:
	_collected = true
	Sound.play_waka()
	Events.set_total_score(Events.total_score + score)
	_spawn_effect()
	queue_free()


func _spawn_effect() -> void:
	var node := Node3D.new()
	var particles := GPUParticles3D.new()
	particles.emitting = true
	particles.one_shot = true
	particles.amount = 18
	particles.lifetime = 0.55
	particles.explosiveness = 1.0
	particles.preprocess = 0.0

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 180.0
	mat.initial_velocity_min = 2.2
	mat.initial_velocity_max = 4.6
	mat.gravity = Vector3(0, -3.0, 0)
	mat.scale_min = 0.25
	mat.scale_max = 0.55
	particles.process_material = mat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_color = _effect_color()
	mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat2.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat2.emission_enabled = true
	mat2.emission = _effect_color()
	mat2.emission_energy_multiplier = 2.0
	quad.material = mat2
	particles.draw_pass_1 = quad
	node.add_child(particles)
	node.position = global_position
	get_tree().current_scene.add_child(node)
	var tween := get_tree().create_tween()
	tween.tween_interval(effect_duration)
	tween.tween_callback(node.queue_free)


func _effect_color() -> Color:
	return Color(1.0, 0.769, 0.502)
