extends Area2D
## Power Node checkpoint: press E to rest, restore health to 100%, and save progress.

var _player_near := false
var _prompt: Label
var _light: PointLight2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_entered)
	body_exited.connect(_on_exited)

	# Visual shrine sprite
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/area1/power_node_shrine.png")
	spr.position = Vector2(0, -58)
	add_child(spr)

	_light = PointLight2D.new()
	_light.position = Vector2(0, -56)
	_light.color = Color(0.55, 0.88, 1.0, 1.0)
	_light.energy = 1.1
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	_light.texture = tex
	_light.texture_scale = 2.4
	add_child(_light)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(76, 90)
	col.shape = rect
	col.position = Vector2(0, -45)
	add_child(col)

	_prompt = Label.new()
	_prompt.text = "[E] REST AT POWER NODE"
	_prompt.position = Vector2(-95, -108)
	_prompt.custom_minimum_size = Vector2(190, 24)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.visible = false
	add_child(_prompt)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		_rest()


func _rest() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("heal"):
		player.heal(player.max_health)
	_prompt.text = "SYSTEMS RESTORED"
	if _light:
		_light.energy = 2.4
		create_tween().tween_property(_light, "energy", 1.1, 0.9)


func _on_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		_prompt.text = "[E] REST AT POWER NODE"
		_prompt.visible = true


func _on_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		_prompt.visible = false
