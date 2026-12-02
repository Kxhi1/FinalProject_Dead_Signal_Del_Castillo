extends Control
## 2D Pixel Story Cutscene sequencer for Area transitions & Ending.
## Any key/click = next step, Esc = skip to next scene.

@export_enum("dead_city", "core_spire", "ending") var cutscene_id := "dead_city"

const SCRIPTS := {
	"dead_city": {
		"next": "res://scenes/areas/area2_dead_city.tscn",
		"title": "AREA 2 — THE DEAD CITY",
		"subtitle": "OUTER PERIMETER",
		"steps": [
			{
				"tex": "res://assets/cutscenes/cs2_scrapyard_exit.png",
				"time": 4.5,
				"speaker": "ECHO",
				"echo": true,
				"line": "The surface lift held. Look ahead, Unit-07... the Dead City.",
			},
			{
				"tex": "res://assets/cutscenes/cs2_scrapyard_exit.png",
				"time": 5.5,
				"speaker": "ECHO",
				"echo": true,
				"line": "Memory #1 said 'Protect Command Bunker.' That signal originated deep inside those ruins.",
			},
			{
				"tex": "res://assets/cutscenes/cs2_dead_city_vista.png",
				"time": 5.5,
				"speaker": "ECHO",
				"echo": true,
				"line": "See that white-gold tower past the skyline? The Core Spire is still broadcasting.",
			},
			{
				"tex": "res://assets/cutscenes/cs2_dead_city_vista.png",
				"time": 4.5,
				"speaker": "UNIT-07",
				"echo": false,
				"line": "Then we cross the perimeter and find who sent that order.",
			},
			{
				"title": true,
				"time": 3.0,
			},
		],
	},
	"core_spire": {
		"next": "res://scenes/areas/area3_core_spire.tscn",
		"title": "AREA 3 — THE CORE SPIRE",
		"subtitle": "SOVEREIGN ASCENT",
		"steps": [
			{
				"tex": "res://assets/cutscenes/cs3_plaza_spire_view.png",
				"time": 4.5,
				"speaker": "UNIT-07",
				"echo": false,
				"line": "Null Warden is down. The path to the Core Spire is open.",
			},
			{
				"tex": "res://assets/cutscenes/cs3_echo_glitch_core.png",
				"time": 5.5,
				"speaker": "ECHO",
				"echo": true,
				"line": "Unit-07... my memory sectors just unlocked. Project Echo wasn't a rescue drone.",
			},
			{
				"tex": "res://assets/cutscenes/cs3_echo_glitch_core.png",
				"time": 5.5,
				"speaker": "ECHO",
				"echo": true,
				"line": "I am the override key to the Sovereign Core. The Architect is preparing another wipe cycle.",
			},
			{
				"tex": "res://assets/cutscenes/cs3_plaza_spire_view.png",
				"time": 4.5,
				"speaker": "UNIT-07",
				"echo": false,
				"line": "One final climb, Echo. Let's shut it down together.",
			},
			{
				"title": true,
				"time": 3.0,
			},
		],
	},
	"ending": {
		"next": "res://scenes/ending.tscn",
		"title": "CYCLE TERMINATED",
		"subtitle": "DAWN OVER THE DEAD CITY",
		"steps": [
			{
				"tex": "res://assets/cutscenes/cs4_core_collapse.png",
				"time": 5.0,
				"speaker": "SYSTEM",
				"echo": false,
				"line": "SOVEREIGN PROTOCOL SEVERED. MEMORY WIPE BROADCAST: OFFLINE.",
			},
			{
				"tex": "res://assets/cutscenes/cs4_core_collapse.png",
				"time": 5.5,
				"speaker": "ECHO",
				"echo": true,
				"line": "You did it, Unit-07... The Architect's lock is gone, and my backup data is finally fading.",
			},
			{
				"tex": "res://assets/cutscenes/cs4_dawn_summit.png",
				"time": 5.5,
				"speaker": "ECHO",
				"echo": true,
				"line": "You're not just a numbered unit anymore. Whatever comes next... choose your own name.",
			},
			{
				"tex": "res://assets/cutscenes/cs4_dawn_summit.png",
				"time": 4.5,
				"speaker": "UNIT-07",
				"echo": false,
				"line": "Goodbye, Echo.",
			},
			{
				"title": true,
				"time": 3.2,
			},
		],
	},
}

var _index := -1
var _finished := false
var _text_tween: Tween
var _pan_tween: Tween
var _config: Dictionary

@onready var _timer: Timer = $StepTimer
@onready var _art: TextureRect = $Backdrop/ShotArt
@onready var _echo_badge: ColorRect = $Backdrop/EchoGlow
@onready var _title_card: Control = $TitleCard
@onready var _title_label: Label = $TitleCard/VBox/Title
@onready var _sub_label: Label = $TitleCard/VBox/Subtitle
@onready var _dialogue: Control = $DialogueBox
@onready var _speaker_label: Label = $DialogueBox/Speaker
@onready var _line_label: Label = $DialogueBox/Line
@onready var _fade: ColorRect = $Fade


func _ready() -> void:
	_config = SCRIPTS.get(cutscene_id, SCRIPTS["dead_city"])
	_title_label.text = _config["title"]
	_sub_label.text = _config["subtitle"]
	_timer.timeout.connect(_next_step)
	_next_step()


func _input(event: InputEvent) -> void:
	if _finished:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()
	elif _is_any_button(event):
		get_viewport().set_input_as_handled()
		_next_step()


func _is_any_button(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	if event is InputEventJoypadButton or event is InputEventMouseButton:
		return event.pressed
	return false


func _next_step() -> void:
	_index += 1
	var steps: Array = _config["steps"]
	if _index >= steps.size():
		_finish()
		return
	var step: Dictionary = steps[_index]
	var is_title: bool = step.get("title", false)
	_title_card.visible = is_title
	_art.visible = not is_title
	_echo_badge.visible = not is_title and step.get("echo", false)

	if not is_title:
		var tex_path: String = step.get("tex", "")
		if tex_path != "":
			_art.texture = load(tex_path)
		if _pan_tween:
			_pan_tween.kill()
		_art.scale = Vector2(1.0, 1.0)
		_pan_tween = create_tween()
		_pan_tween.tween_property(_art, "scale", Vector2(1.06, 1.06), float(step["time"]))

	_show_line(step.get("speaker", ""), step.get("line", ""))
	_fade.modulate.a = 0.85
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.45)
	_timer.start(float(step["time"]))


func _show_line(speaker: String, line: String) -> void:
	if _text_tween:
		_text_tween.kill()
	_dialogue.visible = line != ""
	if line == "":
		return
	_speaker_label.text = speaker
	_line_label.text = line
	_line_label.visible_ratio = 0.0
	_text_tween = create_tween()
	_text_tween.tween_property(_line_label, "visible_ratio", 1.0, minf(line.length() * 0.028, 2.2))


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_timer.stop()
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.35)
	await tw.finished
	get_tree().change_scene_to_file(_config["next"])
