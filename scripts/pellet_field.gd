class_name PelletField
extends Node3D
## High-performance single-draw-call MultiMeshInstance3D manager for all ~241
## regular pellets (zero per-pellet Area3D/Node3D/_process overhead), pooled
## zero-hitch collection bursts, Pellet Streak Multiplier (x1..x4), and
## mid-stage Bonus Arcade Gem spawns!

const PICKUP_RADIUS_SQ := 1.12 * 1.12
const STREAK_WINDOW := 1.45
const PELLET_SCALE := 0.15
const BONUS_DURATION := 14.0
const BONUS_THRESHOLDS := [70, 170]

static var instance: PelletField = null

var _mm_inst: MultiMeshInstance3D = null
var _mm: MultiMesh = null
var _tile_to_idx := {}          # Vector2i -> int
var _idx_to_pos: Array[Vector3] = []
var _idx_to_tile: Array[Vector2i] = []
var _alive: PackedByteArray = PackedByteArray()
var _live_count := 0
var _eaten_count := 0
var _total_food := 0

# Streak state
var _streak := 0
var _streak_timer := 0.0

# Pooled burst particles (4 reusable CPUParticles3D — zero Vulkan compute-shader hitch!)
var _burst_pool: Array[CPUParticles3D] = []
var _burst_mats: Array[StandardMaterial3D] = []
var _burst_idx := 0

# Bonus Arcade Gem (classic fruit equivalent)
var _bonus_node: Node3D = null
var _bonus_mesh: MeshInstance3D = null
var _bonus_timer := 0.0
var _bonus_active := false
var _bonus_pos := Vector3.ZERO
var _bonus_spawned_count := 0


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(pellet_tiles: Array[Vector2i], power_pellet_count: int) -> void:
	_live_count = pellet_tiles.size()
	_eaten_count = 0
	_total_food = _live_count + power_pellet_count
	_streak = 0
	_streak_timer = 0.0
	_bonus_spawned_count = 0
	_bonus_active = false
	_tile_to_idx.clear()
	_idx_to_pos.clear()
	_idx_to_tile.clear()
	_alive.resize(_live_count)

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = preload("res://meshes/pellet.res")
	_mm.instance_count = _live_count

	var y_off := -MapData.TILE_SIZE * 0.25
	var basis_s := Basis.from_scale(Vector3.ONE * PELLET_SCALE)
	for i in range(_live_count):
		var tile: Vector2i = pellet_tiles[i]
		var wpos := MapData.index_to_position(tile) + Vector3(0.0, y_off, 0.0)
		_tile_to_idx[tile] = i
		_idx_to_pos.append(wpos)
		_idx_to_tile.append(tile)
		_alive[i] = 1
		_mm.set_instance_transform(i, Transform3D(basis_s, wpos))

	_mm_inst = MultiMeshInstance3D.new()
	_mm_inst.name = "PelletMultiMesh"
	_mm_inst.multimesh = _mm
	_mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/pellet_anim.gdshader")
	_mm_inst.material_override = mat
	add_child(_mm_inst)

	_build_burst_pool()
	_build_bonus_gem()
	Events.set_pellets_remaining(_total_food, _total_food)
	Events.set_streak(0, 1)


func _build_burst_pool() -> void:
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 1.0))
	scale_curve.add_point(Vector2(0.65, 0.65))
	scale_curve.add_point(Vector2(1.0, 0.0))

	for i in 4:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = 14
		p.lifetime = 0.42
		p.explosiveness = 1.0
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.initial_velocity_min = 2.2
		p.initial_velocity_max = 4.5
		p.gravity = Vector3(0, -3.6, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.15
		p.scale_amount_curve = scale_curve
		var quad := QuadMesh.new()
		quad.size = Vector2(0.048, 0.048)
		var qm := StandardMaterial3D.new()
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qm.emission_enabled = true
		qm.emission_energy_multiplier = 2.0
		quad.material = qm
		p.mesh = quad
		add_child(p)
		_burst_pool.append(p)
		_burst_mats.append(qm)


func _build_bonus_gem() -> void:
	_bonus_pos = MapData.index_to_position(MapData.player_position) + Vector3(0.0, -0.15, 0.0)
	_bonus_node = Node3D.new()
	_bonus_node.name = "BonusGem"
	_bonus_node.position = _bonus_pos
	_bonus_node.visible = false

	_bonus_mesh = MeshInstance3D.new()
	_bonus_mesh.mesh = preload("res://meshes/power_pellet.res")
	_bonus_mesh.scale = Vector3(0.75, 0.95, 0.75)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 1.0, 0.72, 1.0)
	mat.metallic = 0.35
	mat.roughness = 0.14
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.95, 0.65, 1.0)
	mat.emission_energy_multiplier = 1.8
	_bonus_mesh.material_override = mat
	_bonus_node.add_child(_bonus_mesh)

	var light := OmniLight3D.new()
	light.light_color = Color(0.25, 1.0, 0.72, 1.0)
	light.light_energy = 1.8
	light.omni_range = 7.0
	_bonus_node.add_child(light)
	add_child(_bonus_node)


