extends Node2D
## Area 1: The Scrapyard. ROOM-BASED: the area is a set of sections (scenes under
## res://scenes/areas/area1/). Only one section is loaded at a time; walking through a SectionExit
## fades out, swaps the section, puts the player at the target entry and fades back in.
##
## Everything that must survive a room change lives here, not in the sections: the player, Echo,
## the HUD, the tutorial, the lighting and the parallax background.
##
## To add a section: make a scene with the section.gd script, give it Entries and SectionExits,
## register it in SECTIONS below, and point a neighbouring exit at it.

signal area_exited(next_area: String)
signal section_changed(section_id: String)

const SECTIONS := {
	"section_1": "res://scenes/areas/area1/section_1_wake_site.tscn",
	"section_2": "res://scenes/areas/area1/section_2_scrap_maze.tscn",
	"section_2_1": "res://scenes/areas/area1/section_2_1_conveyor.tscn",
	"section_3": "res://scenes/areas/area1/section_3_elevator_hall.tscn",
	"section_4": "res://scenes/areas/area1/section_4_wall_shaft.tscn",
	"section_5": "res://scenes/areas/area1/section_5_boss_arena.tscn",
}
const FADE_TIME := 0.25
## After a room change, exits are ignored for this long so the arrival can't bounce the player back.
const TRANSITION_COOLDOWN := 0.5

@export var next_area := "dead_city"
## Plays the first-scene tutorial (intro, controls, heal, weapon pickup). Turn off to test freely.
@export var run_tutorial := true
@export var first_section := "section_1"
@export var first_entry := "start"

var current_section: Node2D
var current_section_id := ""
## While true, every SectionExit is blocked (the tutorial uses this).
var exits_locked := false

var _transitioning := false
var _cooldown := 0.0
var _leaving := false
@onready var _fade: ColorRect = $TransitionLayer/Fade

@onready var player: CharacterBody2D = $Gameplay/Player
@onready var echo: Node2D = $Actors/Echo
@onready var sections_root: Node2D = $Sections


func _ready() -> void:
	add_to_group("area_manager")
	GameState.tracking_time = true
	if GameState.pending_section != "":
		first_section = GameState.pending_section
		first_entry = "from_left" if first_section != "section_1" else "start"
		if first_section != "section_1":
			run_tutorial = false
		GameState.pending_section = ""
	AudioManager.play_music("area1")
	GameState.apply_skills_to_player(player)
	_load_section(first_section, first_entry)
	_cooldown = 0.1
	_flicker_echo()
	var hud := preload("res://scripts/hud.gd").new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(player)
	var dev := preload("res://scripts/dev_cheat_console.gd").new()
	dev.name = "DevCheatConsole"
	add_child(dev)
	dev.setup(self, player, hud)
	if run_tutorial:
		var tutorial := preload("res://scripts/tutorial_flow.gd").new()
		tutorial.name = "TutorialFlow"
		add_child(tutorial)
		tutorial.start(player, echo, hud)
	else:
		# Free-roam testing: skip the tutorial and hand over everything.
		player.equip_weapon()
		player.heavy_unlocked = true
		player.dash_unlocked = true
		hud.reveal_all()


func _update_section_atmosphere(section_id: String) -> void:
	var fg := get_node_or_null("Foreground") as CanvasLayer
	if fg:
		fg.visible = false


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta


## Called by a SectionExit: fade out, load `section_id`, place the player at `entry_name`, fade in.
func go_to(section_id: String, entry_name: String) -> void:
	if _transitioning or exits_locked or _cooldown > 0.0 or not SECTIONS.has(section_id):
		return
	_transitioning = true
	var was_locked: bool = player.controls_locked
	player.controls_locked = true
	await _fade_to(1.0, FADE_TIME)
	_load_section(section_id, entry_name)
	await get_tree().create_timer(0.05).timeout
	await _fade_to(0.0, FADE_TIME)
	player.controls_locked = was_locked
	_transitioning = false


