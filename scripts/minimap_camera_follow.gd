class_name MinimapCameraFollow
extends Node
## Keeps the minimap's top-down camera centred on the player (the original's
## MInimapCamera is a child of the player at (0,5,0) looking straight down).

@export var target_camera: Camera3D


func _process(_delta: float) -> void:
	if target_camera == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player:
		var p: Node3D = player
		target_camera.global_position = Vector3(p.global_position.x, 5.0, p.global_position.z)
