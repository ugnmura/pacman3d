class_name Collectable
extends Node3D
## Base collectable (used by the 4 corner Power Pellets). Reuses PelletField's
## pooled burst particles to avoid per-pickup GPU allocation hitches.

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
	if PelletField.instance != null:
		PelletField.instance.on_power_pellet_eaten(global_position, score)
	else:
		Events.set_total_score(Events.total_score + score)
	queue_free()