## Called by an exit with no target section: the player is leaving the area. Fires once, and not while locked.
func exit_area(next: String) -> void:
	if exits_locked or _leaving:
		return
	_leaving = true
	var destination := next if next != "" and next != "from_left" else next_area
	print("Area exit reached -> %s" % destination)
	area_exited.emit(destination)
	player.controls_locked = true
	await _fade_to(1.0, 0.45)
	get_tree().change_scene_to_file("res://scenes/cutscene_dead_city.tscn")


## Locks or unlocks every doorway in the loaded section (and any section loaded later).
func set_exits_locked(value: bool) -> void:
	exits_locked = value
	for exit in get_tree().get_nodes_in_group("section_exit"):
		exit.set_locked(value)


func _load_section(section_id: String, entry_name: String) -> void:
	if current_section:
		sections_root.remove_child(current_section)
		current_section.queue_free()
	var scene := load(SECTIONS[section_id]) as PackedScene
	current_section = scene.instantiate()
	sections_root.add_child(current_section)
	current_section_id = section_id
	var entry: Marker2D = current_section.get_entry(entry_name)
	if entry == null:
		push_warning("Section '%s' has no entry '%s', using its first entry." % [section_id, entry_name])
		entry = current_section.get_default_entry()
	player.global_position = entry.global_position
	player.velocity = Vector2.ZERO
	_apply_camera_limits(current_section.camera_limits)
	_update_section_atmosphere(section_id)
	_spawn_enemies()
	_keep_echo_nearby(entry.global_position)
	_cooldown = TRANSITION_COOLDOWN
	section_changed.emit(section_id)


func _spawn_enemies() -> void:
	var enemy_scripts := {
		"broken_worker": preload("res://scripts/broken_worker.gd"),
		"scrap_crawler": preload("res://scripts/scrap_crawler.gd"),
		"rusted_guard": preload("res://scripts/rusted_guard.gd"),
		"salvage_titan": preload("res://scripts/salvage_titan.gd"),
	}
	var markers := current_section.get_node_or_null("Markers")
	if current_section_id == "section_4":
		var merch := Area2D.new()
		merch.set_script(preload("res://scripts/merchant_npc.gd"))
		merch.position = Vector2(240, 712)
		current_section.add_child(merch)
	if markers == null:
		return
	var console := current_section.get_node_or_null("Actors/MemoryConsole")
	for m in markers.get_children():
		if not m.is_in_group("enemy_spawn"):
			continue
		var etype: String = str(m.get_meta("enemy_type", ""))
		if not enemy_scripts.has(etype):
			continue
		var enemy := CharacterBody2D.new()
		enemy.set_script(enemy_scripts[etype])
		enemy.position = m.position
		current_section.add_child(enemy)
		if etype == "salvage_titan" and console and console.has_method("unlock"):
			enemy.died.connect(func(_e: Node2D) -> void: console.unlock())


func _apply_camera_limits(limits: Rect2i) -> void:
	var cam: Camera2D = player.get_node("Camera")
	cam.limit_left = limits.position.x
	cam.limit_top = limits.position.y
	cam.limit_right = limits.end.x
	cam.limit_bottom = limits.end.y
	cam.reset_smoothing()


## Echo follows the player between rooms: if she was left outside the new room, bring her next to the entry.
func _keep_echo_nearby(entry_position: Vector2) -> void:
	var limits: Rect2i = current_section.camera_limits
	if echo.global_position.x < limits.position.x or echo.global_position.x > limits.end.x:
		echo.global_position = Vector2(
			clampf(entry_position.x + 70.0, limits.position.x + 30.0, limits.end.x - 30.0),
			entry_position.y - 20.0
		)


func _fade_to(alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, duration)
	await tween.finished


func _flicker_echo() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(echo, "modulate:a", 0.5, 0.5)
	tween.tween_property(echo, "modulate:a", 1.0, 0.3)
	tween.tween_property(echo, "modulate:a", 0.7, 0.08)
	tween.tween_property(echo, "modulate:a", 1.0, 0.9)
