class_name Collectable
extends Node3D
## Port of Collectable.cs. A pellet that adds to the score and spawns a short
## burst effect when collected.

@export var score := 0
@export var effect_duration := 1.0

var _collected := false


func _ready() -> void:
	var area := get_node("Area") as Area3D
	if area:
		area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _collected:
		return
	if body.is_in_group("player"):
		_get_collected()


func _get_collected() -> void:
	_collected = true
	Events.total_score += score
	Events.total_score_changed.emit(Events.total_score)
	_spawn_effect()
	queue_free()


## Lightweight stand-in for the PelletCollectionEffect prefab (a short particle
## burst of the pellet's colour, ~1s lifetime, port of the Destroy(effect, 1)).
func _spawn_effect() -> void:
	var node := Node3D.new()
	node.global_position = global_position
	var particles := GPUParticles3D.new()
	particles.emitting = true
	particles.one_shot = true
	particles.amount = 16
	particles.lifetime = 0.6
	particles.explosiveness = 1.0
	particles.preprocess = 0.0

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 0, 0)
	mat.spread = 180.0
	mat.initial_velocity_min = 2.0
	mat.initial_velocity_max = 4.0
	mat.gravity = Vector3(0, -2.0, 0)
	mat.scale_min = 0.3
	mat.scale_max = 0.6
	particles.process_material = mat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.25, 0.25)
	particles.draw_pass_1 = quad
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_color = _effect_color()
	mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat2.emission_enabled = true
	mat2.emission = _effect_color()
	mat2.emission_energy_multiplier = 1.5
	quad.material = mat2
	node.add_child(particles)
	get_tree().current_scene.add_child(node)
	var tween := create_tween()
	tween.tween_interval(effect_duration)
	tween.tween_callback(node.queue_free)


func _effect_color() -> Color:
	return Color(1.0, 0.769, 0.502)
