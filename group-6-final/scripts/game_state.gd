extends Node
## Global game state, save/continue persistence, and Memory Fragment lore database.

const SAVE_PATH := "user://save_slot_%d.json"

const FRAGMENT_LORE := {
	"frag_1": {
		"title": "FRAGMENT 01 — SUBLEVEL JETTISON",
		"text": "LOG 07-A: Factory evacuation failed. Unit-07's core was jettisoned to Sublevel 3.",
	},
	"frag_2": {
		"title": "FRAGMENT 02 — PROTOCOL ZERO",
		"text": "LOG 07-B: Surface lift sealed under Protocol Zero. Only manual override remains.",
	},
	"frag_3": {
		"title": "FRAGMENT 03 — SILENT PERIMETER",
		"text": "LOG 12-C: Civilian androids ceased responding after the Sovereign broadcast.",
	},
	"frag_4": {
		"title": "FRAGMENT 04 — PROJECT ECHO",
		"text": "LOG 14-F: Command Bunker lost contact. Project Echo deployed as last-resort key.",
	},
	"frag_5": {
		"title": "FRAGMENT 05 — CYCLE 42",
		"text": "LOG 19-X: The Architect initiated Cycle 42 to purge rogue self-aware units.",
	},
	"frag_6": {
		"title": "FRAGMENT 06 — DUAL OVERRIDE",
		"text": "LOG 21-Ω: Override requires both Unit-07 and Echo inside the Core Chamber.",
	},
}

const AREA_SCENES := {
	"area1": "res://scenes/areas/area1_scrapyard.tscn",
	"area2": "res://scenes/areas/area2_dead_city.tscn",
	"area3": "res://scenes/areas/area3_core_spire.tscn",
	"area4": "res://scenes/areas/area4_shutdown_corridor.tscn",
}

var active_slot := 1
var current_area := "area1"
var current_section := "section_1"
var play_time := 0.0
var collected_fragments: Array[String] = []
var spent_fragments := 0
var unlocked_skills: Array[String] = []
var scrap := 0
var repair_kits := 3
var max_repair_kits := 5
var master_volume := 1.0
var music_volume := 1.0
var sfx_volume := 1.0
var screen_shake_enabled := true
var pending_section := ""
var tracking_time := false

const SKILL_TREE := {
	"blade_edge": {
		"branch": "COMBAT",
		"tier": 1,
		"name": "Blade Calibration",
		"desc": "+25% Light & Heavy Attack Damage",
		"cost": 1,
		"req": "",
	},
	"heavy_mastery": {
		"branch": "COMBAT",
		"tier": 2,
		"name": "Overdrive Cleave",
		"desc": "Heavy Attack Cooldown -35%",
		"cost": 1,
		"req": "blade_edge",
	},
	"core_plating": {
		"branch": "CHASSIS",
		"tier": 1,
		"name": "Reinforced Core",
		"desc": "+30 Max Health (Restores HP)",
		"cost": 1,
		"req": "",
	},
	"nano_repair": {
		"branch": "CHASSIS",
		"tier": 2,
		"name": "Auto-Repair Pulse",
		"desc": "Regenerates 1.8 HP/sec",
		"cost": 1,
		"req": "core_plating",
	},
	"servo_boost": {
		"branch": "MOBILITY",
		"tier": 1,
		"name": "Servo Overclock",
		"desc": "+15% Movement Speed",
		"cost": 1,
		"req": "",
	},
	"phase_dash": {
		"branch": "MOBILITY",
		"tier": 2,
		"name": "Phase Capacitor",
		"desc": "Dash Cooldown -35%",
		"cost": 1,
		"req": "servo_boost",
	},
}


func _process(delta: float) -> void:
	if tracking_time and not get_tree().paused:
		play_time += delta


func start_new_game(slot: int) -> void:
	active_slot = slot
	current_area = "area1"
	current_section = "section_1"
	play_time = 0.0
	collected_fragments.clear()
	spent_fragments = 0
	unlocked_skills.clear()
	scrap = 0
	repair_kits = 3
	pending_section = ""
	save_progress("area1", "section_1")


