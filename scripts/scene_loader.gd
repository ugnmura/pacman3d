class_name SceneLoader
extends Node
## Fast non-hitching scene loader with background threaded preloading and
## cached PackedScene lookup so PLAY / Retry / Next Stage transition smoothly.

const MAIN_MENU := "res://scenes/main_menu.tscn"
const MAIN := "res://scenes/main.tscn"
const UI := "res://scenes/ui.tscn"

static var _preloaded := {}


static func preload_in_background(path: String) -> void:
	if _preloaded.has(path):
		return
	var st := ResourceLoader.load_threaded_get_status(path)
	if st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path, "PackedScene")


static func get_packed(path: String) -> PackedScene:
	if _preloaded.has(path):
		return _preloaded[path]
	var st := ResourceLoader.load_threaded_get_status(path)
	if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var res := ResourceLoader.load_threaded_get(path) as PackedScene
		if res != null:
			_preloaded[path] = res
			return res
	var loaded := ResourceLoader.load(path) as PackedScene
	if loaded != null:
		_preloaded[path] = loaded
	return loaded


static func load_scene(path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Pellet.reset_registry()
	Events.set_can_interact(false)
	Engine.time_scale = 1.0
	var packed := get_packed(path)
	if packed != null:
		tree.change_scene_to_packed(packed)
	else:
		tree.change_scene_to_file(path)


static func reload() -> void:
	load_scene(MAIN)
