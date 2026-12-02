extends Area2D
## Security Relay Terminal: hold/press Q to launch Hack Mode and unlock the target gate/door.

signal hacked

@export var target_gate_path: NodePath

var _hacked := false
var _player_near := false
var _prompt: Label
var _gate: Node


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = true
			_refresh()
	)
	body_exited.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = false
			_prompt.visible = false
	)
	if not target_gate_path.is_empty():
		_gate = get_node_or_null(target_gate_path)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(90, 100)
	col.shape = rect
	col.position = Vector2(0, -50)
	add_child(col)

	var spr := Sprite2D.new()
	spr.texture = load("res://assets/area1/memory_console.png")
	spr.modulate = Color(1.0, 0.65, 0.45, 1.0)
	spr.position = Vector2(0, -48)
	add_child(spr)

	_prompt = Label.new()
	_prompt.position = Vector2(-110, -112)
	_prompt.custom_minimum_size = Vector2(220, 24)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.72, 0.5))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.visible = false
	add_child(_prompt)


func _refresh() -> void:
	if not _player_near:
		return
	_prompt.text = "RELAY UNLOCKED" if _hacked else "[Q] HACK SECURITY RELAY"
	_prompt.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or _hacked:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q:
		_start_hack()


func _start_hack() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.controls_locked = true
	var mini := preload("res://scripts/hack_minigame.gd").new()
	get_tree().current_scene.add_child(mini)
	mini.completed.connect(func(ok: bool) -> void:
		if player:
			player.controls_locked = false
		if ok:
			_hacked = true
			if _gate and _gate.has_method("set_locked"):
				_gate.set_locked(false)
			_refresh()
			hacked.emit()
		else:
			if player and player.has_method("take_damage"):
				player.take_damage(10.0, global_position.x)
	)