func load_slot(slot: int) -> bool:
	var data := read_save(slot)
	if data.is_empty():
		return false
	active_slot = slot
	current_area = str(data.get("area", "area1"))
	current_section = str(data.get("section", "section_1"))
	play_time = float(data.get("play_time", 0.0))
	collected_fragments.clear()
	var frags = data.get("fragments", [])
	if frags is Array:
		for f in frags:
			var fid := str(f)
			if fid != "" and not collected_fragments.has(fid):
				collected_fragments.append(fid)
	spent_fragments = int(data.get("spent_fragments", 0))
	unlocked_skills.clear()
	var sk = data.get("skills", [])
	if sk is Array:
		for s in sk:
			var sid := str(s)
			if sid != "" and not unlocked_skills.has(sid):
				unlocked_skills.append(sid)
	scrap = int(data.get("scrap", 0))
	repair_kits = int(data.get("repair_kits", 3))
	pending_section = current_section
	return true


func save_progress(area_id: String = "", section_id: String = "") -> void:
	if area_id != "":
		current_area = area_id
	if section_id != "":
		current_section = section_id
	var data := {
		"created": Time.get_datetime_string_from_system(),
		"area": current_area,
		"section": current_section,
		"play_time": int(play_time),
		"fragments": collected_fragments,
		"spent_fragments": spent_fragments,
		"skills": unlocked_skills,
		"scrap": scrap,
		"repair_kits": repair_kits,
	}
	var file := FileAccess.open(SAVE_PATH % active_slot, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


func read_save(slot: int) -> Dictionary:
	var path := SAVE_PATH % slot
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}


func delete_save(slot: int) -> bool:
	var path := SAVE_PATH % slot
	if not FileAccess.file_exists(path):
		return false
	if DirAccess.remove_absolute(path) != OK:
		return false
	if active_slot == slot:
		current_area = "area1"
		current_section = "section_1"
		play_time = 0.0
		collected_fragments.clear()
		spent_fragments = 0
		unlocked_skills.clear()
		scrap = 0
		repair_kits = 3
		pending_section = ""
	return true


func collect_fragment(frag_id: String) -> Dictionary:
	if frag_id != "" and not collected_fragments.has(frag_id):
		collected_fragments.append(frag_id)
		save_progress()
	return FRAGMENT_LORE.get(frag_id, {"title": "MEMORY FRAGMENT", "text": "Recovered corrupted memory sector."})


func add_scrap(amount: int) -> void:
	scrap = maxi(0, scrap + amount)


func has_fragment(frag_id: String) -> bool:
	return collected_fragments.has(frag_id)


func available_skill_points() -> int:
	return maxi(0, collected_fragments.size() - spent_fragments)


func has_skill(skill_id: String) -> bool:
	return unlocked_skills.has(skill_id)


func can_unlock_skill(skill_id: String) -> bool:
	if has_skill(skill_id) or not SKILL_TREE.has(skill_id):
		return false
	var info: Dictionary = SKILL_TREE[skill_id]
	if available_skill_points() < int(info.get("cost", 1)):
		return false
	var req := str(info.get("req", ""))
	return req == "" or has_skill(req)


func unlock_skill(skill_id: String, player: CharacterBody2D = null) -> bool:
	if not can_unlock_skill(skill_id):
		return false
	spent_fragments += int(SKILL_TREE[skill_id].get("cost", 1))
	unlocked_skills.append(skill_id)
	save_progress()
	if player:
		apply_skills_to_player(player)
	return true


func apply_skills_to_player(player: CharacterBody2D) -> void:
	if player == null or not player.has_method("apply_upgrades"):
		return
	var dmg_mult := 1.25 if has_skill("blade_edge") else 1.0
	var heavy_mult := 0.65 if has_skill("heavy_mastery") else 1.0
	var bonus_hp := 30.0 if has_skill("core_plating") else 0.0
	var regen := 1.8 if has_skill("nano_repair") else 0.0
	var spd_mult := 1.15 if has_skill("servo_boost") else 1.0
	var dash_mult := 0.65 if has_skill("phase_dash") else 1.0
	player.apply_upgrades(dmg_mult, spd_mult, heavy_mult, dash_mult, bonus_hp, regen)


func get_resume_scene_path() -> String:
	return AREA_SCENES.get(current_area, AREA_SCENES["area1"])


func format_time(seconds: float) -> String:
	var total := int(maxf(0.0, seconds))
	var h := total / 3600
	var m := (total % 3600) / 60
	var s := total % 60
	return "%02d:%02d:%02d" % [h, m, s]
