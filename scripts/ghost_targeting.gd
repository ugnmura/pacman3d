class_name GhostTargeting
extends Node
## Port of GhostTargeting.cs (abstract base).
## NO_TARGET is the stand-in for C# `Vector2? null` and means "keep current target".

const NO_TARGET := Vector2(-9999, -9999)

@export var prediction_tiles := 0

func get_target_tile(position: Vector2i) -> Vector2:
	return NO_TARGET
