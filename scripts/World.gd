# PROTOTYPE - NOT FOR PRODUCTION
# Question: Can primitive-only low-poly assets sell a bright cartoony BR arena on mobile?
# Date: 2026-12-13
extends Node3D

var avatars := {}
var chest_nodes := {}
var wall_nodes := {}
var zone_ring: MeshInstance3D
var plane: Node3D
var tracer_mat: StandardMaterial3D


func _ready() -> void:
	_build_arena()
	_build_zone()
	_build_plane()
	tracer_mat = _mat(Color(1.0, 0.9, 0.25), true)
	Net.game_event.connect(_on_event)


func _mat(c: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.6
	return m


func _box(size: Vector3, c: Color, pos: Vector3, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat(c, glow)
	return mi


func _build_arena() -> void:
	add_child(_box(Vector3(450.0, 1.0, 450.0), Color(0.31, 0.72, 0.42), Vector3(0.0, -0.5, 0.0)))
	add_child(_box(Vector3(30.0, 0.08, 450.0), Color(0.62, 0.62, 0.66), Vector3(0.0, 0.02, 0.0)))
	add_child(_box(Vector3(450.0, 0.08, 30.0), Color(0.62, 0.62, 0.66), Vector3(0.0, 0.02, 0.0)))

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var colors := [Color(0.95, 0.45, 0.42), Color(0.35, 0.6, 0.95), Color(0.98, 0.78, 0.3), Color(0.65, 0.45, 0.9)]
	for i in range(46):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(18.0, 190.0)
		var p := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var h := rng.randf_range(4.0, 14.0)
		var w := rng.randf_range(6.0, 14.0)
		var b := _box(Vector3(w, h, w * rng.randf_range(0.7, 1.3)), colors[i % colors.size()], p + Vector3(0.0, h * 0.5, 0.0))
		b.rotation.y = rng.randf_range(0.0, TAU)
		add_child(b)
		var roof := _box(Vector3(w * 1.1, 0.5, w * 1.1), Color(0.95, 0.95, 0.98), p + Vector3(0.0, h + 0.25, 0.0))
		roof.rotation.y = b.rotation.y
		add_child(roof)

	for i in range(70):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(10.0, 205.0)
		var p := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var trunk := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.25
		cm.bottom_radius = 0.35
		cm.height = 2.4
		cm.radial_segments = 5
		trunk.mesh = cm
		trunk.position = p + Vector3(0.0, 1.2, 0.0)
		trunk.material_override = _mat(Color(0.45, 0.3, 0.18))
		add_child(trunk)
		var crown := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.9
		sm.radial_segments = 6
		sm.rings = 4
		crown.mesh = sm
		crown.position = p + Vector3(0.0, 3.6, 0.0)
		crown.material_override = _mat(Color(0.16, 0.62, 0.3))
		add_child(crown)


func _build_zone() -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.985
	tm.outer_radius = 1.0
	tm.rings = 64
	tm.ring_segments = 6
	zone_ring = MeshInstance3D.new()
	zone_ring.mesh = tm
	zone_ring.position.y = 0.5
	zone_ring.material_override = _mat(Color(0.3, 0.9, 1.0), true)
	add_child(zone_ring)


func _build_plane() -> void:
	plane = Node3D.new()
	plane.add_child(_box(Vector3(12.0, 2.2, 3.0), Color(0.95, 0.95, 0.98), Vector3.ZERO))
	plane.add_child(_box(Vector3(2.0, 0.4, 20.0), Color(0.2, 0.45, 0.85), Vector3(0.0, 0.6, 0.0)))
	plane.add_child(_box(Vector3(0.4, 4.0, 3.0), Color(0.2, 0.45, 0.85), Vector3(0.0, 1.6, 1.0)))
	add_child(plane)


func _make_avatar(id: int, s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var cap := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.45
	cm.height = 1.8
	cap.mesh = cm
	cap.position.y = 0.9
	cap.material_override = _mat(Color(0.9, 0.35, 0.35))
	n.add_child(cap)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.radial_segments = 6
	sm.rings = 4
	head.mesh = sm
	head.position.y = 2.05
	head.material_override = _mat(Color(1.0, 0.82, 0.4))
	n.add_child(head)
	var lab := Label3D.new()
	lab.text = s["name"]
	lab.font_size = 36
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.position = Vector3(0.0, 2.9, 0.0)
	lab.modulate = Color(1.0, 1.0, 1.0)
	n.add_child(lab)
	var sword := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 1.0, 0.04)
	sword.mesh = bm
	sword.position = Vector3(0.6, 1.3, 0.3)
	sword.rotation.z = -0.5
	sword.material_override = _mat(Color(0.9, 0.95, 1.0), true)
	n.add_child(sword)
	add_child(n)
	avatars[id] = n
	return n


func _process(_delta: float) -> void:
	var z: Dictionary = Net.client_zone
	zone_ring.position.x = z["cx"]
	zone_ring.position.z = z["cz"]
	zone_ring.scale = Vector3(z["radius"], 1.0, z["radius"])

	var loaded_ids := {}
	for id in Net.client_states:
		if id == Net.local_id:
			continue
		var s: Dictionary = Net.client_states[id]
		var n: Node3D = avatars.get(id)
		if n == null:
			n = _make_avatar(id, s)
		loaded_ids[id] = true
		n.global_position = s["pos"]
		n.rotation.y = s["yaw"]
		n.visible = s["alive"]

	for id in avatars:
		if not loaded_ids.has(id):
			avatars[id].queue_free()
			avatars.erase(id)

	for cid in Net.client_chests:
		var c: Dictionary = Net.client_chests[cid]
		var n: Node3D = chest_nodes.get(cid)
		if n == null:
			n = Node3D.new()
			n.add_child(_box(Vector3(0.9, 0.55, 0.7), Color(1.0, 0.78, 0.12), Vector3.ZERO, true))
			n.add_child(_box(Vector3(0.95, 0.12, 0.75), Color(1.0, 0.9, 0.3), Vector3(0.0, 0.34, 0.0), true))
			add_child(n)
			chest_nodes[cid] = n
		n.global_position = c["pos"]
		n.visible = not c["opened"]

	for wid in Net.client_walls:
		var w: Dictionary = Net.client_walls[wid]
		var n: MeshInstance3D = wall_nodes.get(wid)
		if n == null:
			n = _box(Vector3(4.0, 3.0, 0.3), Color(0.25, 0.75, 1.0), Vector3.ZERO, true)
			add_child(n)
			wall_nodes[wid] = n
		n.global_position = w["pos"] + Vector3(0.0, 1.5, 0.0)
		n.rotation.y = w["yaw"]
		n.scale.y = clampf(w["hp"] / Config.WALL_HP, 0.3, 1.0)

	var flyer := false
	for id in Net.client_states:
		var s: Dictionary = Net.client_states[id]
		if s["drop"] == Config.DropState.PLANE:
			plane.global_position = Vector3(s["pos"].x, 120.0, s["pos"].z + 1.5)
			flyer = true
			break
	if not flyer:
		var t := fmod(float(Time.get_ticks_msec()) * 0.001, 24.0) / 24.0
		plane.global_position = Vector3(lerpf(-260.0, 260.0, t), 120.0, 0.0)
		plane.rotation.y = PI * 0.5


func _on_event(ev: Dictionary) -> void:
	match ev["t"]:
		"shot":
			var a := Vector3(ev["from"][0], ev["from"][1], ev["from"][2])
			var b := Vector3(ev["to"][0], ev["to"][1], ev["to"][2])
			var mid := (a + b) * 0.5
			var len := a.distance_to(b)
			var tracer := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.07, 0.07, 1.0)
			tracer.mesh = bm
			tracer.position = mid
			tracer.scale = Vector3(1.0, 1.0, maxf(len, 0.1))
			tracer.look_at(b, Vector3.UP)
			tracer.material_override = tracer_mat
			add_child(tracer)
			var tw := create_tween()
			tw.tween_property(tracer, "scale", Vector3.ZERO, 0.12)
			tw.tween_callback(tracer.queue_free)
		"loot", "death":
			var id: int = ev["id"]
			var st = Net.client_states.get(id)
			var p: Vector3 = st["pos"] if st != null else Vector3.ZERO
			var col := Color(1.0, 0.85, 0.2) if ev["t"] == "loot" else Color(1.0, 0.2, 0.2)
			for i in range(6):
				var s := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.16
				sm.radial_segments = 5
				sm.rings = 3
				s.mesh = sm
				s.material_override = _mat(col, true)
				s.position = p + Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0))
				add_child(s)
				var tw := create_tween()
				tw.tween_property(s, "position", s.position + Vector3(randf_range(-1.5, 1.5), 2.5, randf_range(-1.5, 1.5)), 0.6)
				tw.parallel().tween_property(s, "scale", Vector3.ZERO, 0.6)
				tw.tween_callback(s.queue_free)
