extends Node2D
## Area 2: The Dead City. Room-based progression across 6 sections under
## res://scenes/areas/area2/, culminating in the Null Warden boss fight.

signal area_exited(next_area: String)
signal section_changed(section_id: String)

const SECTIONS := {
	"section_1": "res://scenes/areas/area2/section_1_city_gate.tscn",
	"section_2": "res://scenes/areas/area2/section_2_ruined_boulevard.tscn",
	"section_2_1": "res://scenes/areas/area2/section_2_1_transit_yard.tscn",
	"section_3": "res://scenes/areas/area2/section_2_flooded_avenue.tscn",
	"section_3_1": "res://scenes/areas/area2/section_3_1_submerged_mall.tscn",
	"section_4": "res://scenes/areas/area2/section_3_collapsed_tower.tscn",
	"section_5": "res://scenes/areas/area2/section_4_overgrown_plaza.tscn",
	"section_5_1": "res://scenes/areas/area2/section_5_1_cult_courtyard.tscn",
	"section_6": "res://scenes/areas/area2/section_6_archive_district.tscn",
	"section_7": "res://scenes/areas/area2/section_5_bunker_approach.tscn",
	"section_8": "res://scenes/areas/area2/section_6_boss_arena.tscn",
}
const FADE_TIME := 0.25
const TRANSITION_COOLDOWN := 0.5

@export var next_area := "core_spire"
@export var first_section := "section_1"
@export var first_entry := "from_left"

var current_section: Node2D
var current_section_id := ""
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
		GameState.pending_section = ""
	AudioManager.play_music("area2")
	GameState.apply_skills_to_player(player)
	player.equip_weapon()
	player.heavy_unlocked = true
	player.dash_unlocked = true
	player.wall_climb_unlocked = true

	var hud := preload("res://scripts/hud.gd").new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(player)
	hud.reveal_all()

	var dev := preload("res://scripts/dev_cheat_console.gd").new()
	dev.name = "DevCheatConsole"
	add_child(dev)
	dev.setup(self, player, hud)

	_load_section(first_section, first_entry)
	_cooldown = 0.1
	_flicker_echo()
	await _fade_to(0.0, 0.35)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta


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


func exit_area(next: String) -> void:
	if exits_locked or _leaving:
		return
	_leaving = true
	var destination := next if next != "" and next != "from_left" else next_area
	print("Area 2 exit reached -> %s" % destination)
	area_exited.emit(destination)
	if destination == "core_spire":
		player.controls_locked = true
		await _fade_to(1.0, 0.45)
		get_tree().change_scene_to_file("res://scenes/cutscene_core_spire.tscn")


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
	_spawn_enemies()
	_keep_echo_nearby(entry.global_position)
	_cooldown = TRANSITION_COOLDOWN
	GameState.save_progress("area2", section_id)
	AudioManager.play_music("boss" if section_id == "section_8" else "area2")
	section_changed.emit(section_id)


func _spawn_enemies() -> void:
	var enemy_scripts := {
		"corrupted_android": preload("res://scripts/corrupted_android.gd"),
		"hollow_drone": preload("res://scripts/hollow_drone.gd"),
		"riot_mech": preload("res://scripts/riot_mech.gd"),
		"null_warden": preload("res://scripts/null_warden.gd"),
		"broken_worker": preload("res://scripts/broken_worker.gd"),
		"scrap_crawler": preload("res://scripts/scrap_crawler.gd"),
		"rusted_guard": preload("res://scripts/rusted_guard.gd"),
	}
	var markers := current_section.get_node_or_null("Markers")
	if current_section_id == "section_5":
		var merch := Area2D.new()
		merch.set_script(preload("res://scripts/merchant_npc.gd"))
		merch.position = Vector2(240, 704)
		current_section.add_child(merch)
	if markers == null:
		return
	var console := current_section.get_node_or_null("Actors/MemoryConsole")
	var exit_r := current_section.get_node_or_null("Exits/ExitRight")
	var remaining := 0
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
		remaining += 1
		if etype == "null_warden" and console and console.has_method("unlock"):
			enemy.died.connect(func(_e: Node2D) -> void: console.unlock())
		if exit_r:
			enemy.died.connect(func(_e: Node2D) -> void:
				var alive := 0
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and float(e.get("health")) > 0.0:
						alive += 1
				if alive == 0 and not exit_r.get("starts_locked") and exit_r.has_method("set_locked"):
					exit_r.set_locked(false)
			)
	if exit_r and remaining > 0 and exit_r.has_method("set_locked"):
		exit_r.set_locked(true)


func _apply_camera_limits(limits: Rect2i) -> void:
	var cam: Camera2D = player.get_node("Camera")
	cam.limit_left = limits.position.x
	cam.limit_top = limits.position.y
	cam.limit_right = limits.end.x
	cam.limit_bottom = limits.end.y
	cam.reset_smoothing()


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
