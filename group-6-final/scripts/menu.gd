extends Control
## Menu flow: TITLE (press any button) -> MAIN (continue / new game / exit) -> SLOTS (continue or new game save select + delete).
## All visuals live in menu.tscn; this script only holds logic.

enum State { TITLE, MAIN, SLOTS }
enum SlotMode { NEW_GAME, CONTINUE }

const CUTSCENE_SCENE := "res://scenes/cutscene_awakening.tscn"
const SLOT_COUNT := 3
const SAVE_PATH := "user://save_slot_%d.json"

var state: State = State.TITLE
var slot_mode: SlotMode = SlotMode.NEW_GAME
var _pending_delete_slot := 0

@onready var title: Label = $Title
@onready var press_any: Label = $PressAny
@onready var main_menu: VBoxContainer = $MainMenu
@onready var continue_btn: Button = $MainMenu/Continue
@onready var new_game_btn: Button = $MainMenu/NewGame
@onready var exit_btn: Button = $MainMenu/Exit
@onready var save_select: Control = $SaveSelect
@onready var save_header: Label = $SaveSelect/Header
@onready var save_hint: Label = $SaveSelect/Hint
@onready var back_btn: Button = $SaveSelect/BackBtn
@onready var slots: VBoxContainer = $SaveSelect/Slots
@onready var confirm_delete: ColorRect = $SaveSelect/ConfirmDelete
@onready var confirm_msg: Label = $SaveSelect/ConfirmDelete/Panel/VBox/Message
@onready var confirm_yes: Button = $SaveSelect/ConfirmDelete/Panel/VBox/Buttons/ConfirmYes
@onready var confirm_no: Button = $SaveSelect/ConfirmDelete/Panel/VBox/Buttons/ConfirmNo


func _ready() -> void:
	continue_btn.pressed.connect(_on_continue_pressed)
	new_game_btn.pressed.connect(_on_new_game_pressed)
	exit_btn.pressed.connect(_on_exit_pressed)
	back_btn.pressed.connect(_on_back_pressed)
	confirm_yes.pressed.connect(_on_confirm_delete_yes)
	confirm_no.pressed.connect(_on_confirm_delete_no)
	for i in SLOT_COUNT:
		var row := slots.get_child(i)
		var slot_btn: Button = row.get_child(0)
		var del_btn: Button = row.get_child(1)
		slot_btn.pressed.connect(_on_slot_pressed.bind(i + 1))
		del_btn.pressed.connect(_on_delete_pressed.bind(i + 1))
	_start_blink()
	_set_state(State.TITLE)
	GameState.tracking_time = false
	AudioManager.play_music("menu")


func _unhandled_input(event: InputEvent) -> void:
	if state == State.TITLE and _is_any_button(event):
		get_viewport().set_input_as_handled()
		_set_state(State.MAIN)
	elif state == State.SLOTS and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if confirm_delete.visible:
			_close_delete_confirm()
		else:
			_set_state(State.MAIN)


