class_name UILoader
extends Node
## Loads the HUD overlay scene cleanly using SceneLoader's preloaded cache.

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UILayer"
	layer.layer = 10
	add_child(layer)
	var packed := SceneLoader.get_packed(SceneLoader.UI)
	if packed:
		layer.add_child(packed.instantiate())
