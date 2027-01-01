class_name MainMenu
extends Node
## Upgraded cyber-arcade Main Menu featuring a live orbiting 3D diorama of the
## neon grid floor, glowing Power Pellet, and the 4 animated ghosts under the
## SpaceSkies nebula.

@onready var main_panel: Control = $Canvas/Main
@onready var options_panel: Control = $Canvas/Options
@onready var about_panel: Control = $Canvas/About
@onready var high_score_label: Label = $Canvas/Main/LeftColumn/HeaderBox/HighScoreLabel
@onready var play_button: Button = $Canvas/Main/LeftColumn/MenuCard/VBox/PlayButton
@onready var camera_pivot: Node3D = $CameraPivot
@onready var showcase_root: Node3D = $ShowcaseRoot
@onready var edge_quad: MeshInstance3D = $CameraPivot/Camera3D/EdgeDetectQuad

const ITCH_URL := "https://sushiwaumai.itch.io/"

var _orbit_ghosts: Array[Node3D] = []
var _center_pellet: Node3D = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	Sound.play_music("menu")
	$Canvas/Main/LeftColumn/MenuCard/VBox/QuitButton.visible = not OS.has_feature("web")
	options_panel.visible = false
	about_panel.visible = false
	main_panel.visible = true
	if high_score_label:
		high_score_label.text = "HIGH SCORE: %d" % Events.high_score
	if play_button:
		play_button.grab_focus()
	_wire_button_hover_sfx($Canvas)
	Events.settings_changed.connect(_apply_graphics_settings)
	_apply_graphics_settings()
	_build_3d_showcase()
	# Background-preload gameplay & HUD scenes + warm shaders while user is in the menu so PLAY is instant!
	SceneLoader.preload_in_background(SceneLoader.MAIN)
	SceneLoader.preload_in_background(SceneLoader.UI)
	_warm_gameplay_shaders()
	get_tree().create_timer(0.15).timeout.connect(func():
		if is_instance_valid(self):
			MapLoader.warm_cache()
	)


func _warm_gameplay_shaders() -> void:
	var warm_3d := Node3D.new()
	warm_3d.position = Vector3(0.0, -4.0, 0.0)
	warm_3d.scale = Vector3.ONE * 0.005

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://meshes/pellet.res")
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var pmat := ShaderMaterial.new()
	pmat.shader = load("res://shaders/pellet_anim.gdshader")
	mmi.material_override = pmat
	warm_3d.add_child(mmi)

	var gw := MeshInstance3D.new()
	gw.mesh = BoxMesh.new()
	var gmat := ShaderMaterial.new()
	gmat.shader = load("res://shaders/ghost_wall.gdshader")
	gw.material_override = gmat
	warm_3d.add_child(gw)
	showcase_root.add_child(warm_3d)

	var post_warm := ColorRect.new()
	post_warm.size = Vector2(2, 2)
	post_warm.modulate.a = 0.01
	post_warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post_mat := ShaderMaterial.new()
	post_mat.shader = load("res://shaders/post_fx.gdshader")
	post_warm.material = post_mat
	$Canvas.add_child(post_warm)

	get_tree().create_timer(0.2).timeout.connect(func():
		if is_instance_valid(warm_3d):
			warm_3d.queue_free()
		if is_instance_valid(post_warm):
			post_warm.queue_free()
	)


func _wire_button_hover_sfx(root: Node) -> void:
	for child in root.get_children():
		if child is BaseButton:
			child.mouse_entered.connect(func(): Sound.play_ui_hover())
		_wire_button_hover_sfx(child)


func _exit_tree() -> void:
	if Events.settings_changed.is_connected(_apply_graphics_settings):
		Events.settings_changed.disconnect(_apply_graphics_settings)


func _apply_graphics_settings() -> void:
	if edge_quad:
		edge_quad.visible = Events.edge_outlines_enabled


