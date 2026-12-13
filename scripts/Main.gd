# PROTOTYPE - NOT FOR PRODUCTION
# Question: Can menu, local solo and remote client boot the same BR loop?
# Date: 2026-12-13
extends Node

var ui: CanvasLayer
var world: Node3D
var player: Node3D


func _ready() -> void:
	add_to_group("main")
	if OS.get_cmdline_args().has("--server"):
		Net.start_server()
		return
	ui = preload("res://scripts/UI.gd").new()
	add_child(ui)
	Net.welcome_received.connect(_on_welcome)


func start_local() -> void:
	Net.start_local()


func start_client(ip: String) -> void:
	Net.start_client(ip)


func _on_welcome(id: int) -> void:
	if world == null:
		world = preload("res://scripts/World.gd").new()
		add_child(world)
	if player == null:
		player = preload("res://scripts/Player.gd").new()
		player.set("net_id", id)
		add_child(player)
	if ui != null and ui.has_method("show_hud"):
		ui.show_hud()
