# PROTOTYPE - NOT FOR PRODUCTION
# Question: Do menu, HUD, inventory and touch controls fit one screen without hiding the fight?
# Date: 2026-12-13
extends CanvasLayer

var menu: Control
var hud: Control
var inv: Control
var joystick := Vector2.ZERO
var look_delta := Vector2.ZERO
var selected_slot := -1
var btn := {"jump": false, "sprint": false, "fire": false, "swing": false, "build": false, "interact": false, "reload": false}

var hp_bar: ProgressBar
var armor_bar: ProgressBar
var info: Label
var buffs_label: Label
var feed: RichTextLabel
var feed_lines := []
var inv_slots := []


func _ready() -> void:
	add_to_group("ui")
	Net.game_event.connect(_on_event)
	_build_menu()


func _button(parent: Control, text: String, x: float, y: float, w: float, h: float, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String, x: float, y: float, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _build_menu() -> void:
	menu = Control.new()
	add_child(menu)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.09, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(bg)
	_label(menu, "MECH ROYALE", 400, 105, 76, Color(1.0, 0.85, 0.2))
	_label(menu, "меч вместо кирки • золотые сундуки • 20+ игроков", 400, 200, 24, Color(0.8, 0.9, 1.0))
	_button(menu, "Играть соло (22 бота)", 460, 270, 360, 66, func(): _solo())
	var ip := LineEdit.new()
	ip.text = "127.0.0.1"
	ip.position = Vector2(460, 360)
	ip.size = Vector2(210, 60)
	ip.add_theme_font_size_override("font_size", 24)
	menu.add_child(ip)
	_button(menu, "Подключиться", 690, 360, 240, 60, func(): _join(ip.text))
	_label(menu, "Сервер: godot --headless --path . --server", 380, 460, 20, Color(0.7, 0.8, 0.9))
	_label(menu, "WASD/стик • пробел/прыжок • F/меч • Q/стена • E/лут • R • 1-7", 300, 500, 20, Color(0.7, 0.8, 0.9))


func _solo() -> void:
	var m := get_tree().get_first_node_in_group("main")
	if m != null:
		m.call("start_local")


func _join(ip: String) -> void:
	var m := get_tree().get_first_node_in_group("main")
	if m != null:
		m.call("start_client", ip.strip_edges())


func show_hud() -> void:
	if hud != null:
		return
	menu.hide()
	if not OS.has_feature("mobile"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(hud)

	var look := preload("res://scripts/LookArea.gd").new()
	look.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(look)

	_label(hud, "HP", 28, 18, 20)
	hp_bar = ProgressBar.new()
	hp_bar.position = Vector2(28, 42)
	hp_bar.size = Vector2(320, 24)
	hp_bar.max_value = 100.0
	hp_bar.value = 100.0
	hp_bar.show_percentage = false
	hud.add_child(hp_bar)

	_label(hud, "БРОНЯ", 28, 72, 20)
	armor_bar = ProgressBar.new()
	armor_bar.position = Vector2(28, 96)
	armor_bar.size = Vector2(320, 24)
	armor_bar.max_value = 100.0
	armor_bar.value = 50.0
	armor_bar.show_percentage = false
	hud.add_child(armor_bar)

	info = _label(hud, "", 28, 132, 22)
	buffs_label = _label(hud, "", 28, 180, 20, Color(1.0, 0.85, 0.3))

	feed = RichTextLabel.new()
	feed.position = Vector2(950, 20)
	feed.size = Vector2(320, 220)
	feed.add_theme_font_size_override("normal_font_size", 18)
	feed.scroll_active = false
	hud.add_child(feed)

	_label(hud, "+", 632, 340, 40, Color(1.0, 1.0, 1.0, 0.7))

	_button(hud, "ИНВ", 28, 620, 90, 54, func(): _toggle_inv())

	var joy := preload("res://scripts/Joystick.gd").new()
	joy.position = Vector2(45, 470)
	joy.size = Vector2(180, 180)
	var knob := ColorRect.new()
	knob.name = "Knob"
	knob.color = Color(0.2, 0.85, 1.0, 0.75)
	knob.size = Vector2(52, 52)
	knob.position = Vector2(64, 64)
	joy.add_child(knob)
	hud.add_child(joy)

	_touch("fire", "ОГОНЬ", 1100, 300)
	_touch("swing", "МЕЧ", 990, 390)
	_touch("build", "СТЕНА", 1100, 480)
	_touch("interact", "ЛУТ", 990, 570)
	_touch("jump", "ПРЫГ", 860, 300)
	_touch("sprint", "БЕГ", 860, 390)
	_touch("reload", "ПЕРЕЗ", 860, 480)

	inv = Control.new()
	inv.visible = false
	inv.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(inv)
	var panel := ColorRect.new()
	panel.color = Color(0.02, 0.03, 0.08, 0.92)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	inv.add_child(panel)
	_label(inv, "ИНВЕНТАРЬ", 100, 70, 56, Color(1.0, 0.85, 0.2))
	for i in range(7):
		var idx := i
		var b := _button(inv, Config.WEAPONS[Config.WEAPON_ORDER[i]].label, 100, 160 + i * 70, 420, 58, func(): _select(idx))
		inv_slots.append(b)
	_label(inv, "Закрыть: Tab / I", 100, 660, 22)


func _touch(key: String, text: String, x: float, y: float) -> void:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x, y)
	b.size = Vector2(86, 86)
	b.add_theme_font_size_override("font_size", 20)
	b.button_down.connect(func(): btn[key] = true)
	b.button_up.connect(func(): btn[key] = false)
	hud.add_child(b)


func _select(idx: int) -> void:
	selected_slot = idx
	Net.act("select", {"index": idx})
	inv.visible = false


func _toggle_inv() -> void:
	if inv != null:
		inv.visible = not inv.visible


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_TAB or event.keycode == KEY_I:
			_toggle_inv()


func _on_event(ev: Dictionary) -> void:
	var line := ""
	match ev["t"]:
		"death":
			line = "UB: " + str(ev["name"])
		"loot":
			line = "LOOT: " + str(ev["gun"]) + " + " + str(ev["buff"])
		"zone":
			line = "ЗОНА СУЖАЕТСЯ // ФАЗА " + str(ev["phase"])
		"chute":
			line = "ПАРАШЮТ РАСКРЫТ"
	if line != "":
		feed_lines.append(line)
		if feed_lines.size() > 8:
			feed_lines.pop_front()
		feed.text = "\n".join(feed_lines)


func _process(_delta: float) -> void:
	if hud == null:
		return
	var s = Net.client_states.get(Net.local_id)
	if s == null:
		return
	hp_bar.value = s["hp"]
	armor_bar.value = s["armor"]
	var wlabel: String = Config.WEAPONS[Config.WEAPON_ORDER[s["sel"]]].label
	var alive := 0
	for id in Net.client_states:
		if Net.client_states[id]["alive"]:
			alive += 1
	var sec := int(maxf(0.0, Net.client_zone["timer"]))
	var drop_text: String = ["В САМОЛЁТЕ", "СВОБОДНОЕ ПАДЕНИЕ", "ПАРАШЮТ", "НА ЗЕМЛЕ"][s["drop"]]
	info.text = "%s  %d   |   Живых: %d   |   Зона: %dм   |   Фаза %d   |   %02d:%02d   |   %s" % [
		wlabel, s["ammo"], alive, int(Net.client_zone["radius"]), Net.client_zone["phase"], sec / 60, sec % 60, drop_text,
	]
	var btxt := ""
	for k in s["buffs"]:
		btxt += str(Config.BUFFS[k]["label"]) + " x" + str(s["buffs"][k]) + "   "
	buffs_label.text = btxt
	for i in range(inv_slots.size()):
		var owned: bool = s["own"][i]
		var wkey: String = Config.WEAPON_ORDER[i]
		inv_slots[i].text = Config.WEAPONS[wkey].label + (("  ✓" if owned else "  —"))
		if s["sel"] == i:
			inv_slots[i].text = "> " + inv_slots[i].text
