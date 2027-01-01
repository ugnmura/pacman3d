class_name SpeedLines
extends Node3D
## Kinetic radial speed lines driven by CPUParticles3D (zero Vulkan compute
## shader compile hitch) active during Power Mode and Arcade Dash bursts.

@export var emmision := 42.0

var _particles: CPUParticles3D = null
var _power_active := false
var _dash_active := false


func _ready() -> void:
	_particles = get_node("Particles") as CPUParticles3D
	if _particles:
		_particles.emitting = false
	Events.power_pellet_collect.connect(_on_power_start)
	Events.power_pellet_end.connect(_on_power_end)
	Events.dash_state_changed.connect(_on_dash_state)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_start):
		Events.power_pellet_collect.disconnect(_on_power_start)
	if Events.power_pellet_end.is_connected(_on_power_end):
		Events.power_pellet_end.disconnect(_on_power_end)
	if Events.dash_state_changed.is_connected(_on_dash_state):
		Events.dash_state_changed.disconnect(_on_dash_state)


func _on_power_start() -> void:
	_power_active = true
	_sync()


func _on_power_end() -> void:
	_power_active = false
	_sync()


func _on_dash_state(_charge: float, active: bool) -> void:
	_dash_active = active
	_sync()


func _sync() -> void:
	if _particles:
		_particles.emitting = _power_active or _dash_active
