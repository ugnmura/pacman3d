class_name UILoader
extends Node
## Port of UILoader.cs: the UI scene (UI.unity) is loaded additively on top of
## Main (loadMode 1 in the original). Here we instantiate the UI scene as a
## child so it overlays the 3D game.

const UI_SCENE := "res://scenes/ui.tscn"


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UILayer"
	layer.layer = 10
	add_child(layer)
	var ui: Control = (load(UI_SCENE) as PackedScene).instantiate()
	layer.add_child(ui)
