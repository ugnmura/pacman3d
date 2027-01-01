class_name Portal
extends Node3D
## Port of the "Portals" Core (Portal.cs / PortalTraveller.cs): see-through
## edge portals. Each portal has a trigger volume and a screen (portal.
## gdshader). A portal P renders the scene from a mirrored copy of the player
## camera (placed by mapping the player camera through P -> P.linked) into a
## SubViewport that shares the root World3D, and shows that view on the
## LINKED portal's screen — exactly like the original (portalCam renders,
## linkedPortal.screen displays).
##
## Travellers (player + ghosts) that overlap a portal are tracked: a clone is
## kept at the mirrored position and the real body / clone are sliced with
## slice.gdshader so nothing pokes through the portal plane.

@export var linked_portal: Portal
@export var screen: MeshInstance3D
@export var recursion_limit := 1
@export var near_clip_offset := 0.05
@export var near_clip_limit := 0.2

var _view: SubViewport = null
var _view_cam: Camera3D = null
var _edge_quad: MeshInstance3D = null
var _tracked := {}           # traveller Node3D -> clone Node3D
var _player_cam: Camera3D = null
var _trigger: Area3D = null
var _screen_mat: ShaderMaterial = null


func _ready() -> void:
	_trigger = get_node("Trigger") as Area3D
	_trigger.body_entered.connect(_on_body_entered)
	_trigger.body_exited.connect(_on_body_exited)

	_view = SubViewport.new()
	_view.name = "PortalView"
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.size = Vector2i(640, 360)
	_view.transparent_bg = false
	_view.world_3d = get_world_3d()
	add_child(_view)

	_view_cam = Camera3D.new()
	_view_cam.near = 0.3
	_view_cam.far = 1000.0
	_view_cam.fov = 60.0
	# Exclude render layer 3 (portal screens) and layer 4 (main camera edge quad),
	# include layer 1 (world) + layer 5 (portal camera's own edge-detect quad).
	_view_cam.cull_mask = 1 | 16
	_view_cam.current = true
	_view.add_child(_view_cam)

	# Attach matching EdgeDetect_BeforeTransparent quad inside PortalView so the
	# view seen through the portal also has electric-blue edges.
	var edge_quad := MeshInstance3D.new()
	edge_quad.name = "PortalEdgeDetect"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	edge_quad.mesh = qm
	edge_quad.extra_cull_margin = 16384.0
	edge_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edge_quad.layers = 16
	var edge_mat := ShaderMaterial.new()
	edge_mat.render_priority = -10
	edge_mat.shader = load("res://shaders/edge_detect.gdshader")
	edge_quad.material_override = edge_mat
	edge_quad.visible = Events.edge_outlines_enabled
	_edge_quad = edge_quad
	_view_cam.add_child(edge_quad)
	Events.settings_changed.connect(_on_settings_changed)

	if screen == null:
		screen = get_node_or_null("Screen") as MeshInstance3D
	if screen:
		# The portal screen is a single BoxMesh with the portal ShaderMaterial
		# applied via material_override (all faces). Fall back to a surface
		# override in case it's assigned that way.
		_screen_mat = screen.material_override as ShaderMaterial
		if _screen_mat == null:
			_screen_mat = screen.get_surface_override_material(0) as ShaderMaterial
		if _screen_mat:
			# Ensure each portal instance has its own ShaderMaterial instance.
			_screen_mat = _screen_mat.duplicate() as ShaderMaterial
			screen.material_override = _screen_mat


func _exit_tree() -> void:
	if Events.settings_changed.is_connected(_on_settings_changed):
		Events.settings_changed.disconnect(_on_settings_changed)


func _on_settings_changed() -> void:
	if _edge_quad:
		_edge_quad.visible = Events.edge_outlines_enabled


func _process(_delta: float) -> void:
	if linked_portal == null:
		return
	if _player_cam == null:
		_player_cam = get_tree().get_first_node_in_group("main_camera") as Camera3D
	if _player_cam == null:
		return
	# Match half of the main viewport resolution (preserving exact aspect ratio
	# so SCREEN_UV projects cleanly without distortion).
	var root_size := get_tree().root.size
	if root_size.x > 0 and root_size.y > 0:
		var target_size := Vector2i(maxi(root_size.x / 2, 160), maxi(root_size.y / 2, 90))
		if _view.size != target_size:
			_view.size = target_size
	# Place the view camera at the player camera mapped through this portal
	# into the linked portal's space (recursion_limit 1 => a single mapping).
	var m := _mapping()
	var cam_t := m * _player_cam.global_transform
	_view_cam.fov = _player_cam.fov
	_view_cam.global_transform = cam_t
	_handle_travellers()
	# Since _view_cam looks out from linked_portal, display its texture on THIS
	# portal's screen.
	if _screen_mat:
		_screen_mat.set_shader_parameter("view_tex", _view.get_texture())


