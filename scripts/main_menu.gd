class_name MainMenu
extends Node
## Upgraded cyber-arcade Main Menu featuring a live orbiting 3D diorama of the
## neon grid floor, glowing Power Pellet, and the 4 animated ghosts under the
## SpaceSkies nebula.

@onready var main_panel: Control = $Canvas/Main
@onready var options_panel: Control = $Canvas/Options
@onready var about_panel: Control = $Canvas/About
@onready var high_score_label: Label = $Canvas/Main/HeaderBox/HighScoreLabel
@onready var play_button: Button = $Canvas/Main/MenuCard/VBox/PlayButton
@onready var camera_pivot: Node3D = $CameraPivot
@onready var showcase_root: Node3D = $ShowcaseRoot
@onready var edge_quad: MeshInstance3D = $CameraPivot/Camera3D/EdgeDetectQuad

const ITCH_URL := "https://sushiwaumai.itch.io/"

var _orbit_ghosts: Array[Node3D] = []
var _center_pellet: Node3D = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	options_panel.visible = false
	about_panel.visible = false
	main_panel.visible = true
	if high_score_label:
		high_score_label.text = "HIGH SCORE: %d" % Events.high_score
	if play_button:
		play_button.grab_focus()
	Events.settings_changed.connect(_apply_graphics_settings)
	_apply_graphics_settings()
	_build_3d_showcase()


func _exit_tree() -> void:
	if Events.settings_changed.is_connected(_apply_graphics_settings):
		Events.settings_changed.disconnect(_apply_graphics_settings)


func _apply_graphics_settings() -> void:
	if edge_quad:
		edge_quad.visible = Events.edge_outlines_enabled


func _build_3d_showcase() -> void:
	if showcase_root == null:
		return

	# Neon cyber-grid floor platform
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(28, 28)
	floor_mesh.mesh = pm
	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/maze_wall.gdshader")
	floor_mesh.material_override = wall_mat
	showcase_root.add_child(floor_mesh)

	# Glowing central Power Pellet
	var pp_mesh := MeshInstance3D.new()
	pp_mesh.mesh = load("res://meshes/power_pellet.tres")
	var pp_mat := StandardMaterial3D.new()
	pp_mat.albedo_color = Color(1.0, 0.55, 0.2, 1.0)
	pp_mat.emission_enabled = true
	pp_mat.emission = Color(1.0, 0.48, 0.12, 1.0)
	pp_mat.emission_energy_multiplier = 2.0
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

	# Orbiting 4 classic ghosts (Blinky, Pinky, Inky, Clyde)
	var ghost_specs := [
		["res://textures/RedGhost.png", Color(1.0, 0.2, 0.2)],
		["res://textures/PinkGhost.png", Color(1.0, 0.35, 0.85)],
		["res://textures/CyanGhost.png", Color(0.1, 0.95, 1.0)],
		["res://textures/OrangeGhost.png", Color(1.0, 0.55, 0.1)],
	]
	var body_mesh: Mesh = load("res://meshes/ghost_body.tres")
	var eye_mesh: Mesh = load("res://meshes/ghost_eyes.tres")
	var slice_shader: Shader = load("res://shaders/slice.gdshader")

	for i in range(ghost_specs.size()):
		var holder := Node3D.new()
		var tex: Texture2D = load(ghost_specs[i][0])
		var gcol: Color = ghost_specs[i][1]
		var mat := ShaderMaterial.new()
		mat.shader = slice_shader
		mat.set_shader_parameter("albedo", tex)
		mat.set_shader_parameter("has_albedo", 1.0)
		mat.set_shader_parameter("emission_strength", 0.3)

		var body := MeshInstance3D.new()
		body.mesh = body_mesh
		body.material_override = mat
		holder.add_child(body)

		var eyes := MeshInstance3D.new()
		eyes.mesh = eye_mesh
		eyes.material_override = mat
		holder.add_child(eyes)

		var light := OmniLight3D.new()
		light.light_color = gcol
		light.light_energy = 1.6
		light.omni_range = 6.0
		holder.add_child(light)

		holder.scale = Vector3.ONE * 0.72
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
		# Face tangent direction along orbit
		g.rotation.y = -angle


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and (options_panel.visible or about_panel.visible):
			_on_back()


func _on_play() -> void:
	Events.set_total_score(0)
	Events.set_lives_left(3)
	SceneLoader.load_scene(SceneLoader.MAIN)


func _on_options() -> void:
	main_panel.visible = false
	options_panel.visible = true


func _on_about() -> void:
	main_panel.visible = false
	about_panel.visible = true


func _on_back() -> void:
	options_panel.visible = false
	about_panel.visible = false
	main_panel.visible = true
	if play_button:
		play_button.grab_focus()


func _on_quit() -> void:
	get_tree().quit()


func _on_open_url() -> void:
	OS.shell_open(ITCH_URL)
