extends CanvasLayer
## Developer Cheat Console (for testing only).
## Press Ctrl + Space + Enter to open, then type "god" and press Enter.
## While God Mode is active:
##   - Invincible + all abilities & exits unlocked + tutorial locks cleared
##   - [V] toggles Free-Fly / Noclip movement
##   - [1]..[5] warps directly to Section 1..5

var area: Node
var player: CharacterBody2D
var hud: CanvasLayer

var _panel: PanelContainer
var _cmd_input: LineEdit
var _badge: Label
var _open := false
var _prev_locked := false


func setup(a: Node, p: CharacterBody2D, h: CanvasLayer) -> void:
	area = a
	player = p
	hud = h
	layer = 90

	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.position = Vector2(24, 72)
	_panel.custom_minimum_size = Vector2(360, 44)
	add_child(_panel)

	var hbox := HBoxContainer.new()
	_panel.add_child(hbox)

	var prefix := Label.new()
	prefix.text = " DEV > "
	prefix.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	prefix.add_theme_font_size_override("font_size", 16)
	hbox.add_child(prefix)

	_cmd_input = LineEdit.new()
	_cmd_input.placeholder_text = "type 'god' + Enter..."
	_cmd_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmd_input.add_theme_font_size_override("font_size", 16)
	_cmd_input.text_submitted.connect(_on_command_submitted)
	hbox.add_child(_cmd_input)

	_badge = Label.new()
	_badge.visible = false
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_badge.offset_left = -480.0
	_badge.offset_top = 18.0
	_badge.offset_right = -24.0
	_badge.offset_bottom = 48.0
	_badge.add_theme_font_size_override("font_size", 14)
	_badge.add_theme_color_override("font_color", Color(0.55, 0.95, 0.7))
	_badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_badge.add_theme_constant_override("outline_size", 4)
	add_child(_badge)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey

	# Ctrl + Space + Enter opens/closes the dev cheat prompt
	if k.ctrl_pressed and Input.is_physical_key_pressed(KEY_SPACE) and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		if _open:
			_close()
		else:
			_open_console()
		return

	if _open:
		if k.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close()
		return

	# Active God Mode hotkeys
	if player and player.god_mode:
		if k.physical_keycode == KEY_V:
			player.fly_mode = not player.fly_mode
			player.velocity = Vector2.ZERO
			_refresh_badge()
		elif k.physical_keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
			var idx := k.physical_keycode - KEY_1 + 1
			var sec := "section_%d" % idx
			var entry := "start" if idx == 1 else "from_left"
			if area and area.has_method("go_to"):
				area.set_exits_locked(false)
				area._cooldown = 0.0
				area.go_to(sec, entry)


func _open_console() -> void:
	_open = true
	if player:
		_prev_locked = player.controls_locked
		player.controls_locked = true
	_panel.visible = true
	_cmd_input.text = ""
	_cmd_input.grab_focus()


func _close() -> void:
	_open = false
	_panel.visible = false
	if player and not player.god_mode:
		player.controls_locked = _prev_locked
	elif player:
		player.controls_locked = false


func _on_command_submitted(raw: String) -> void:
	var cmd := raw.strip_edges().to_lower()
	_close()
	match cmd:
		"a3", "area3":
			get_tree().change_scene_to_file("res://scenes/areas/area3_core_spire.tscn")
		"a2", "area2":
			get_tree().change_scene_to_file("res://scenes/areas/area2_dead_city.tscn")
		"a1", "area1":
			get_tree().change_scene_to_file("res://scenes/areas/area1_scrapyard.tscn")
		"god":
			_toggle_god_mode()
		"fly":
			if player:
				player.fly_mode = not player.fly_mode
				player.velocity = Vector2.ZERO
				_refresh_badge()
		"s1", "s2", "s3", "s4", "s5":
			var idx := int(cmd.substr(1, 1))
			if area and area.has_method("go_to"):
				area.set_exits_locked(false)
				area._cooldown = 0.0
				area.go_to("section_%d" % idx, "start" if idx == 1 else "from_left")


func _toggle_god_mode() -> void:
	if player == null:
		return
	player.god_mode = not player.god_mode
	if player.god_mode:
		player.controls_locked = false
		player.cutscene_pose = false
		player.set_weakened(false)
		player.health = player.max_health
		player.equip_weapon()
		player.heavy_unlocked = true
		player.dash_unlocked = true
		player.wall_climb_unlocked = true
		if hud and hud.has_method("reveal_all"):
			hud.reveal_all()
		if area and area.has_method("set_exits_locked"):
			area.set_exits_locked(false)
	else:
		player.fly_mode = false
	_refresh_badge()


func _refresh_badge() -> void:
	if player and player.god_mode:
		_badge.text = "DEV GOD MODE %s | [V] Fly  [1-5] Warp Section" % ("(FLY ON)" if player.fly_mode else "")
		_badge.visible = true
	else:
		_badge.visible = false
