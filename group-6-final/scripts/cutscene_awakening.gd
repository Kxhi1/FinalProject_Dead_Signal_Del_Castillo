extends Control
## Cut Scene #1 "Awakening" (GDD storyboard).
## Sequences high-resolution pixel art matte paintings matching Area 2/3 story cutscenes.
## Any button = next step, Esc / B = skip the whole cutscene.

const NEXT_SCENE := "res://scenes/areas/area1_scrapyard.tscn"

const TEX_WIDE := preload("res://assets/cutscenes/cs1_awakening_wide.png")
const TEX_CLOSE := preload("res://assets/cutscenes/cs1_visor_closeup.png")
const TEX_STAND := preload("res://assets/cutscenes/cs1_unit_standing.png")

const STEPS := [
	{
		"shot": "visor",
		"time": 3.0,
		"speaker": "",
		"line": "",
	},
	{
		"shot": "wide",
		"time": 3.2,
		"speaker": "",
		"line": "",
	},
	{
		"shot": "wide",
		"time": 4.5,
		"speaker": "ECHO",
		"echo": true,
		"line": "Hello? Can you hear me? Good. Please don't be afraid.",
	},
	{
		"shot": "close",
		"time": 5.5,
		"speaker": "ECHO",
		"echo": true,
		"line": "I don't know your name. I don't think you do either. Let's just call you Unit for now.",
	},
	{
		"shot": "stand",
		"time": 5.0,
		"speaker": "ECHO",
		"echo": true,
		"line": "There's a place nearby that might help you remember. Follow my lead.",
	},
	{
		"shot": "title",
		"time": 3.5,
		"speaker": "",
		"line": "",
	},
]

var index := -1
var finished := false
var text_tween: Tween
var pan_tween: Tween
var flicker_tween: Tween

@onready var timer: Timer = $StepTimer
@onready var art: TextureRect = $Backdrop/ShotArt
@onready var echo_glow: ColorRect = $Backdrop/EchoGlow
@onready var visor_overlay: Control = $VisorOverlay
@onready var slit: ColorRect = $VisorOverlay/Slit
@onready var slit_glow: ColorRect = $VisorOverlay/SlitGlow
@onready var title_card: Control = $TitleCard
@onready var dialogue: Control = $DialogueBox
@onready var speaker_label: Label = $DialogueBox/Speaker
@onready var line_label: Label = $DialogueBox/Line
@onready var fade: ColorRect = $Fade


func _ready() -> void:
	timer.timeout.connect(_next_step)
	_next_step()


func _input(event: InputEvent) -> void:
	if finished:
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
	index += 1
	if index >= STEPS.size():
		_finish()
		return

	var step: Dictionary = STEPS[index]
	var shot: String = step["shot"]

	_show_shot(shot, float(step["time"]))
	_show_line(step.get("speaker", ""), step.get("line", ""))

	# Subtle ambient fade-in per step transition
	if shot != "visor":
		fade.modulate.a = 0.85
		create_tween().tween_property(fade, "modulate:a", 0.0, 0.45)

	timer.start(float(step["time"]))


func _show_shot(shot: String, duration: float) -> void:
	if pan_tween:
		pan_tween.kill()

	echo_glow.visible = (shot != "visor" and shot != "title")

	match shot:
		"visor":
			visor_overlay.visible = true
			art.visible = false
			title_card.visible = false
			_flicker_visor()

		"wide":
			visor_overlay.visible = false
			title_card.visible = false
			art.visible = true
			if art.texture != TEX_WIDE:
				art.texture = TEX_WIDE
				art.scale = Vector2(1.0, 1.0)
			pan_tween = create_tween()
			pan_tween.tween_property(art, "scale", Vector2(1.05, 1.05), duration)

		"close":
			visor_overlay.visible = false
			title_card.visible = false
			art.visible = true
			art.texture = TEX_CLOSE
			art.scale = Vector2(1.0, 1.0)
			pan_tween = create_tween()
			pan_tween.tween_property(art, "scale", Vector2(1.06, 1.06), duration)

		"stand":
			visor_overlay.visible = false
			title_card.visible = false
			art.visible = true
			art.texture = TEX_STAND
			art.scale = Vector2(1.0, 1.0)
			pan_tween = create_tween()
			pan_tween.tween_property(art, "scale", Vector2(1.05, 1.05), duration)

		"title":
			visor_overlay.visible = false
			art.visible = true
			art.texture = TEX_STAND
			title_card.visible = true
			dialogue.visible = false
			pan_tween = create_tween()
			pan_tween.tween_property(art, "scale", Vector2(1.08, 1.08), duration)


func _show_line(speaker: String, line: String) -> void:
	if text_tween:
		text_tween.kill()
	dialogue.visible = line != ""
	if line == "":
		return
	speaker_label.text = speaker
	line_label.text = line
	line_label.visible_ratio = 0.0
	text_tween = create_tween()
	text_tween.tween_property(line_label, "visible_ratio", 1.0, minf(line.length() * 0.028, 2.2))


func _flicker_visor() -> void:
	if flicker_tween:
		flicker_tween.kill()
	slit.modulate.a = 0.0
	slit_glow.modulate.a = 0.0
	flicker_tween = create_tween()
	# Initial dead silence, then first pulse
	flicker_tween.tween_interval(0.4)
	flicker_tween.tween_property(slit, "modulate:a", 0.6, 0.08)
	flicker_tween.parallel().tween_property(slit_glow, "modulate:a", 0.4, 0.08)
	flicker_tween.tween_property(slit, "modulate:a", 0.0, 0.06)
	flicker_tween.parallel().tween_property(slit_glow, "modulate:a", 0.0, 0.06)
	flicker_tween.tween_interval(0.2)
	# Second double-flicker
	flicker_tween.tween_property(slit, "modulate:a", 0.9, 0.1)
	flicker_tween.parallel().tween_property(slit_glow, "modulate:a", 0.7, 0.1)
	flicker_tween.tween_property(slit, "modulate:a", 0.2, 0.08)
	flicker_tween.parallel().tween_property(slit_glow, "modulate:a", 0.15, 0.08)
	# Final lock-on glow
	flicker_tween.tween_property(slit, "modulate:a", 1.0, 0.25)
	flicker_tween.parallel().tween_property(slit_glow, "modulate:a", 1.0, 0.25)


func _finish() -> void:
	if finished:
		return
	finished = true
	timer.stop()
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.35)
	await tw.finished
	get_tree().change_scene_to_file(NEXT_SCENE)
