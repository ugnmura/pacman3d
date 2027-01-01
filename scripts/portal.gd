class_name Portal
extends Node3D
## Seamless 3D warp-tunnel boundary (no portal shader, no extra SubViewport!).
## The maze geometry itself extends continuously beyond each open warp edge,
## mirroring the opposite side of the maze in real 3D with real shadows, fog,
## and edge detection. This node handles:
##   1. Instant, visually seamless teleportation when a player or ghost crosses
##      the warp boundary (preserving velocity, facing, and sub-pixel offset).
##   2. Lightweight visual proxy mirroring for ghosts near the linked tunnel so
##      approaching ghosts appear naturally down the extended tunnel.

@export var linked_portal: Portal
@export var mirror_range := 20.0

var _trigger: Area3D = null
var _prev_sides := {}       # traveller Node3D -> int (-1 or +1)
var _ghost_proxies := {}    # ghost Node3D -> visual proxy Node3D


func _ready() -> void:
	_trigger = get_node_or_null("Trigger") as Area3D
	if _trigger:
		_trigger.body_entered.connect(_on_body_entered)
		_trigger.body_exited.connect(_on_body_exited)


func _physics_process(_delta: float) -> void:
	if linked_portal == null:
		return
	var shift := linked_portal.global_position - global_position
	var to_remove := []
	for body in _prev_sides.keys():
		if not is_instance_valid(body):
			to_remove.append(body)
			continue
		var tv: Node3D = body
		var cur_side := _side(tv.global_position - global_position)
		var old_side: int = _prev_sides[body]
		if cur_side != old_side:
			# Crossed the seamless warp boundary: shift exactly to linked side.
			tv.global_position += shift
			if tv.is_in_group("player"):
				Sound.play_warp()
			linked_portal._register_after_warp(tv)
			to_remove.append(body)
		else:
			_prev_sides[body] = cur_side
	for b in to_remove:
		_prev_sides.erase(b)


func _process(_delta: float) -> void:
	if linked_portal == null:
		return
	_sync_ghost_mirrors()


func _sync_ghost_mirrors() -> void:
	var shift := global_position - linked_portal.global_position
	var ghosts := get_tree().get_nodes_in_group("ghosts")
	var seen := {}
	for g in ghosts:
		var gn: Node3D = g
		var dist := gn.global_position.distance_to(linked_portal.global_position)
		if dist <= mirror_range:
			seen[gn] = true
			if not _ghost_proxies.has(gn):
				var gfx := gn.get_node_or_null("Graphics/Ghost Renderer") as Node3D
				if gfx:
					var proxy := gfx.duplicate() as Node3D
					add_child(proxy)
					_ghost_proxies[gn] = proxy
			if _ghost_proxies.has(gn):
				var proxy: Node3D = _ghost_proxies[gn]
				proxy.global_position = gn.global_position + shift
				proxy.global_rotation = gn.global_rotation
				# Sync visibility of body/brows/mouth from real ghost
				var real_gfx := gn.get_node_or_null("Graphics/Ghost Renderer") as Node3D
				if real_gfx:
					for child_name in ["Body", "Brows", "FrightenedMouth", "Sclera", "Pupils"]:
						var rc := real_gfx.get_node_or_null(child_name) as MeshInstance3D
						var pc := proxy.get_node_or_null(child_name) as MeshInstance3D
						if rc and pc:
							pc.visible = rc.visible
							var mat := rc.get_surface_override_material(0)
							if mat and pc.get_surface_override_material(0) != mat:
								pc.set_surface_override_material(0, mat)

	var dead_keys := []
	for k in _ghost_proxies.keys():
		if not seen.has(k) or not is_instance_valid(k):
			var p: Node3D = _ghost_proxies[k]
			if is_instance_valid(p):
				p.queue_free()
			dead_keys.append(k)
	for k in dead_keys:
		_ghost_proxies.erase(k)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("traveller"):
		return
	if not _prev_sides.has(body):
		_prev_sides[body] = _side(body.global_position - global_position)


func _on_body_exited(body: Node3D) -> void:
	_prev_sides.erase(body)


func _register_after_warp(body: Node3D) -> void:
	_prev_sides[body] = _side(body.global_position - global_position)


func _side(offset: Vector3) -> int:
	return 1 if offset.dot(global_transform.basis.z) >= 0.0 else -1
