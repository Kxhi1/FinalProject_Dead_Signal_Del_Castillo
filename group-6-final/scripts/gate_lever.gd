extends Area2D
## Gate Lever: press E to unlock a connected SectionExit gate (shortcut / progression lock).

@export var target_gate_path: NodePath

var _pulled := false
var _player_near := false
var _prompt: Label
var _arm: Polygon2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = true
			_prompt.visible = not _pulled
	)
	body_exited.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near = false
			_prompt.visible = false
	)

	var base := Polygon2D.new()
	base.color = Color(0.22, 0.2, 0.24, 1)
	base.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(-10, -18), Vector2(10, -18), Vector2(14, 0)])
	add_child(base)

	_arm = Polygon2D.new()
	_arm.position = Vector2(0, -16)
	_arm.rotation = -0.45
	_arm.color = Color(0.75, 0.45, 0.3, 1)
	_arm.polygon = PackedVector2Array([Vector2(-3, 0), Vector2(-3, -34), Vector2(3, -34), Vector2(3, 0)])
	add_child(_arm)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(70, 70)
	col.shape = rect
	col.position = Vector2(0, -35)
	add_child(col)

	_prompt = Label.new()
	_prompt.text = "[E] PULL GATE LEVER"
	_prompt.position = Vector2(-90, -82)
	_prompt.custom_minimum_size = Vector2(180, 22)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.visible = false
	add_child(_prompt)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or _pulled:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		_pulled = true
		_prompt.visible = false
		AudioManager.play_sfx("lever")
		create_tween().tween_property(_arm, "rotation", 0.45, 0.25)
		if not target_gate_path.is_empty():
			var gate := get_node_or_null(target_gate_path)
			if gate and gate.has_method("set_locked"):
				gate.set_locked(false)
