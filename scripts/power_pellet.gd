class_name PowerPellet
extends Pellet
## Port of PowerPellet.cs: also raises power_pellet_collect when eaten.

func _get_collected() -> void:
	super._get_collected()
	Sound.play_power_pellet()
	Events.power_pellet_collect.emit()