func _build_3d_showcase() -> void:
	if showcase_root == null:
		return

	# Clean dark matte studio floor platform
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(28, 28)
	floor_mesh.mesh = pm
	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/maze_wall.gdshader")
	floor_mesh.material_override = wall_mat
	showcase_root.add_child(floor_mesh)

	# Glowing central faceted Power Pellet
	var pp_mesh := MeshInstance3D.new()
	pp_mesh.mesh = load("res://meshes/power_pellet.res")
	var pp_mat := StandardMaterial3D.new()
	pp_mat.albedo_color = Color(1.0, 0.55, 0.2, 1.0)
	pp_mat.roughness = 0.22
	pp_mat.emission_enabled = true
	pp_mat.emission = Color(1.0, 0.48, 0.12, 1.0)
	pp_mat.emission_energy_multiplier = 1.5
	pp_mesh.material_override = pp_mat
	pp_mesh.position = Vector3(0.0, 1.35, 0.0)
	pp_mesh.scale = Vector3.ONE * 1.15
	showcase_root.add_child(pp_mesh)
	_center_pellet = pp_mesh

	var center_light := OmniLight3D.new()
	center_light.light_color = Color(1.0, 0.55, 0.18, 1.0)
	center_light.light_energy = 2.6
	center_light.omni_range = 10.0
	center_light.position = Vector3(0.0, 1.6, 0.0)
	showcase_root.add_child(center_light)

	# Orbiting 4 sculpted classic ghosts (Blinky, Pinky, Inky, Clyde)
	var ghost_specs := [
		[Color(1.0, 0.14, 0.18), Color(0.55, 0.08, 0.22), Color(0.32, 0.02, 0.06)],
		[Color(1.0, 0.34, 0.82), Color(0.58, 0.14, 0.62), Color(0.42, 0.05, 0.34)],
		[Color(0.05, 0.92, 1.0), Color(0.06, 0.42, 0.85), Color(0.02, 0.25, 0.38)],
		[Color(1.0, 0.56, 0.08), Color(0.68, 0.24, 0.05), Color(0.42, 0.16, 0.02)],
	]
	var body_mesh: Mesh = load("res://meshes/ghost_body.res")
	var sclera_mesh: Mesh = load("res://meshes/ghost_sclera.res")
	var pupils_mesh: Mesh = load("res://meshes/ghost_pupils.res")
	var slice_shader: Shader = load("res://shaders/slice.gdshader")

	var sclera_mat := ShaderMaterial.new()
	sclera_mat.shader = slice_shader
	sclera_mat.set_shader_parameter("albedo_color", Color(0.98, 0.99, 1.0))
	sclera_mat.set_shader_parameter("roughness", 0.12)
	sclera_mat.set_shader_parameter("emission_strength", 0.45)

	var pupil_mat := ShaderMaterial.new()
	pupil_mat.shader = slice_shader
	pupil_mat.set_shader_parameter("albedo_color", Color(0.05, 0.08, 0.24))
	pupil_mat.set_shader_parameter("roughness", 0.08)
	pupil_mat.set_shader_parameter("emission_strength", 0.08)

	for i in range(ghost_specs.size()):
		var holder := Node3D.new()
		var gcol: Color = ghost_specs[i][0]
		var hem: Color = ghost_specs[i][1]
		var brow_col: Color = ghost_specs[i][2]

		var mat := ShaderMaterial.new()
		mat.shader = slice_shader
		mat.set_shader_parameter("albedo_color", gcol)
		mat.set_shader_parameter("hem_color", hem)
		mat.set_shader_parameter("use_hem_gradient", 1.0)
		mat.set_shader_parameter("roughness", 0.25)
		mat.set_shader_parameter("emission_strength", 0.34)
		mat.set_shader_parameter("rim_strength", 0.72)
		mat.set_shader_parameter("skirt_wave", 1.0)

		var body := MeshInstance3D.new()
		body.mesh = body_mesh
		body.material_override = mat
		holder.add_child(body)

		var sclera := MeshInstance3D.new()
		sclera.mesh = sclera_mesh
		sclera.material_override = sclera_mat
		holder.add_child(sclera)

		var pupils := MeshInstance3D.new()
		pupils.mesh = pupils_mesh
		pupils.material_override = pupil_mat
		holder.add_child(pupils)

		var light := OmniLight3D.new()
		light.light_color = gcol
		light.light_energy = 1.6
		light.omni_range = 6.5
		holder.add_child(light)

		holder.scale = Vector3.ONE * 1.15
		showcase_root.add_child(holder)
		_orbit_ghosts.append(holder)


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if camera_pivot:
		camera_pivot.rotation.y += delta * 0.16
	if _center_pellet:
		_center_pellet.rotation.y += delta * 1.4
		_center_pellet.position.y = 1.35 + sin(t * 2.5) * 0.18
	for i in range(_orbit_ghosts.size()):
		var angle := t * 0.65 + float(i) * (TAU / 4.0)
		var radius := 3.6
		var g := _orbit_ghosts[i]
		g.position = Vector3(cos(angle) * radius, 1.1 + sin(t * 3.5 + float(i) * 1.5) * 0.14, sin(angle) * radius)
		# Always show the face to the viewer
		var cam := get_viewport().get_camera_3d()
		if cam:
			var target := Vector3(cam.global_position.x, g.global_position.y, cam.global_position.z)
			g.look_at(target, Vector3.UP, true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and (options_panel.visible or about_panel.visible):
			_on_back()


func _fade_panel_in(panel: Control) -> void:
	panel.visible = true
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.16)


func _on_play() -> void:
	Sound.play_ui_click()
	Events.stage = 1
	Events.best_run_streak = 0
	Events.set_total_score(0)
	Events.set_lives_left(3)
	SceneLoader.load_scene(SceneLoader.MAIN)


func _on_options() -> void:
	Sound.play_ui_click()
	main_panel.visible = false
	_fade_panel_in(options_panel)


func _on_about() -> void:
	Sound.play_ui_click()
	main_panel.visible = false
	_fade_panel_in(about_panel)


func _on_back() -> void:
	Sound.play_ui_click()
	options_panel.visible = false
	about_panel.visible = false
	_fade_panel_in(main_panel)
	if play_button:
		play_button.grab_focus()


func _on_quit() -> void:
	Sound.play_ui_click()
	get_tree().quit()


func _on_open_url() -> void:
	Sound.play_ui_click()
	OS.shell_open(ITCH_URL)
