# PROTOTYPE - NOT FOR PRODUCTION
# Question: Does a 180px thumbstick still leave enough screen for the fight?
# Date: 2026-12-13
extends Control

var center := Vector2.ZERO
var dragging := false


func _ready() -> void:
	center = size * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			dragging = true
			center = event.position
		else:
			dragging = false
			_apply(Vector2.ZERO)
	elif event is InputEventScreenDrag and dragging:
		_apply(_norm(event.position - center))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		center = event.position
		if not event.pressed:
			_apply(Vector2.ZERO)
	elif event is InputEventMouseMotion and dragging:
		_apply(_norm(event.position - center))


func _norm(v: Vector2) -> Vector2:
	return Vector2(clampf(v.x, -70.0, 70.0), clampf(v.y, -70.0, 70.0)) / 70.0


func _apply(v: Vector2) -> void:
	var ui := get_tree().get_first_node_in_group("ui")
	if ui != null:
		ui.joystick = v
	var knob := get_node_or_null("Knob")
	if knob != null:
		knob.position = Vector2(64.0, 64.0) + v * 60.0