func _is_any_button(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	if event is InputEventJoypadButton or event is InputEventMouseButton:
		return event.pressed
	return false


func _set_state(new_state: State) -> void:
	state = new_state
	title.visible = state != State.SLOTS
	press_any.visible = state == State.TITLE
	main_menu.visible = state == State.MAIN
	save_select.visible = state == State.SLOTS
	confirm_delete.visible = false
	_pending_delete_slot = 0
	match state:
		State.MAIN:
			continue_btn.disabled = _latest_save_slot() == 0
			var first: Button = new_game_btn if continue_btn.disabled else continue_btn
			first.grab_focus()
		State.SLOTS:
			_refresh_slots()
			_focus_first_available_slot()


func _focus_first_available_slot() -> void:
	for i in SLOT_COUNT:
		var btn: Button = slots.get_child(i).get_child(0)
		if not btn.disabled:
			btn.grab_focus()
			return
	back_btn.grab_focus()


func _start_blink() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(press_any, "modulate:a", 0.25, 0.9)
	tween.tween_property(press_any, "modulate:a", 1.0, 0.9)


# ---- buttons ----

func _on_continue_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	slot_mode = SlotMode.CONTINUE
	_set_state(State.SLOTS)


func _on_new_game_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	slot_mode = SlotMode.NEW_GAME
	_set_state(State.SLOTS)


func _on_back_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_set_state(State.MAIN)


func _on_exit_pressed() -> void:
	get_tree().quit()


func _on_slot_pressed(slot: int) -> void:
	AudioManager.play_sfx("ui_click")
	if slot_mode == SlotMode.CONTINUE:
		if GameState.load_slot(slot):
			get_tree().change_scene_to_file(GameState.get_resume_scene_path())
	else:
		GameState.start_new_game(slot)
		_refresh_slots()
		_start_game(slot)


func _on_delete_pressed(slot: int) -> void:
	if not _has_save(slot):
		return
	AudioManager.play_sfx("ui_click")
	_pending_delete_slot = slot
	confirm_msg.text = "Delete Save Data %d?\nThis cannot be undone." % slot
	confirm_delete.visible = true
	confirm_no.grab_focus()


func _on_confirm_delete_yes() -> void:
	AudioManager.play_sfx("ui_click")
	if _pending_delete_slot > 0:
		GameState.delete_save(_pending_delete_slot)
	_close_delete_confirm()
	_refresh_slots()
	_focus_first_available_slot()


func _on_confirm_delete_no() -> void:
	AudioManager.play_sfx("ui_click")
	var slot := _pending_delete_slot
	_close_delete_confirm()
	if slot >= 1 and slot <= SLOT_COUNT:
		slots.get_child(slot - 1).get_child(1).grab_focus()


func _close_delete_confirm() -> void:
	confirm_delete.visible = false
	_pending_delete_slot = 0


func _start_game(slot: int) -> void:
	print("Starting game with save slot %d" % slot)
	get_tree().change_scene_to_file(CUTSCENE_SCENE)


# ---- save data ----

func _has_save(slot: int) -> bool:
	return FileAccess.file_exists(SAVE_PATH % slot)


func _read_save(slot: int) -> Dictionary:
	var file := FileAccess.open(SAVE_PATH % slot, FileAccess.READ)
	if file == null:
		return {}
	var data = JSON.parse_string(file.get_as_text())
	return data if data is Dictionary else {}


func _latest_save_slot() -> int:
	var best := 0
	var best_time := ""
	for slot in range(1, SLOT_COUNT + 1):
		if not _has_save(slot):
			continue
		var created: String = _read_save(slot).get("created", "")
		if best == 0 or created > best_time:
			best = slot
			best_time = created
	return best


func _refresh_slots() -> void:
	if slot_mode == SlotMode.CONTINUE:
		save_header.text = "CONTINUE"
		save_hint.text = "Select a save slot to continue, or delete save data.      Esc / B: Back"
	else:
		save_header.text = "NEW GAME"
		save_hint.text = "Select a save slot to begin a new game.      Esc / B: Back"

	for i in SLOT_COUNT:
		var slot := i + 1
		var row := slots.get_child(i)
		var button: Button = row.get_child(0)
		var del_btn: Button = row.get_child(1)
		var has_data := _has_save(slot)
		del_btn.disabled = not has_data
		if has_data:
			var data := _read_save(slot)
			var area_name: String = str(data.get("area", "area1")).to_upper()
			var sec_name: String = str(data.get("section", "section_1")).to_upper()
			var pt := GameState.format_time(float(data.get("play_time", 0)))
			var frags_arr = data.get("fragments", [])
			var frag_cnt: int = frags_arr.size() if frags_arr is Array else 0
			button.disabled = false
			button.text = "Save Data %d   [%s / %s]   Fragments: %d/6\n%s     Play Time: %s" % [
				slot, area_name, sec_name, frag_cnt,
				str(data.get("created", "")).replace("T", "  "), pt
			]
		else:
			button.disabled = (slot_mode == SlotMode.CONTINUE)
			button.text = "Save Data %d\n- Empty -" % slot
