extends Area2D
## Area 1 Memory Console: unlocks after Salvage Titan is defeated. Pressing E recovers Memory #1.

signal memory_recovered

var unlocked := false
var _recovered := false
var _player_near := false
var _prompt: Label


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = true
			_refresh_prompt()
	)
	body_exited.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = false
			_prompt.visible = false
	)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(84, 96)
	col.shape = rect
	col.position = Vector2(0, -48)
	add_child(col)

	_prompt = Label.new()
	_prompt.position = Vector2(-130, -108)
	_prompt.custom_minimum_size = Vector2(260, 26)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.visible = false
	add_child(_prompt)


func unlock() -> void:
	unlocked = true
	_refresh_prompt()


func _refresh_prompt() -> void:
	if not _player_near:
		return
	if _recovered:
		_prompt.text = "MEMORY #1 RECOVERED"
	elif unlocked:
		_prompt.text = "[E] ACCESS MEMORY CONSOLE"
	else:
		_prompt.text = "LOCKED — DEFEAT SALVAGE TITAN"
	_prompt.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or not unlocked or _recovered:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		_recovered = true
		_prompt.text = "UNIT-07: PROTECT COMMAND BUNKER"
		memory_recovered.emit()
