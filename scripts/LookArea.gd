# PROTOTYPE - NOT FOR PRODUCTION
# Question: Can right-thumb drag replace mouse look without swallowing HUD taps?
# Date: 2026-12-13
extends Control


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		var ui := get_tree().get_first_node_in_group("ui")
		if ui != null:
			ui.look_delta += event.relative
