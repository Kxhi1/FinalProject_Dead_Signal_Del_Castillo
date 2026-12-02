extends Area2D
## Doubting Machine Merchant (GDD Section II & IV): sells Repair Kits & upgrades for Scrap.

var _player_near := false
var _player: CharacterBody2D
var _prompt: Label
var _shop_layer: CanvasLayer
var _scrap_lbl: Label


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = true
			_player = b as CharacterBody2D
			_prompt.visible = true
	)
	body_exited.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = false
			_prompt.visible = false
	)

	# Visual: cloaked doubting machine with pale-blue lantern
	var body := Polygon2D.new()
	body.color = Color(0.28, 0.30, 0.34, 1.0)
	body.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(-10, -48), Vector2(10, -48), Vector2(14, 0)])
	add_child(body)

	var mask := Polygon2D.new()
	mask.color = Color(0.84, 0.84, 0.80, 1.0)
	mask.polygon = PackedVector2Array([Vector2(-7, -58), Vector2(7, -58), Vector2(6, -44), Vector2(-6, -44)])
	add_child(mask)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(80, 80)
	col.shape = rect
	col.position = Vector2(0, -40)
	add_child(col)

	_prompt = Label.new()
	_prompt.text = "[E] TRADE WITH DOUBTER"
	_prompt.position = Vector2(-110, -88)
	_prompt.custom_minimum_size = Vector2(220, 22)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.visible = false
	add_child(_prompt)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		get_viewport().set_input_as_handled()
		_open_shop()


func _open_shop() -> void:
	AudioManager.play_sfx("ui_click")
	get_tree().paused = true
	_shop_layer = CanvasLayer.new()
	_shop_layer.layer = 97
	_shop_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_shop_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.86)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "DOUBTING MACHINE — FIELD CACHE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	vbox.add_child(title)

	var quote := Label.new()
	quote.text = "\"The Choir calls us broken. Take what you need, wanderer.\""
	quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quote.add_theme_font_size_override("font_size", 13)
	quote.add_theme_color_override("font_color", Color(0.72, 0.78, 0.85))
	vbox.add_child(quote)

	_scrap_lbl = Label.new()
	_scrap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scrap_lbl.add_theme_font_size_override("font_size", 15)
	_scrap_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.55))
	vbox.add_child(_scrap_lbl)

	var b1 := Button.new()
	b1.text = "BUY REPAIR KIT (+1 Kit) — 25 SCRAP"
	b1.pressed.connect(func() -> void:
		if GameState.scrap >= 25 and GameState.repair_kits < GameState.max_repair_kits:
			GameState.add_scrap(-25)
			GameState.repair_kits += 1
			AudioManager.play_sfx("pickup")
			_refresh_shop()
	)
	vbox.add_child(b1)

	var b2 := Button.new()
	b2.text = "FIELD RESTORE (Full HP) — 20 SCRAP"
	b2.pressed.connect(func() -> void:
		if GameState.scrap >= 20 and _player and _player.health < _player.max_health:
			GameState.add_scrap(-20)
			_player.health = _player.max_health
			AudioManager.play_sfx("heal")
			_refresh_shop()
	)
	vbox.add_child(b2)

	var b3 := Button.new()
	b3.text = "EXPAND KIT POUCH (+1 Max Kits) — 60 SCRAP"
	b3.pressed.connect(func() -> void:
		if GameState.scrap >= 60 and GameState.max_repair_kits < 8:
			GameState.add_scrap(-60)
			GameState.max_repair_kits += 1
			GameState.repair_kits += 1
			AudioManager.play_sfx("hack_ok")
			_refresh_shop()
	)
	vbox.add_child(b3)

	var close := Button.new()
	close.text = "LEAVE"
	close.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		get_tree().paused = false
		_shop_layer.queue_free()
	)
	vbox.add_child(close)
	_refresh_shop()


func _refresh_shop() -> void:
	_scrap_lbl.text = "SCRAP: %d   |   REPAIR KITS: %d / %d" % [GameState.scrap, GameState.repair_kits, GameState.max_repair_kits]
