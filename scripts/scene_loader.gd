class_name SceneLoader
extends Node
## Port of SceneLoader.cs (the parts actually used): load a scene by name,
## reset the time scale, and reload the current scene.

const MAIN_MENU := "res://scenes/main_menu.tscn"
const MAIN := "res://scenes/main.tscn"
const UI := "res://scenes/ui.tscn"


static func load_scene(path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# Reset per-scene state that must not carry over.
	Pellet.reset_registry()
	Events.set_can_interact(false)
	Engine.time_scale = 1.0
	tree.change_scene_to_file(path)


static func reload() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.reload_current_scene()
