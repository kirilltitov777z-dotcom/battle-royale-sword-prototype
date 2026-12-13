# PROTOTYPE - NOT FOR PRODUCTION
# Question: Can one authoritative 20+ player loop own damage, zone, loot and walls on mobile?
# Date: 2026-12-13
extends Node

signal welcome_received(id)
signal game_event(ev)

var mode := Config.MODE_NONE
var local_id := 1
var server_ip := "127.0.0.1"
var port := 7777
var tick_acc := 0.0
var tick_count := 0
var next_wall_id := 1

var players := {}
var bots := {}
var chests := {}
var walls := {}
var events := []

var zone := {"cx": 0.0, "cz": 0.0, "radius": 220.0, "target": 8.0, "phase": 0, "timer": 25.0}

var client_states := {}
var client_chests := {}
var client_walls := {}
var client_zone := {"cx": 0.0, "cz": 0.0, "radius": 220.0, "phase": 0, "timer": 25.0}
var snapshot := {}


func start_server(p_port := 7777) -> void:
	mode = Config.MODE_SERVER
	port = p_port
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	peer.create_server(port, Config.MAX_PLAYERS)
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	_generate_world()
	_spawn_bots(22)
	print("[SRV] listening on :", port, " with ", bots.size(), " bots")


func start_local() -> void:
	mode = Config.MODE_LOCAL
	local_id = 1
	tick_acc = 0.0
	_generate_world()
	_spawn_bots(22)
	players[1] = _new_state(1, "Ты")
	welcome_received.emit(local_id)
	print("[LOCAL] solo drop with ", bots.size(), " bots")


func start_client(ip := "127.0.0.1", p_port := 7777) -> void:
	mode = Config.MODE_CLIENT
	server_ip = ip
	port = p_port
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	peer.create_client(ip, port)
	multiplayer.multiplayer_peer = peer
	print("[CLIENT] connecting to ", ip, ":", port)


func _peer_connected(id: int) -> void:
	if players.has(id):
		return
	players[id] = _new_state(id, "Боец " + str(id))
	_welcome.rpc_id(id, id)


func _peer_disconnected(id: int) -> void:
	players.erase(id)


@rpc("authority", "call_remote", "reliable")
func _welcome(id: int) -> void:
	local_id = id
	welcome_received.emit(id)


func _new_state(id: int, pname: String) -> Dictionary:
	return {
		"id": id,
		"name": pname,
		"pos": Vector3(randf_range(-18.0, 18.0), 120.0, randf_range(-18.0, 18.0)),
		"vel": Vector3.ZERO,
		"yaw": randf_range(0.0, TAU),
		"hp": 100.0,
		"armor": 50.0,
		"alive": true,
		"drop": Config.DropState.PLANE,
		"chute": false,
		"input": {"fwd": 0.0, "side": 0.0, "sprint": false, "jump": false},
		"own": [true, false, false, false, false, false, false],
		"ammo": {"pistol": 0, "smg": 0, "rifle": 0, "lmg": 0, "shotgun": 0, "sniper": 0},
		"sel": 0,
		"buffs": {},
		"kills": 0,
		"cd_fire": 0.0,
		"cd_swing": 0.0,
		"cd_build": 0.0,
		"slow": 0.0,
		"jump_prev": false,
		"bot": false,
		"think": 0.0,
	}


