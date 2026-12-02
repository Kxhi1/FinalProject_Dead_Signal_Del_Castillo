extends StaticBody2D
## Practice training dummy for Section 2 tutorial combos.
## Sits on collision_layer = 4 so player melee hit checks connect, wobbles on impact, and spawns sparks.

signal hit_received(heavy: bool)

var _sprite: Sprite2D
var _wobble_tween: Tween
var _flash_tween: Tween
var _combo_hits := 0
var _combo_reset_timer := 0.0
var _combo_label: Label


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	add_to_group("training_dummy")

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44, 120)
	col.shape = rect
	col.position = Vector2(0, -60)
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/area1/training_dummy.png")
	_sprite.centered = true
	_sprite.offset = Vector2(0, -67)
	add_child(_sprite)

	_combo_label = Label.new()
	_combo_label.position = Vector2(-40, -162)
	_combo_label.custom_minimum_size = Vector2(80, 24)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.add_theme_font_size_override("font_size", 16)
	_combo_label.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_combo_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_combo_label.add_theme_constant_override("outline_size", 4)
	_combo_label.visible = false
	add_child(_combo_label)


func _process(delta: float) -> void:
	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_hits = 0
			_combo_label.visible = false


func take_hit(damage: float, from_x: float, heavy := false) -> void:
	var dir := signf(global_position.x - from_x)
	if dir == 0.0:
		dir = 1.0

	_combo_hits += 1
	_combo_reset_timer = 1.8
	_combo_label.text = "%d HIT%s (%d)" % [_combo_hits, "S" if _combo_hits > 1 else "", int(damage)]
	_combo_label.visible = true

	if _flash_tween:
		_flash_tween.kill()
	_sprite.modulate = Color(2.4, 2.2, 2.0) if heavy else Color(1.8, 1.8, 1.8)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_sprite, "modulate", Color(1, 1, 1), 0.14)

	if _wobble_tween:
		_wobble_tween.kill()
	var tilt := dir * (0.24 if heavy else 0.13)
	_wobble_tween = create_tween()
	_wobble_tween.tween_property(_sprite, "rotation", tilt, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_wobble_tween.tween_property(_sprite, "rotation", -tilt * 0.45, 0.12).set_trans(Tween.TRANS_SINE)
	_wobble_tween.tween_property(_sprite, "rotation", 0.0, 0.18).set_trans(Tween.TRANS_SINE)

	_spawn_sparks(dir, heavy)
	hit_received.emit(heavy)


func _spawn_sparks(dir: float, heavy: bool) -> void:
	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(0, -76)
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 14 if heavy else 8
	sparks.lifetime = 0.35
	sparks.direction = Vector2(dir, -0.45).normalized()
	sparks.spread = 50.0
	sparks.gravity = Vector2(0, 420)
	sparks.initial_velocity_min = 90.0
	sparks.initial_velocity_max = 210.0 if heavy else 150.0
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.0
	sparks.color = Color(1.0, 0.72, 0.45, 1.0) if heavy else Color(0.8, 0.92, 1.0, 1.0)
	add_child(sparks)
	sparks.emitting = true
	get_tree().create_timer(0.45).timeout.connect(sparks.queue_free)