## Mapping of a world transform through this portal into the linked portal's
## space (port of the HandleTravellers / SetNearClipPlane matrix).
func _mapping() -> Transform3D:
	return linked_portal.global_transform * global_transform.affine_inverse()


## Port of Portal.HandleTravellers: teleport a traveller that crossed the plane,
## otherwise keep its clone at the mirrored position.
func _handle_travellers() -> void:
	var to_remove := []
	for traveller in _tracked.keys():
		if not is_instance_valid(traveller):
			to_remove.append(traveller)
			continue
		var tv: Node3D = traveller
		var clone: Node3D = _tracked[traveller]
		var m := _mapping()
		var offset := tv.global_position - global_position
		var side := _side(offset)
		var side_old := _side(tv.get_meta("prev_portal_offset", offset))
		if side != side_old:
			# Crossed the plane: teleport the real body to the mirrored spot.
			var new_t := m * tv.global_transform
			tv.global_transform = new_t
			if tv is Movement:
				var mv: Movement = tv as Movement
				mv.dir = m.basis * mv.dir
				mv.entity_rotation = rad_to_deg(tv.rotation.y)
			if is_instance_valid(clone):
				clone.queue_free()
			to_remove.append(traveller)
			linked_portal._on_body_entered(tv)
		else:
			var new_t := m * tv.global_transform
			clone.global_transform = new_t
			tv.set_meta("prev_portal_offset", offset)
			_update_slice(tv, clone)
	for t in to_remove:
		_tracked.erase(t)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("traveller"):
		return
	if _tracked.has(body):
		return
	var graphics: Node3D = body.get_portal_graphics()
	var clone := graphics.duplicate() as Node3D
	clone.set_meta("is_clone", true)
	add_child(clone)
	_apply_slice_materials(clone)
	_tracked[body] = clone
	body.set_meta("prev_portal_offset", body.global_position - global_position)


func _on_body_exited(body: Node3D) -> void:
	if not _tracked.has(body):
		return
	var clone: Node3D = _tracked[body]
	if is_instance_valid(clone):
		clone.queue_free()
	_tracked.erase(body)
	# Clear the slice on the real body (original: sliceNormal -> 0).
	var mats: Array[Material] = body.get_slice_materials()
	for m in mats:
		if m is ShaderMaterial:
			m.set_shader_parameter("slice_normal", Vector3.ZERO)


func _update_slice(traveller: Node3D, clone: Node3D) -> void:
	var side := _side(traveller.global_position - global_position)
	var slice_normal := global_transform.basis.z * -float(side)
	var mats: Array[Material] = traveller.get_slice_materials()
	for m in mats:
		if m is ShaderMaterial:
			m.set_shader_parameter("slice_centre", global_position)
			m.set_shader_parameter("slice_normal", slice_normal)
			m.set_shader_parameter("slice_offset_dst", 0.0)
	# Clone clips at the linked portal's plane (it "lives" on the other side).
	var l_side := linked_portal._side(clone.global_position - linked_portal.global_position)
	var l_normal := linked_portal.global_transform.basis.z * -float(l_side)
	for m in _clone_slice_materials(clone):
		if m is ShaderMaterial:
			m.set_shader_parameter("slice_centre", linked_portal.global_position)
			m.set_shader_parameter("slice_normal", l_normal)
			m.set_shader_parameter("slice_offset_dst", 0.0)


func _clone_slice_materials(clone: Node3D) -> Array[Material]:
	var result: Array[Material] = []
	for mi in _find_mesh_instances(clone):
		var mesh_inst: MeshInstance3D = mi
		if mesh_inst.material_override:
			result.append(mesh_inst.material_override)
		var count: int = mesh_inst.get_surface_override_material_count()
		for i in count:
			var m: Material = mesh_inst.get_surface_override_material(i)
			if m:
				result.append(m)
	return result


func _apply_slice_materials(clone: Node3D) -> void:
	# Duplicate slice materials on the clone so its clip plane stays independent
	# of the real traveller's clip plane.
	for mi in _find_mesh_instances(clone):
		var mesh_inst: MeshInstance3D = mi
		if mesh_inst.material_override is ShaderMaterial:
			mesh_inst.material_override = mesh_inst.material_override.duplicate()
		var count: int = mesh_inst.get_surface_override_material_count()
		for i in count:
			var src: Material = mesh_inst.get_surface_override_material(i)
			if src is ShaderMaterial:
				mesh_inst.set_surface_override_material(i, src.duplicate())
			elif mesh_inst.mesh and i < mesh_inst.mesh.get_surface_count():
				var sm: Material = mesh_inst.mesh.surface_get_material(i)
				if sm is ShaderMaterial:
					mesh_inst.set_surface_override_material(i, sm.duplicate())


func _find_mesh_instances(node: Node) -> Array:
	var result := []
	if node is MeshInstance3D:
		result.append(node)
	for c in node.get_children():
		result.append_array(_find_mesh_instances(c))
	return result


func _side(offset: Vector3) -> int:
	return 1 if offset.dot(global_transform.basis.z) >= 0.0 else -1
