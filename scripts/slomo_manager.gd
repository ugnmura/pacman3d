extends Node
## Port of SlomoManager: scales time for slow-motion (ghost kill) and back to
## normal. The original also scaled Time.fixedDeltaTime so the fixed physics
## step shrank with the time scale; Godot's Engine.time_scale already slows
## physics and rendering together, so the single time scale is sufficient.

func set_time_scale(time_scale: float) -> void:
	Engine.time_scale = time_scale
