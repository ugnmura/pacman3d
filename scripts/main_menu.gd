class_name MainMenu
extends Node
## Port of MainMenu.unity + MainMenuManager.cs + OptionsMenu.cs: the title
## screen (Play / Options / About / Quit), the options panel (Master / Music /
## SFX / Sensitivity sliders) and the about panel. Layout and font sizes from
## the original scene (VT323; title 95, buttons 70, labels 42-72).

@onready var options_panel: Control = $Canvas/Options
@onready var about_panel: Control = $Canvas/About

const ITCH_URL := "https://sushiwaumai.itch.io/"


func _ready() -> void:
	options_panel.visible = false
	about_panel.visible = false


func _on_play() -> void:
	SceneLoader.load_scene(SceneLoader.MAIN)

func _on_options() -> void:
	options_panel.visible = true

func _on_about() -> void:
	about_panel.visible = true

func _on_back() -> void:
	options_panel.visible = false
	about_panel.visible = false

func _on_quit() -> void:
	get_tree().quit()  # port of MainMenuManager.QuitGame

func _on_open_url() -> void:
	OS.shell_open(ITCH_URL)  # port of MainMenuManager.OpenURL
