# PROTOTYPE - NOT FOR PRODUCTION
# Question: Does third-person sword/gun handling read clearly on a touch screen?
# Date: 2026-12-13
extends Node3D

var net_id := 1
var yaw := 0.0
var pitch := -0.18
var swing_t := 0.0
var send_acc := 0.0
var prev_swing := false
var prev_build := false
var prev_interact := false
var prev_reload := false
var selected := 0

var ui: Node
var vis: Node3D
var sword_pivot: Node3D
var yaw_node: Node3D
var pitch_node: Node3D
var spring: SpringArm3D
var cam: Camera3D
var muzzle: MeshInstance3D


func _ready() -> void:
	ui = get_tree().get_first_node_in_group("ui")

	vis = Node3D.new()
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.45
	cap.height = 1.8
	body.mesh = cap
	body.position.y = 0.9
	body.material_override = _mat(Color(1.0, 0.55, 0.15))
	vis.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.34
	sph.radial_segments = 8
	sph.rings = 5
	head.mesh = sph
	head.position.y = 2.05
	head.material_override = _mat(Color(1.0, 0.82, 0.35))
	vis.add_child(head)

	sword_pivot = Node3D.new()
	sword_pivot.position = Vector3(0.6, 1.35, 0.25)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 1.25, 0.05)
	blade.mesh = bm
	blade.position.y = 0.62
	blade.material_override = _mat(Color(0.85, 0.95, 1.0), true)
	sword_pivot.add_child(blade)
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.42, 0.08, 0.1)
	guard.mesh = gm
	guard.material_override = _mat(Color(0.95, 0.8, 0.2), true)
	sword_pivot.add_child(guard)
	vis.add_child(sword_pivot)
	add_child(vis)

	muzzle = MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.12
	muzzle.mesh = mm
	muzzle.material_override = _mat(Color(1.0, 0.9, 0.3), true)
	muzzle.visible = false
	add_child(muzzle)

	yaw_node = Node3D.new()
	yaw_node.position = Vector3(0.0, 1.7, 0.0)
	pitch_node = Node3D.new()
	spring = SpringArm3D.new()
	spring.spring_length = 4.3
	cam = Camera3D.new()
	cam.fov = 78
	spring.add_child(cam)
	pitch_node.add_child(spring)
	yaw_node.add_child(pitch_node)
	add_child(yaw_node)

	var st = Net.client_states.get(net_id)
	if st != null:
		global_position = st["pos"]


func _mat(c: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.4
	return m


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.2, 0.9)


func _physics_process(delta: float) -> void:
	if ui != null:
		yaw -= ui.look_delta.x * 0.003
		pitch = clampf(pitch - ui.look_delta.y * 0.003, -1.2, 0.9)
		ui.look_delta = Vector2.ZERO

	var f := 0.0
	var r := 0.0
	if Input.is_key_pressed(KEY_W):
		f += 1.0
	if Input.is_key_pressed(KEY_S):
		f -= 1.0
	if Input.is_key_pressed(KEY_D):
		r += 1.0
	if Input.is_key_pressed(KEY_A):
		r -= 1.0
	if ui != null and ui.joystick.length() > 0.12:
		r = ui.joystick.x
		f = -ui.joystick.y

	var jump: bool = Input.is_key_pressed(KEY_SPACE) or (ui != null and ui.btn["jump"])
	var sprint: bool = Input.is_key_pressed(KEY_SHIFT) or (ui != null and ui.btn["sprint"])
	var fire: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (ui != null and ui.btn["fire"])
	var swing: bool = Input.is_key_pressed(KEY_F) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or (ui != null and ui.btn["swing"])
	var build: bool = Input.is_key_pressed(KEY_Q) or (ui != null and ui.btn["build"])
	var interact: bool = Input.is_key_pressed(KEY_E) or (ui != null and ui.btn["interact"])
	var reload: bool = Input.is_key_pressed(KEY_R) or (ui != null and ui.btn["reload"])

	for i in range(7):
		if Input.is_key_pressed(KEY_1 + i):
			selected = i
	if ui != null and ui.selected_slot >= 0:
		selected = ui.selected_slot
		ui.selected_slot = -1

	var input := {
		"fwd": f,
		"side": r,
		"sprint": sprint,
		"jump": jump,
		"yaw": yaw,
	}

	send_acc += delta
	if send_acc >= 1.0 / 30.0:
		send_acc = 0.0
		Net.inp(input)
		var dir: Vector3 = cam.global_transform.basis * Vector3(0.0, 0.0, -1.0)
		if fire:
			Net.act("shoot", {"dir": dir})
			muzzle.visible = true
			muzzle.scale = Vector3(1.0, 1.0, 1.0) * randf_range(0.7, 1.4)

	if swing and not prev_swing:
		swing_t = 0.35
		Net.act("swing")
	if build and not prev_build:
		Net.act("build")
	if interact and not prev_interact:
		Net.act("interact")
	if reload and not prev_reload:
		Net.act("reload")
	if selected != Net.client_states.get(net_id, {}).get("sel", selected):
		Net.act("select", {"index": selected})
	prev_swing = swing
	prev_build = build
	prev_interact = interact
	prev_reload = reload

	muzzle.visible = false

	var st = Net.client_states.get(net_id)
	if st != null:
		global_position = global_position.lerp(st["pos"], 0.35)
		if selected != st["sel"] and not Input.is_key_pressed(KEY_TAB):
			selected = st["sel"]

	vis.rotation.y = st["yaw"] if st != null else yaw
	yaw_node.rotation.y = yaw + PI
	pitch_node.rotation.x = pitch

	if swing_t > 0.0:
		swing_t -= delta
		var t := clampf(1.0 - swing_t / 0.35, 0.0, 1.0)
		sword_pivot.rotation.z = lerpf(-1.3, 1.5, t)
	else:
		sword_pivot.rotation.z = lerpf(sword_pivot.rotation.z, -0.5, delta * 8.0)
