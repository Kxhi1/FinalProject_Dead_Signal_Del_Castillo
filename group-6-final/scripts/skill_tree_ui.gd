extends CanvasLayer
## Skill Tree Upgrades overlay ([Tab] or via Pause Menu).
## Spends collected Memory Fragments on 3 branches (Combat, Chassis, Mobility).

var player: CharacterBody2D

var _root: ColorRect
var _points_label: Label
var _nodes_box: HBoxContainer


func setup(p: CharacterBody2D) -> void:
	player = p
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	if k.physical_keycode == KEY_TAB:
		if get_tree().get_nodes_in_group("hack_minigame_active").size() > 0:
			return
		get_viewport().set_input_as_handled()
		toggle()


func toggle() -> void:
	var show_now := not _root.visible
	_root.visible = show_now
	get_tree().paused = show_now
	if show_now:
		AudioManager.play_sfx("ui_click")
		_refresh()


func open_tree() -> void:
	_root.visible = true
	get_tree().paused = true
	AudioManager.play_sfx("ui_click")
	_refresh()


func _build_ui() -> void:
	_root = ColorRect.new()
	_root.color = Color(0.02, 0.03, 0.05, 0.88)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(880, 480)
	center.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 18)
	panel.add_child(outer)

	var header := Label.new()
	header.text = "UNIT-07 CORE UPGRADES — SKILL TREE"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	outer.add_child(header)

	_points_label = Label.new()
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_points_label.add_theme_font_size_override("font_size", 16)
	_points_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	outer.add_child(_points_label)

	_nodes_box = HBoxContainer.new()
	_nodes_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_nodes_box.add_theme_constant_override("separation", 24)
	outer.add_child(_nodes_box)

	var close_btn := Button.new()
	close_btn.text = "CLOSE  [TAB]"
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void: toggle())
	outer.add_child(close_btn)


func _refresh() -> void:
	_points_label.text = "AVAILABLE MEMORY FRAGMENTS: %d   (COLLECTED: %d / %d)" % [
		GameState.available_skill_points(),
		GameState.collected_fragments.size(),
		GameState.FRAGMENT_LORE.size(),
	]
	for c in _nodes_box.get_children():
		c.queue_free()

	var branches := [
		{"name": "COMBAT", "color": Color(1.0, 0.55, 0.5), "ids": ["blade_edge", "heavy_mastery"]},
		{"name": "CHASSIS", "color": Color(0.55, 0.95, 0.7), "ids": ["core_plating", "nano_repair"]},
		{"name": "MOBILITY", "color": Color(0.55, 0.88, 1.0), "ids": ["servo_boost", "phase_dash"]},
	]
	for br in branches:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(250, 0)
		col.add_theme_constant_override("separation", 12)
		_nodes_box.add_child(col)

		var blabel := Label.new()
		blabel.text = "%s BRANCH" % br["name"]
		blabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		blabel.add_theme_font_size_override("font_size", 17)
		blabel.add_theme_color_override("font_color", br["color"])
		col.add_child(blabel)

		var ids: Array = br["ids"]
		for idx in ids.size():
			var sid: String = ids[idx]
			var info: Dictionary = GameState.SKILL_TREE[sid]
			var card := PanelContainer.new()
			col.add_child(card)

			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 6)
			card.add_child(cv)

			var nlabel := Label.new()
			nlabel.text = "T%d: %s" % [int(info["tier"]), info["name"]]
			nlabel.add_theme_font_size_override("font_size", 15)
			cv.add_child(nlabel)

			var dlabel := Label.new()
			dlabel.text = info["desc"]
			dlabel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dlabel.add_theme_font_size_override("font_size", 13)
			dlabel.add_theme_color_override("font_color", Color(0.78, 0.82, 0.88))
			cv.add_child(dlabel)

			var btn := Button.new()
			if GameState.has_skill(sid):
				btn.text = "UNLOCKED"
				btn.disabled = true
				nlabel.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
			elif GameState.can_unlock_skill(sid):
				btn.text = "UNLOCK (1 FRAGMENT)"
				nlabel.add_theme_color_override("font_color", Color(0.65, 1.0, 0.75))
				btn.pressed.connect(func() -> void:
					if GameState.unlock_skill(sid, player):
						AudioManager.play_sfx("hack_ok")
						_refresh()
				)
			else:
				btn.text = "LOCKED (1 FRAGMENT)"
				btn.disabled = true
				nlabel.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64))
			cv.add_child(btn)

			if idx == 0:
				var arrow := Label.new()
				arrow.text = "▼"
				arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				arrow.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72))
				col.add_child(arrow)
