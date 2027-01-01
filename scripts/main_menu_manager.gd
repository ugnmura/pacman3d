class_name MainMenuManager
extends Node
## Port of MainMenuManager.cs: quit the game and open the itch.io page.

func quit_game() -> void:
	get_tree().quit()


func open_url(url: String) -> void:
	OS.shell_open(url)