func _process(delta: float) -> void:
	# Decay pellet streak when idle
	if _streak > 0 and Events.can_interact:
		_streak_timer -= delta
		if _streak_timer <= 0.0:
			_streak = 0
			Events.set_streak(0, 1)

	# Animate active bonus gem
	if _bonus_active and _bonus_node:
		_bonus_timer -= delta
		var t := Time.get_ticks_msec() / 1000.0
		_bonus_mesh.rotation.y += delta * 3.4
		_bonus_mesh.position.y = sin(t * 4.5) * 0.14
		if _bonus_timer <= 3.0:
			_bonus_node.visible = sin(t * 20.0) > 0.0
		if _bonus_timer <= 0.0:
			_bonus_active = false
			_bonus_node.visible = false


func _physics_process(_delta: float) -> void:
	if not Events.can_interact:
		return
	var player := PlayerRef.player as Node3D
	if player == null:
		return
	var ppos := player.global_position
	var tile := MapData.position_to_index(ppos)

	# O(1) check of player's tile and 8 immediate neighbors
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var check := Vector2i(tile.x + dx, tile.y + dz)
			if _tile_to_idx.has(check):
				var idx: int = _tile_to_idx[check]
				if _alive[idx] == 1:
					var d := _idx_to_pos[idx] - ppos
					if d.x * d.x + d.z * d.z <= PICKUP_RADIUS_SQ:
						_collect_pellet(idx)

	# Check bonus gem pickup
	if _bonus_active:
		var db := _bonus_pos - ppos
		if db.x * db.x + db.z * db.z <= 1.35 * 1.35:
			_collect_bonus_gem()


func _collect_pellet(idx: int) -> void:
	_alive[idx] = 0
	_live_count -= 1
	_eaten_count += 1
	# Hide instance cleanly by zeroing its scale
	_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0)))

	var mult := _bump_streak()
	Sound.play_waka(_streak)
	Events.set_total_score(Events.total_score + 10 * mult)
	_trigger_burst(_idx_to_pos[idx], Color(1.0, 0.80, 0.45))
	_update_remaining_and_bonus()


func on_power_pellet_eaten(world_pos: Vector3, base_score: int) -> void:
	_eaten_count += 1
	var mult := _bump_streak()
	Events.set_total_score(Events.total_score + base_score * mult)
	_trigger_burst(world_pos, Color(1.0, 0.52, 0.14))
	_update_remaining_and_bonus()


func _bump_streak() -> int:
	_streak += 1
	_streak_timer = STREAK_WINDOW
	var mult := 1
	if _streak >= 50:
		mult = 4
	elif _streak >= 25:
		mult = 3
	elif _streak >= 10:
		mult = 2
	Events.set_streak(_streak, mult)
	return mult


func _update_remaining_and_bonus() -> void:
	var rem := _live_count + Pellet.get_all_food().size()
	Events.set_pellets_remaining(rem)
	if _bonus_spawned_count < BONUS_THRESHOLDS.size() and _eaten_count >= BONUS_THRESHOLDS[_bonus_spawned_count]:
		_bonus_spawned_count += 1
		_spawn_bonus_gem()
	if rem <= 0:
		Events.game_clear.emit()


func _spawn_bonus_gem() -> void:
	if _bonus_node == null:
		return
	_bonus_active = true
	_bonus_timer = BONUS_DURATION
	_bonus_node.visible = true
	Sound.play_bonus_spawn()


func _collect_bonus_gem() -> void:
	_bonus_active = false
	_bonus_node.visible = false
	var pts := 500 * maxi(Events.stage, 1)
	Events.set_total_score(Events.total_score + pts)
	Sound.play_bonus_collect()
	_trigger_burst(_bonus_pos, Color(0.25, 1.0, 0.72))
	Events.bonus_collected.emit(pts)


func _trigger_burst(pos: Vector3, col: Color) -> void:
	if _burst_pool.is_empty():
		return
	var p := _burst_pool[_burst_idx]
	var qm := _burst_mats[_burst_idx]
	_burst_idx = (_burst_idx + 1) % _burst_pool.size()
	qm.albedo_color = col
	qm.emission = col
	p.global_position = pos
	p.restart()
	p.emitting = true


static func spawn_burst(pos: Vector3, col: Color) -> void:
	if instance != null:
		instance._trigger_burst(pos, col)


static func get_live_pellet_positions() -> Array[Vector3]:
	var res: Array[Vector3] = []
	if instance == null:
		return res
	for i in range(instance._idx_to_pos.size()):
		if instance._alive[i] == 1:
			res.append(instance._idx_to_pos[i])
	return res


static func has_active_bonus() -> bool:
	return instance != null and instance._bonus_active


static func get_bonus_world_pos() -> Vector3:
	return instance._bonus_pos if instance != null else Vector3.ZERO
