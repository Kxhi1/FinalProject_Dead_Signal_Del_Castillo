extends Node2D
## Level #5: The Shutdown Corridor (GDD Section III & IV).
## Unit-07 walks toward the Choir's core as skills fail one by one,
## leading to the final choice: Delete Memory of Echo -> Cutscene #3 -> Ending.

var _stage := 0
var _prompt: Label
var _echo_line: Label
var _fade: ColorRect
var _near_core := false
var _done := false

@onready var _player: CharacterBody2D = $Player


func _ready() -> void:
	GameState.tracking_time = true
	GameState.save_progress("area4", "corridor")
	AudioManager.play_music("corridor")
	_player.equip_weapon()
	_player.heavy_unlocked = true
	_player.dash_unlocked = true
	_player.wall_climb_unlocked = true
	GameState.apply_skills_to_player(_player)

	var hud := preload("res://scripts/hud.gd").new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(_player)
	hud.reveal_all()

	var cam: Camera2D = _player.get_node("Camera")
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 2800
	cam.limit_bottom = 900

	var ui := CanvasLayer.new()
	ui.layer = 25
	add_child(ui)

	_echo_line = Label.new()
	_echo_line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_echo_line.offset_top = -140.0
	_echo_line.offset_bottom = -86.0
	_echo_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_echo_line.add_theme_font_size_override("font_size", 20)
	_echo_line.add_theme_color_override("font_color", Color(0.65, 0.9, 1.0))
	_echo_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_echo_line.add_theme_constant_override("outline_size", 6)
	_echo_line.text = "SYSTEM WARNING: CORE INTERFERENCE DETECTED — SYSTEMS WILL FAIL"
	ui.add_child(_echo_line)

	_prompt = Label.new()
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -260.0
	_prompt.offset_right = 260.0
	_prompt.offset_top = -60.0
	_prompt.offset_bottom = 10.0
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.text = "[E] DELETE MEMORY OF ECHO — END THE CHOIR"
	_prompt.visible = false
	ui.add_child(_prompt)

	_fade = ColorRect.new()
	_fade.color = Color(1, 1, 1, 1)
	_fade.modulate.a = 0.0
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_fade)


func _process(_delta: float) -> void:
	if _done:
		return
	var px := _player.global_position.x
	if _stage == 0 and px > 650.0:
		_stage = 1
		_player.dash_unlocked = false
		AudioManager.play_sfx("hack_fail")
		_echo_line.text = "SYSTEM FAILURE: DASH MODULE OFFLINE  |  Echo: \"Keep walking, Unit-07...\""
	elif _stage == 1 and px > 1250.0:
		_stage = 2
		_player.heavy_unlocked = false
		AudioManager.play_sfx("hack_fail")
		_echo_line.text = "SYSTEM FAILURE: HEAVY ATTACK OFFLINE  |  Echo: \"Don't look back.\""
	elif _stage == 2 and px > 1850.0:
		_stage = 3
		_player.has_weapon = false
		_player.speed = 130.0
		AudioManager.play_sfx("hack_fail")
		_echo_line.text = "SYSTEM FAILURE: WEAPON SYSTEMS OFFLINE  |  The Choir: \"You will have nothing.\""
	_near_core = px > 2420.0
	_prompt.visible = _near_core


func _unhandled_input(event: InputEvent) -> void:
	if _done or not _near_core:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		_done = true
		_player.controls_locked = true
		AudioManager.play_sfx("pickup")
		var tw := create_tween()
		tw.tween_property(_fade, "modulate:a", 1.0, 1.0)
		await tw.finished
		get_tree().change_scene_to_file("res://scenes/cutscene_ending.tscn")
