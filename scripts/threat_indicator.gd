class_name ThreatIndicator
extends Control
## Subtle 3D directional ghost threat arcs drawn around the center reticle when
## a dangerous (non-eaten, non-frightened) ghost approaches from the flanks or
## behind the player within 12 units.

const DETECT_RANGE := 12.0
const RING_RADIUS := 42.0


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not Events.can_interact:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var center := size * 0.5
	var fwd := -player.global_transform.basis.z
	var right := player.global_transform.basis.x
	var ghosts := get_tree().get_nodes_in_group("ghosts")

	for g in ghosts:
		if not is_instance_valid(g):
			continue
		var gn: Node3D = g
		var gm := gn as GhostMovement
		if gm and (gm.mode == GhostMovement.MovementMode.FRIGHTENED or gm.mode == GhostMovement.MovementMode.EATEN):
			continue
		var to_g := gn.global_position - player.global_position
		to_g.y = 0.0
		var dist := to_g.length()
		if dist < 0.1 or dist > DETECT_RANGE:
			continue
		var dir_n := to_g / dist
		var f_dot := fwd.dot(dir_n)
		# Only show directional arc for ghosts outside direct front view
		if f_dot > 0.68:
			continue
		var r_dot := right.dot(dir_n)
		# Screen angle: -PI/2 is straight ahead (top of ring), 0 is right, +PI/2 is behind (bottom)
		var screen_ang := atan2(-f_dot, r_dot)
		var prox := 1.0 - clampf(dist / DETECT_RANGE, 0.0, 1.0)
		var gcol := Color(1.0, 0.22, 0.24)
		if gn.name.begins_with("Inky"):
			gcol = Color(0.12, 0.92, 1.0)
		elif gn.name.begins_with("Pinky"):
			gcol = Color(1.0, 0.36, 0.84)
		elif gn.name.begins_with("Clyde"):
			gcol = Color(1.0, 0.58, 0.12)
		var alpha := clampf(prox * 0.85, 0.08, 0.85)
		var col := Color(gcol.r, gcol.g, gcol.b, alpha)
		var arc_half := lerpf(0.22, 0.42, prox)
		var width := lerpf(2.2, 4.8, prox)
		draw_arc(center, RING_RADIUS, screen_ang - arc_half, screen_ang + arc_half, 14, col, width, true)