func _generate_world() -> void:
	chests.clear()
	walls.clear()
	zone = {"cx": 0.0, "cz": 0.0, "radius": 220.0, "target": 8.0, "phase": 0, "timer": 25.0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	chests[1] = {"pos": Vector3(8.0, 0.6, 8.0), "opened": false, "contents": ""}
	for i in range(1, Config.CHEST_COUNT):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(14.0, Config.MAP_RADIUS - 18.0)
		chests[i + 1] = {"pos": Vector3(cos(ang) * rad, 0.6, sin(ang) * rad), "opened": false, "contents": ""}


func _spawn_bots(n: int) -> void:
	bots.clear()
	for i in range(n):
		var id := 1000 + i
		var b := _new_state(id, "Бот " + str(i + 1))
		b["bot"] = true
		b["drop"] = Config.DropState.LANDED
		b["pos"] = Vector3(randf_range(-150.0, 150.0), 1.0, randf_range(-150.0, 150.0))
		b["own"][randi() % 7] = true
		b["sel"] = randi() % 7
		var k: String = Config.WEAPON_ORDER[b["sel"]]
		if k != "sword":
			b["ammo"][k] = Config.WEAPONS[k].mag * 2
		b["think"] = randf_range(0.0, 0.5)
		bots[id] = b


func _process(delta: float) -> void:
	if mode == Config.MODE_SERVER or mode == Config.MODE_LOCAL:
		tick_acc += delta
		var step := 1.0 / Config.TICK_RATE
		while tick_acc >= step:
			tick_acc -= step
			_tick(step)


func _tick(d: float) -> void:
	tick_count += 1
	zone.timer -= d
	if zone.timer <= 0.0:
		zone.phase += 1
		zone.timer = 22.0
		zone.target = maxf(6.0, zone.radius * 0.62)
		events.append({"t": "zone", "phase": zone.phase})
	zone.radius = maxf(zone.target, zone.radius - 1.6 * d)

	for id in players:
		_sim(players[id], d)
	for id in bots:
		_bot_think(bots[id], d)
		_sim(bots[id], d)

	for s in _all_states():
		if not s["alive"]:
			continue
		var dist := Vector2(s["pos"].x - zone.cx, s["pos"].z - zone.cz).length()
		if dist > zone.radius:
			_damage(s, (2.0 + float(zone.phase) * 2.5) * d, 0, "zone")

	_broadcast()


func _all_states() -> Array:
	var out := []
	for id in players:
		out.append(players[id])
	for id in bots:
		out.append(bots[id])
	return out


func _sim(s: Dictionary, d: float) -> void:
	if not s["alive"]:
		return
	s["cd_fire"] = maxf(0.0, s["cd_fire"] - d)
	s["cd_swing"] = maxf(0.0, s["cd_swing"] - d)
	s["cd_build"] = maxf(0.0, s["cd_build"] - d)
	s["slow"] = maxf(0.0, s["slow"] - d)
	var inp: Dictionary = s["input"]
	var jump_edge := bool(inp["jump"]) and not bool(s["jump_prev"])
	s["jump_prev"] = inp["jump"]

	match s["drop"]:
		Config.DropState.PLANE:
			s["pos"].x += 30.0 * d
			s["pos"].y = 120.0
			if jump_edge:
				s["drop"] = Config.DropState.FREEFALL
				s["vel"] = Vector3(0.0, -2.0, 0.0)
				events.append({"t": "exit", "id": s["id"]})
			return
		Config.DropState.FREEFALL:
			s["vel"].y -= Config.GRAVITY * d
			s["pos"].y += s["vel"].y * d
			_move_horizontal(s, d, 0.55)
			if jump_edge:
				s["drop"] = Config.DropState.PARACHUTE
				s["chute"] = true
				events.append({"t": "chute", "id": s["id"]})
			if s["pos"].y <= 1.0:
				_land(s)
			return
		Config.DropState.PARACHUTE:
			s["vel"].y = maxf(-6.0, s["vel"].y - Config.GRAVITY * 0.18 * d)
			s["pos"].y += s["vel"].y * d
			_move_horizontal(s, d, 0.85)
			if s["pos"].y <= 1.0:
				_land(s)
			return
		Config.DropState.LANDED:
			_move_horizontal(s, d, 1.0)
			if jump_edge and s["pos"].y <= 1.02:
				s["vel"].y = Config.JUMP_VELOCITY
			s["vel"].y -= Config.GRAVITY * d
			s["pos"].y += s["vel"].y * d
			if s["pos"].y < 1.0:
				s["pos"].y = 1.0
				s["vel"].y = 0.0
			_resolve_walls(s)


func _move_horizontal(s: Dictionary, d: float, mul: float) -> void:
	var f := float(s["input"]["fwd"])
	var r := float(s["input"]["side"])
	var lr := Vector2(f, r)
	if lr.length() > 1.0:
		lr = lr.normalized()
	var speed := Config.SPRINT_SPEED if s["input"]["sprint"] else Config.PLAYER_SPEED
	speed *= mul
	if s["slow"] > 0.0:
		speed *= 0.45
	var fw := Vector3(sin(s["yaw"]), 0.0, cos(s["yaw"]))
	var rt := Vector3(cos(s["yaw"]), 0.0, -sin(s["yaw"]))
	var v := fw * lr.x + rt * lr.y
	s["pos"].x += v.x * speed * d
	s["pos"].z += v.z * speed * d
	var flat := Vector2(s["pos"].x, s["pos"].z)
	if flat.length() > Config.MAP_RADIUS:
		flat = flat.normalized() * Config.MAP_RADIUS
		s["pos"].x = flat.x
		s["pos"].z = flat.y


func _land(s: Dictionary) -> void:
	s["pos"].y = 1.0
	s["vel"] = Vector3.ZERO
	s["drop"] = Config.DropState.LANDED
	s["chute"] = false
	events.append({"t": "land", "id": s["id"]})


func _resolve_walls(s: Dictionary) -> void:
	for wid in walls:
		var w: Dictionary = walls[wid]
		var right := Vector3(cos(w["yaw"]), 0.0, -sin(w["yaw"]))
		var a: Vector3 = w["pos"] - right * 2.0
		var b: Vector3 = w["pos"] + right * 2.0
		var ab := b - a
		var t := clampf((s["pos"] - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var closest := a + ab * t
		var delta := Vector2(s["pos"].x - closest.x, s["pos"].z - closest.z)
		if delta.length() < 0.75 and delta.length() > 0.0001:
			delta = delta.normalized() * 0.75
			s["pos"].x = closest.x + delta.x
			s["pos"].z = closest.y


func _bot_think(b: Dictionary, d: float) -> void:
	b["think"] -= d
	if b["think"] > 0.0:
		return
	b["think"] = randf_range(0.25, 0.7)

	var target = null
	var best := 1.0e9
	for other in _all_states():
		if other == b or not other["alive"]:
			continue
		var dist: float = other["pos"].distance_to(b["pos"])
		if dist < best and dist < 90.0:
			best = dist
			target = other

	var dc := Vector2(b["pos"].x - zone.cx, b["pos"].z - zone.cz).length()
	if dc > zone.radius - 10.0:
		b["yaw"] = atan2(zone.cx - b["pos"].x, zone.cz - b["pos"].z)
		b["input"]["fwd"] = 1.0
		b["input"]["sprint"] = true
	elif target != null:
		b["yaw"] = atan2(target["pos"].x - b["pos"].x, target["pos"].z - b["pos"].z)
		if best > 8.0:
			b["input"]["fwd"] = 1.0
			b["input"]["sprint"] = true
			var k: String = Config.WEAPON_ORDER[b["sel"]]
			if k != "sword" and b["ammo"][k] > 0 and randf() < 0.55:
				var from: Vector3 = b["pos"] + Vector3(0.0, 1.5, 0.0)
				var to: Vector3 = target["pos"] + Vector3(0.0, 1.2, 0.0)
				_shoot(b, (to - from).normalized())
		else:
			b["input"]["fwd"] = 0.0
			if b["cd_swing"] <= 0.0:
				_melee(b)
			if randf() < 0.25:
				_build_wall(b)
	else:
		b["input"]["fwd"] = 1.0
		b["input"]["sprint"] = false
		b["yaw"] = randf_range(0.0, TAU)

	for cid in chests:
		var c: Dictionary = chests[cid]
		if not c["opened"] and c["pos"].distance_to(b["pos"]) < 4.0:
			_loot(b, cid)


func _damage(target: Dictionary, amount: float, attacker: int, cause: String) -> void:
	if not target["alive"]:
		return
	var hp := float(target["hp"])
	var armor := float(target["armor"])
	if armor > 0.0 and cause != "zone":
		var absorbed := minf(armor, amount * 0.6)
		armor -= absorbed
		hp -= amount - absorbed
		target["armor"] = armor
	else:
		hp -= amount
	target["hp"] = hp
	events.append({"t": "hit", "id": target["id"], "by": attacker, "dmg": int(amount), "cause": cause})
	if hp <= 0.0:
		target["alive"] = false
		target["hp"] = 0.0
		if attacker != 0:
			var killer = players.get(attacker, bots.get(attacker))
			if killer != null:
				killer["kills"] += 1
		events.append({"t": "death", "id": target["id"], "by": attacker, "name": target["name"]})


func _melee(s: Dictionary) -> void:
	if s["cd_swing"] > 0.0 or s["drop"] != Config.DropState.LANDED:
		return
	var rate := Config.WEAPONS["sword"].rate
	if s["buffs"].has("swift"):
		rate *= 0.62
	s["cd_swing"] = rate
	var dmg := 34.0
	if s["buffs"].has("edge"):
		dmg *= 1.4
	events.append({"t": "swing", "id": s["id"], "pos": [s["pos"].x, s["pos"].y, s["pos"].z], "yaw": s["yaw"]})
	var fw := Vector3(sin(s["yaw"]), 0.0, cos(s["yaw"]))
	var got_kill := false
	for other in _all_states():
		if other == s or not other["alive"]:
			continue
		var delta: Vector3 = other["pos"] - s["pos"]
		var dist := delta.length()
		if dist > 3.2 or dist < 0.001:
			continue
		var flat := Vector3(delta.x, 0.0, delta.z).normalized()
		if fw.dot(flat) < -0.1:
			continue
		_damage(other, dmg, s["id"], "sword")
		if s["buffs"].has("frost"):
			other["slow"] = 2.0
		if s["buffs"].has("shock"):
			for third in _all_states():
				if third == s or third == other or not third["alive"]:
					continue
				if third["pos"].distance_to(other["pos"]) < 4.0:
					_damage(third, dmg * 0.5, s["id"], "sword")
		if not other["alive"]:
			got_kill = true
	if got_kill and s["buffs"].has("vamp"):
		s["hp"] = minf(100.0, s["hp"] + 18.0)


func _ray_wall(origin: Vector3, dir: Vector3, w: Dictionary, max_t: float) -> float:
	var right := Vector3(cos(w["yaw"]), 0.0, -sin(w["yaw"]))
	var normal := Vector3(sin(w["yaw"]), 0.0, cos(w["yaw"]))
	var denom := dir.dot(normal)
	if absf(denom) < 0.0001:
		return -1.0
	var t: float = (w["pos"] - origin).dot(normal) / denom
	if t <= 0.0 or t > max_t:
		return -1.0
	var hit := origin + dir * t
	if absf((hit - w["pos"]).dot(right)) > 2.0 or hit.y < 0.0 or hit.y > 3.0:
		return -1.0
	return t


func _shoot(s: Dictionary, dir: Vector3) -> void:
	if s["cd_fire"] > 0.0 or s["drop"] != Config.DropState.LANDED:
		return
	var key: String = Config.WEAPON_ORDER[s["sel"]]
	if key == "sword":
		return
	if s["ammo"][key] <= 0:
		return
	var w: Dictionary = Config.WEAPONS[key]
	s["cd_fire"] = w["rate"]
	s["ammo"][key] -= 1
	var origin: Vector3 = s["pos"] + Vector3(0.0, 1.5, 0.0)
	for i in range(w["pellets"]):
		var d := Vector3(
			dir.x + randf_range(-1.0, 1.0) * w["spread"],
			dir.y + randf_range(-1.0, 1.0) * w["spread"],
			dir.z + randf_range(-1.0, 1.0) * w["spread"]
		).normalized()
		var best_t := float(w["range"])
		var hit_target = null
		var hit_wall_id := 0
		var hit_pos := origin + d * best_t
		for wid in walls:
			var t := _ray_wall(origin, d, walls[wid], best_t)
			if t > 0.0 and t < best_t:
				best_t = t
				hit_target = walls[wid]
				hit_wall_id = wid
				hit_pos = origin + d * t
		for other in _all_states():
			if other == s or not other["alive"]:
				continue
			var center: Vector3 = other["pos"] + Vector3(0.0, 1.2, 0.0)
			var t: float = (center - origin).dot(d)
			if t <= 0.0 or t >= best_t:
				continue
			if (origin + d * t).distance_to(center) < 0.85:
				best_t = t
				hit_target = other
				hit_wall_id = 0
				hit_pos = origin + d * t
		if hit_target != null and hit_wall_id == 0:
			var dmg := float(w["damage"])
			if randf() < 0.12:
				dmg *= 1.6
			_damage(hit_target, dmg, s["id"], key)
		elif hit_wall_id != 0:
			hit_target["hp"] -= w["damage"] * 0.5
			if hit_target["hp"] <= 0.0:
				walls.erase(hit_wall_id)
		events.append({
			"t": "shot",
			"id": s["id"],
			"from": [origin.x, origin.y, origin.z],
			"to": [hit_pos.x, hit_pos.y, hit_pos.z],
		})


func _loot(s: Dictionary, cid: int) -> void:
	var c: Dictionary = chests[cid]
	if c["opened"]:
		return
	c["opened"] = true
	var gun: String = Config.CHEST_CONTENTS[randi() % Config.CHEST_CONTENTS.size()]
	var idx := Config.WEAPON_ORDER.find(gun)
	s["own"][idx] = true
	s["ammo"][gun] = Config.WEAPONS[gun].mag * 3
	s["sel"] = idx
	var keys: Array = Config.BUFFS.keys()
	var buff: String = keys[randi() % keys.size()]
	s["buffs"][buff] = mini(3, int(s["buffs"].get(buff, 0)) + 1)
	if buff == "titan":
		s["hp"] = minf(100.0, s["hp"] + 30.0)
		s["armor"] = minf(100.0, s["armor"] + 30.0)
	s["armor"] = minf(100.0, s["armor"] + 20.0)
	c["contents"] = gun + "/" + buff
	events.append({"t": "loot", "id": s["id"], "cid": cid, "gun": gun, "buff": buff})


func _build_wall(s: Dictionary) -> void:
	if s["cd_build"] > 0.0 or s["drop"] != Config.DropState.LANDED:
		return
	s["cd_build"] = 0.5
	var fw := Vector3(sin(s["yaw"]), 0.0, cos(s["yaw"]))
	var p: Vector3 = s["pos"] + fw * 2.5
	p.x = roundf(p.x / Config.WALL_GRID) * Config.WALL_GRID
	p.z = roundf(p.z / Config.WALL_GRID) * Config.WALL_GRID
	p.y = 0.0
	for wid in walls:
		if walls[wid]["pos"].distance_to(p) < 0.5:
			return
	var wid := next_wall_id
	next_wall_id += 1
	walls[wid] = {"pos": p, "yaw": s["yaw"], "hp": Config.WALL_HP}
	events.append({"t": "wall", "id": s["id"], "wid": wid})


func push_input(pid: int, input: Dictionary) -> void:
	if players.has(pid):
		players[pid]["input"] = input
		players[pid]["yaw"] = float(input.get("yaw", players[pid]["yaw"]))


func push_action(pid: int, action: String, data: Dictionary) -> void:
	var s: Dictionary = players.get(pid, {})
	if s.is_empty() or not s["alive"]:
		return
	match action:
		"swing":
			_melee(s)
		"shoot":
			_shoot(s, data.get("dir", Vector3.FORWARD))
		"reload":
			var key: String = Config.WEAPON_ORDER[s["sel"]]
			if key != "sword":
				s["ammo"][key] = Config.WEAPONS[key].mag
		"build":
			_build_wall(s)
		"interact":
			var best_cid := 0
			var best := 4.0
			for cid in chests:
				if chests[cid]["opened"]:
					continue
				var dist: float = chests[cid]["pos"].distance_to(s["pos"])
				if dist < best:
					best = dist
					best_cid = cid
			if best_cid != 0:
				_loot(s, best_cid)
		"select":
			s["sel"] = clampi(int(data.get("index", 0)), 0, 6)


func inp(input: Dictionary) -> void:
	if mode == Config.MODE_CLIENT:
		send_input.rpc_id(1, input)
	else:
		push_input(local_id, input)


func act(action: String, data: Dictionary = {}) -> void:
	if mode == Config.MODE_CLIENT:
		send_action.rpc_id(1, action, data)
	else:
		push_action(local_id, action, data)


@rpc("any_peer", "call_remote", "reliable")
func send_input(input: Dictionary) -> void:
	push_input(multiplayer.get_remote_sender_id(), input)


@rpc("any_peer", "call_remote", "reliable")
func send_action(action: String, data: Dictionary) -> void:
	push_action(multiplayer.get_remote_sender_id(), action, data)


func _pack(s: Dictionary) -> Array:
	var key: String = Config.WEAPON_ORDER[s["sel"]]
	return [
		s["id"], s["pos"].x, s["pos"].y, s["pos"].z, s["yaw"],
		s["hp"], s["armor"], int(s["alive"]), s["sel"], s["ammo"].get(key, 0),
		s["drop"], s["kills"], s["name"], s["buffs"].duplicate(true),
		s["own"].duplicate(), s["chute"],
	]


func _broadcast() -> void:
	var pa := []
	for id in players:
		pa.append(_pack(players[id]))
	for id in bots:
		pa.append(_pack(bots[id]))
	var ca := []
	for cid in chests:
		var c: Dictionary = chests[cid]
		ca.append([cid, c["pos"].x, c["pos"].y, c["pos"].z, int(c["opened"])])
	var wa := []
	for wid in walls:
		var w: Dictionary = walls[wid]
		wa.append([wid, w["pos"].x, w["pos"].y, w["pos"].z, w["yaw"], w["hp"]])
	var ev := events.duplicate(true)
	events.clear()
	var s := {
		"tick": tick_count,
		"p": pa,
		"c": ca,
		"w": wa,
		"z": [zone.cx, zone.cz, zone.radius, zone.phase, zone.timer],
		"e": ev,
	}
	if mode == Config.MODE_LOCAL:
		receive_snapshot(s)
	else:
		receive_snapshot.rpc(s)


@rpc("authority", "call_remote", "reliable")
func receive_snapshot(s: Dictionary) -> void:
	snapshot = s
	client_states.clear()
	for p in s["p"]:
		client_states[int(p[0])] = {
			"id": int(p[0]),
			"pos": Vector3(p[1], p[2], p[3]),
			"yaw": float(p[4]),
			"hp": float(p[5]),
			"armor": float(p[6]),
			"alive": bool(p[7]),
			"sel": int(p[8]),
			"ammo": int(p[9]),
			"drop": int(p[10]),
			"kills": int(p[11]),
			"name": p[12],
			"buffs": p[13],
			"own": p[14],
			"chute": bool(p[15]),
		}
	client_chests.clear()
	for c in s["c"]:
		client_chests[int(c[0])] = {"pos": Vector3(c[1], c[2], c[3]), "opened": bool(c[4])}
	client_walls.clear()
	for w in s["w"]:
		client_walls[int(w[0])] = {"pos": Vector3(w[1], w[2], w[3]), "yaw": float(w[4]), "hp": float(w[5])}
	var z: Array = s["z"]
	client_zone = {"cx": z[0], "cz": z[1], "radius": z[2], "phase": z[3], "timer": z[4]}
	for ev in s["e"]:
		game_event.emit(ev)
