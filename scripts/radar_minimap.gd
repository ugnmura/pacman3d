class_name RadarMinimap
extends Control
## Crisp procedural 2D cyber-arcade radar minimap (replaces the old 3D
## MinimapViewport + Camera3D for sharp visuals, true ghost colors, live pellet
## tracking, wrap-around portal continuity, directional Pac-Man FOV cone, and
## full-maze overview toggle via [M]).

var expanded := false

const COL_BG := Color(0.05, 0.06, 0.08, 0.94)
const COL_CORRIDOR := Color(0.09, 0.10, 0.13, 1.0)
const COL_WALL_FILL := Color(0.20, 0.23, 0.29, 1.0)
const COL_WALL_EDGE := Color(0.55, 0.64, 0.76, 0.90)
const COL_GHOST_GATE := Color(0.92, 0.56, 0.20, 0.95)
const COL_PELLET := Color(0.96, 0.85, 0.58, 0.92)
const COL_POWER_PELLET := Color(1.0, 0.58, 0.18, 1.0)
const COL_PLAYER := Color(1.0, 0.90, 0.22, 1.0)
const COL_FOV := Color(0.75, 0.85, 0.98, 0.16)


func _ready() -> void:
	clip_contents = true


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, COL_BG, true)

	if MapData.get_walls().is_empty():
		return

	var w := MapData.MAP_WIDTH
	var h := MapData.MAP_HEIGHT
	var tile_sz := float(MapData.TILE_SIZE)
	var player := get_tree().get_first_node_in_group("player") as Node3D

	var cell_px: float
	var origin: Vector2
	var wrap_x := false

	if expanded:
		# Full 28x31 maze overview neatly centered with padding
		var pad := 10.0
		cell_px = minf((size.x - pad * 2.0) / float(w), (size.y - pad * 2.0) / float(h))
		var map_px := Vector2(float(w) * cell_px, float(h) * cell_px)
		origin = (size - map_px) * 0.5
	else:
		# Compact tactical radar centered smoothly on player (~12 tiles across)
		cell_px = minf(size.x, size.y) / 11.5
		var p_tile := Vector2(float(w) * 0.5, float(h) * 0.5)
		if player:
			p_tile = Vector2(player.global_position.x / tile_sz, player.global_position.z / tile_sz)
		origin = size * 0.5 - p_tile * cell_px
		wrap_x = true

	# Draw subtle tactical radar range rings in compact mode
	if not expanded:
		var center := size * 0.5
		var ring_col := Color(0.2, 0.55, 1.0, 0.12)
		draw_arc(center, size.x * 0.24, 0.0, TAU, 48, ring_col, 1.0, true)
		draw_arc(center, size.x * 0.44, 0.0, TAU, 48, ring_col, 1.0, true)

	# Draw maze tiles (with horizontal periodic wrap in compact radar mode so
	# warp tunnels never show an empty black cut-off!)
	var x_shifts := [-w, 0, w] if wrap_x else [0]
	for x_off in x_shifts:
		for x in range(w):
			var px := origin.x + float(x + x_off) * cell_px
			if px + cell_px < -2.0 or px > size.x + 2.0:
				continue
			for y in range(h):
				var py := origin.y + float(y) * cell_px
				if py + cell_px < -2.0 or py > size.y + 2.0:
					continue
				var tile_rect := Rect2(px, py, cell_px + 0.5, cell_px + 0.5)
				if MapData.is_wall(x, y):
					draw_rect(tile_rect, COL_WALL_FILL, true)
					# Draw crisp neon blue edges only where wall meets open corridor
					var ew := maxf(cell_px * 0.12, 1.2)
					if y > 0 and not MapData.is_wall(x, y - 1):
						draw_line(Vector2(px, py), Vector2(px + cell_px, py), COL_WALL_EDGE, ew)
					if y < h - 1 and not MapData.is_wall(x, y + 1):
						draw_line(Vector2(px, py + cell_px), Vector2(px + cell_px, py + cell_px), COL_WALL_EDGE, ew)
					if not MapData.is_wall(posmod(x - 1, w), y):
						draw_line(Vector2(px, py), Vector2(px, py + cell_px), COL_WALL_EDGE, ew)
					if not MapData.is_wall(posmod(x + 1, w), y):
						draw_line(Vector2(px + cell_px, py), Vector2(px + cell_px, py + cell_px), COL_WALL_EDGE, ew)
				else:
					draw_rect(tile_rect, COL_CORRIDOR, true)

		# Glowing orange ghost-house gate
		for gp in MapData.ghost_traversable_positions:
			var gx := origin.x + float(gp.x + x_off) * cell_px
			var gy := origin.y + float(gp.y) * cell_px
			if gx + cell_px < 0.0 or gx > size.x or gy + cell_px < 0.0 or gy > size.y:
				continue
			draw_rect(Rect2(gx + 1.0, gy + cell_px * 0.3, cell_px - 2.0, cell_px * 0.4), COL_GHOST_GATE, true)

	# Live regular pellets (from single-draw-call PelletField)
	var now := Time.get_ticks_msec() / 1000.0
	var pp_pulse := 1.0 + 0.25 * sin(now * 6.0)
	var r_dot := maxf(cell_px * 0.12, 1.4)
	for p3 in PelletField.get_live_pellet_positions():
		var tpos := Vector2(p3.x / tile_sz, p3.z / tile_sz)
		for x_off in x_shifts:
			var pos := origin + (tpos + Vector2(float(x_off), 0.0)) * cell_px
			if pos.x < -6.0 or pos.x > size.x + 6.0 or pos.y < -6.0 or pos.y > size.y + 6.0:
				continue
			draw_circle(pos, r_dot, COL_PELLET)

	# Live pulsing power pellets
	for pellet in Pellet.get_all_food():
		if not is_instance_valid(pellet):
			continue
		var tpos := Vector2(pellet.global_position.x / tile_sz, pellet.global_position.z / tile_sz)
		for x_off in x_shifts:
			var pos := origin + (tpos + Vector2(float(x_off), 0.0)) * cell_px
			if pos.x < -8.0 or pos.x > size.x + 8.0 or pos.y < -8.0 or pos.y > size.y + 8.0:
				continue
			var r := maxf(cell_px * 0.30 * pp_pulse, 3.0)
			draw_circle(pos, r * 1.45, Color(1.0, 0.5, 0.1, 0.28))
			draw_circle(pos, r, COL_POWER_PELLET)

	# Pulsing emerald Bonus Arcade Gem diamond when active
	if PelletField.has_active_bonus():
		var b3 := PelletField.get_bonus_world_pos()
		var bt := Vector2(b3.x / tile_sz, b3.z / tile_sz)
		var br := maxf(cell_px * 0.38 * (1.0 + 0.18 * sin(now * 9.0)), 4.0)
		for x_off in x_shifts:
			var pos := origin + (bt + Vector2(float(x_off), 0.0)) * cell_px
			if pos.x < -10.0 or pos.x > size.x + 10.0 or pos.y < -10.0 or pos.y > size.y + 10.0:
				continue
			draw_circle(pos, br * 1.5, Color(0.2, 1.0, 0.72, 0.26))
			var dia := PackedVector2Array([
				pos + Vector2(0, -br), pos + Vector2(br, 0),
				pos + Vector2(0, br), pos + Vector2(-br, 0)
			])
			draw_colored_polygon(dia, Color(0.25, 1.0, 0.72, 1.0))

	# Live color-coded ghosts
	var ghosts := get_tree().get_nodes_in_group("ghosts")
	for g in ghosts:
		if not is_instance_valid(g):
			continue
		var gn: Node3D = g
		var gpos := Vector2(gn.global_position.x / tile_sz, gn.global_position.z / tile_sz)
		var gmove := gn as GhostMovement
		var is_eaten := gmove != null and gmove.mode == GhostMovement.MovementMode.EATEN
		var is_frightened := gmove != null and gmove.mode == GhostMovement.MovementMode.FRIGHTENED

		var gcol := Color(1.0, 0.2, 0.2)
		if gn.name.begins_with("Inky"):
			gcol = Color(0.08, 0.92, 1.0)
		elif gn.name.begins_with("Pinky"):
			gcol = Color(1.0, 0.36, 0.84)
		elif gn.name.begins_with("Clyde"):
			gcol = Color(1.0, 0.58, 0.1)

		if is_frightened:
			var blinking := Events.power_pellet_time_left > 0.0 and Events.power_pellet_time_left <= 3.5 and sin(now * 16.0) > 0.0
			gcol = Color(0.95, 0.98, 1.0) if blinking else Color(0.18, 0.4, 1.0)

		var r := maxf(cell_px * 0.36, 4.0)
		for x_off in x_shifts:
			var pos := origin + (gpos + Vector2(float(x_off), 0.0)) * cell_px
			if pos.x < -10.0 or pos.x > size.x + 10.0 or pos.y < -10.0 or pos.y > size.y + 10.0:
				continue
			if is_eaten:
				# Tiny white eyes racing home
				draw_circle(pos + Vector2(-r * 0.35, 0.0), maxf(r * 0.28, 1.5), Color.WHITE)
				draw_circle(pos + Vector2(r * 0.35, 0.0), maxf(r * 0.28, 1.5), Color.WHITE)
			else:
				draw_circle(pos, r * 1.45, Color(gcol.r, gcol.g, gcol.b, 0.28))
				draw_circle(pos, r, gcol)
				draw_circle(pos + Vector2(-r * 0.28, -r * 0.1), maxf(r * 0.22, 1.2), Color.WHITE)
				draw_circle(pos + Vector2(r * 0.28, -r * 0.1), maxf(r * 0.22, 1.2), Color.WHITE)

	# Directional Pac-Man + translucent cyan FOV vision cone
	if player:
		var p_tile := Vector2(player.global_position.x / tile_sz, player.global_position.z / tile_sz)
		var p_pos := origin + p_tile * cell_px
		var fwd3 := -player.global_transform.basis.z
		var angle := atan2(fwd3.z, fwd3.x)

		# Translucent FOV vision cone
		var cone_len := cell_px * (3.6 if not expanded else 4.2)
		var half_fov := deg_to_rad(Events.fov * 0.5)
		var cone_pts := PackedVector2Array([p_pos])
		for step in range(13):
			var a := angle - half_fov + (float(step) / 12.0) * (half_fov * 2.0)
			cone_pts.append(p_pos + Vector2(cos(a), sin(a)) * cone_len)
		draw_colored_polygon(cone_pts, COL_FOV)

		# Animated chomping golden Pac-Man wedge pointing in exact facing direction
		var pr := maxf(cell_px * 0.42, 4.8)
		var mouth := deg_to_rad(14.0 + 20.0 * absf(sin(now * 9.0)))
		var pac_pts := PackedVector2Array([p_pos])
		var arc_steps := 20
		var start_a := angle + mouth
		var end_a := angle + TAU - mouth
		for step in range(arc_steps + 1):
			var a := lerpf(start_a, end_a, float(step) / float(arc_steps))
			pac_pts.append(p_pos + Vector2(cos(a), sin(a)) * pr)
		draw_circle(p_pos, pr * 1.45, Color(1.0, 0.9, 0.15, 0.25))
		draw_colored_polygon(pac_pts, COL_PLAYER)
