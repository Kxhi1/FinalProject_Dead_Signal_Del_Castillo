extends CanvasLayer
## In-game Pause Menu ([Esc]) with Controls Reference, Memory Fragment Log, and Save & Quit.

var _panel: ColorRect
var _log_panel: PanelContainer
var _log_list: VBoxContainer
var _showing_log := false


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	if k.physical_keycode == KEY_ESCAPE:
		# Don't intercept Esc while HackMinigame or DevCheatConsole is open.
		if get_tree().get_nodes_in_group("hack_minigame_active").size() > 0:
			return
		get_viewport().set_input_as_handled()
		_toggle()


func _toggle() -> void:
	var next_paused := not get_tree().paused
	get_tree().paused = next_paused
	_panel.visible = next_paused
	_showing_log = false
	_log_panel.visible = false
	if next_paused:
		AudioManager.play_sfx("ui_click")
		_refresh_log()


func _build_ui() -> void:
	_panel = ColorRect.new()
	_panel.color = Color(0.02, 0.03, 0.05, 0.82)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 36)
	center.add_child(hbox)

	# Left card: Pause Actions + Controls Reference
	var left_box := PanelContainer.new()
	left_box.custom_minimum_size = Vector2(440, 0)
	hbox.add_child(left_box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	left_box.add_child(vbox)

	var title := Label.new()
	title.text = "SYSTEM PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	vbox.add_child(title)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME  [ESC]"
	resume_btn.pressed.connect(func() -> void: _toggle())
	vbox.add_child(resume_btn)

	var log_btn := Button.new()
	log_btn.text = "MEMORY FRAGMENT LOG"
	log_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_showing_log = not _showing_log
		_log_panel.visible = _showing_log
	)
	vbox.add_child(log_btn)

	var skill_btn := Button.new()
	skill_btn.text = "SKILL TREE UPGRADES  [TAB]"
	skill_btn.pressed.connect(func() -> void:
		_toggle()
		var hud := get_parent()
		if hud:
			var st := hud.get_node_or_null("SkillTreeUI")
			if st and st.has_method("open_tree"):
				st.open_tree()
	)
	vbox.add_child(skill_btn)

	var menu_btn := Button.new()
	menu_btn.text = "SAVE & RETURN TO MENU"
	menu_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		GameState.save_progress()
		GameState.tracking_time = false
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
	)
	vbox.add_child(menu_btn)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var ctrl_title := Label.new()
	ctrl_title.text = "CONTROLS"
	ctrl_title.add_theme_font_size_override("font_size", 16)
	ctrl_title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	vbox.add_child(ctrl_title)

	var ctrl_body := Label.new()
	ctrl_body.text = "A / D or Arrows : Move\nSpace           : Jump\nW + Space       : Drop Through Platform\nW / S + Space   : Wall Climb / Wall Jump\nJ / Left Click  : Light Attack (3-Hit Combo)\nK / Right Click : Heavy Attack\nLeft Shift      : Dash (Invulnerable)\nR               : Use Repair Kit\nE               : Interact / Console / Lever / Shop\nQ               : Hack Relay Terminal"
	ctrl_body.add_theme_font_size_override("font_size", 14)
	ctrl_body.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	vbox.add_child(ctrl_body)

	var opt_sep := HSeparator.new()
	vbox.add_child(opt_sep)

	var opt_title := Label.new()
	opt_title.text = "OPTIONS"
	opt_title.add_theme_font_size_override("font_size", 16)
	opt_title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	vbox.add_child(opt_title)

	var shake_chk := CheckBox.new()
	shake_chk.text = "Screen Shake"
	shake_chk.button_pressed = GameState.screen_shake_enabled
	shake_chk.toggled.connect(func(on: bool) -> void: GameState.screen_shake_enabled = on)
	vbox.add_child(shake_chk)

	var fs_chk := CheckBox.new()
	fs_chk.text = "Fullscreen"
	fs_chk.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs_chk.toggled.connect(func(on: bool) -> void:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	)
	vbox.add_child(fs_chk)

	var vol_lbl := Label.new()
	vol_lbl.text = "Master Volume"
	vol_lbl.add_theme_font_size_override("font_size", 13)
	vbox.add_child(vol_lbl)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = GameState.master_volume
	vol_slider.value_changed.connect(func(val: float) -> void: GameState.master_volume = val)
	vbox.add_child(vol_slider)

	# Right card: Memory Fragment Log
	_log_panel = PanelContainer.new()
	_log_panel.custom_minimum_size = Vector2(480, 0)
	_log_panel.visible = false
	hbox.add_child(_log_panel)

	_log_list = VBoxContainer.new()
	_log_list.add_theme_constant_override("separation", 10)
	_log_panel.add_child(_log_list)


func _refresh_log() -> void:
	for c in _log_list.get_children():
		c.queue_free()
	var header := Label.new()
	header.text = "RECOVERED MEMORY FRAGMENTS (%d / %d)" % [GameState.collected_fragments.size(), GameState.FRAGMENT_LORE.size()]
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", Color(0.65, 0.9, 1.0))
	_log_list.add_child(header)

	for fid in GameState.FRAGMENT_LORE.keys():
		var entry: Dictionary = GameState.FRAGMENT_LORE[fid]
		var unlocked := GameState.has_fragment(fid)
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		if unlocked:
			lbl.text = "%s\n  %s" % [entry["title"], entry["text"]]
			lbl.add_theme_color_override("font_color", Color(0.9, 0.94, 0.98))
		else:
			lbl.text = "??? — UNDISCOVERED"
			lbl.add_theme_color_override("font_color", Color(0.45, 0.48, 0.55))
		_log_list.add_child(lbl)
