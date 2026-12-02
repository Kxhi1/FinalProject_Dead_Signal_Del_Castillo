extends AnimatableBody2D
## Industrial freight elevator platform that carries the player smoothly between bottom_y and top_y.
## The player must press W to ride up from the bottom (or S/W to ride down from the top).
## Does NOT trigger automatically.

@export var bottom_y := 540.0
@export var top_y := 228.0
@export var travel_speed := 150.0

var _at_top := false
var _moving := false
var _player_on := false
var _player_body: Node2D = null
var _prompt_label: Label


func _ready() -> void:
	sync_to_physics = true
	position.y = bottom_y

	var detector := get_node_or_null("RiderDetector") as Area2D
	if detector:
		detector.body_entered.connect(_on_rider_entered)
		detector.body_exited.connect(_on_rider_exited)

	_prompt_label = Label.new()
	_prompt_label.text = "[W] ELEVATOR UP"
	_prompt_label.position = Vector2(-70, -135)
	_prompt_label.custom_minimum_size = Vector2(140, 24)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 13)
	_prompt_label.add_theme_color_override("font_color", Color(0.8, 0.92, 1.0))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt_label.add_theme_constant_override("outline_size", 4)
	_prompt_label.visible = false
	add_child(_prompt_label)


func _physics_process(delta: float) -> void:
	if _moving:
		var target := top_y if _at_top else bottom_y
		position.y = move_toward(position.y, target, travel_speed * delta)
		if absf(position.y - target) < 0.5:
			position.y = target
			_moving = false
			_update_prompt()
	elif _player_on:
		if not _at_top:
			# At bottom: player must press W to go up
			if Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_UP):
				_trigger()
		else:
			# At top: player can press S (or W / Down) to go down
			if Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_W):
				_trigger()


func _trigger() -> void:
	if _moving:
		return
	_at_top = not _at_top
	_moving = true
	_prompt_label.visible = false
	AudioManager.play_sfx("lever")


func _update_prompt() -> void:
	if not _player_on or _moving:
		_prompt_label.visible = false
		return
	if not _at_top:
		_prompt_label.text = "[W] ELEVATOR UP"
	else:
		_prompt_label.text = "[S] ELEVATOR DOWN"
	_prompt_label.visible = true


func _on_rider_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_on = true
		_player_body = body
		if "on_elevator" in body:
			body.on_elevator = true
		_update_prompt()


func _on_rider_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_on = false
		if "on_elevator" in body:
			body.on_elevator = false
		_player_body = null
		_prompt_label.visible = false
