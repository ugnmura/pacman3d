class_name SpeedLines
extends Node3D
## Port of SpeedLines.cs: a particle system whose emission rate is set to
## `emmision` (50) while a power pellet is active and 0 otherwise.

@export var emmision := 50.0

var _particles: GPUParticles3D = null


func _ready() -> void:
	_particles = get_node("Particles") as GPUParticles3D
	if _particles:
		_particles.emitting = false
	Events.power_pellet_collect.connect(_enable)
	Events.power_pellet_end.connect(_disable)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_enable):
		Events.power_pellet_collect.disconnect(_enable)
	if Events.power_pellet_end.is_connected(_disable):
		Events.power_pellet_end.disconnect(_disable)


func _enable() -> void:
	if _particles:
		_particles.emitting = true
		_particles.amount = int(emmision)


func _disable() -> void:
	if _particles:
		_particles.emitting = false
