extends Node
## First-scene tutorial for Area 1 (the Scrapyard).
##
## Flow:  dramatic boot-up intro (player starts with low health and a dim core)  ->  MOVE  ->  HEAL
##        (walk into the repair cell)  ->  JUMP  ->  a weapon is revealed and picked up  ->  ATTACK
##        ->  COMBO  ->  HEAVY  ->  DASH  ->  done.
## The player starts unarmed with attack/heavy/dash locked; this script unlocks them as the tutorial goes.
## All UI (letterbox, boot readout, Echo's dialogue, control prompts, vignette, flash) is built in code.
## Echo's lines and the prompts are in the constants below, so they are easy to rewrite.

signal finished

## Where the weapon pedestal rests in Section 2 (under the spotlight).
const SWORD_POS := Vector2(1037, 540)
## Where the repair cell floats (ahead of the spotlight wake mat, along the corridor before the exit door).
const HEAL_POS := Vector2(1080, 467)
## Area 1 opens with the player damaged: this fraction of max health.
const START_HEALTH_FRACTION := 0.25
## The weapon is revealed once the player passes this x in Section 2 (after walking down the stairs).
const REVEAL_X := 620.0
const MOVE_DISTANCE := 180.0
const BAR_HEIGHT := 90.0

const BOOT_LINES := [
	{"text": "> UNIT CORE ............ ONLINE", "color": Color(0.6, 0.85, 1.0)},
	{"text": "> MEMORY ............... CORRUPTED", "color": Color(0.6, 0.85, 1.0)},
	{"text": "> MOTOR FUNCTIONS ...... ONLINE", "color": Color(0.6, 0.85, 1.0)},
	{"text": "> CORE INTEGRITY ....... 25%  CRITICAL", "color": Color(1.0, 0.45, 0.4)},
	{"text": "> WEAPON SYSTEMS ....... NOT FOUND", "color": Color(1.0, 0.45, 0.4)},
]

const LINES := {
	"intro": "Easy... your core is barely holding together. Take it slowly.",
	"moved": "That's it. Your legs remember how to walk.",
	"heal_find": "Your core is failing, Unit. There, a repair cell. Take it before you fall apart.",
	"healed": "Better. Your systems are holding. Now head through the exit door ahead.",
	"sec2_enter": "Another hall... stay alert. Let's see what's down these stairs.",
	"reveal": "Wait... there, under the light. A blade. I think it's been waiting for you.",
	"pickup": "A weapon. Hold it close, Unit. There's a training frame ahead—try a three-hit combo on it.",
	"combo": "Your body remembers, even if you don't.",
	"heavy": "Slower, but it hits far harder. Strike the dummy with a heavy attack.",
	"dash": "When something comes for you, don't stand and take it. Step through it: nothing can touch you while you move.",
	"outro": "Good. Stay sharp, Unit. The door ahead leads deeper into the scrapyard.",
}

const PROMPTS := {
	"move": "[A] [D]  or  [<] [>]        MOVE",
	"heal": "Walk into the repair cell to restore your health",
	"sword": "Walk into the weapon pedestal under the spotlight to take the blade",
	"attack": "[J]  or  Left Click        ATTACK THE DUMMY",
	"combo": "Strike the dummy again right after, chain three hits!",
	"heavy": "[K]  or  Right Click        HEAVY ATTACK THE DUMMY",
	"dash": "[LEFT SHIFT]        DASH",
}

var player: CharacterBody2D
var echo: Node2D
var level: Node
var hud: CanvasLayer

var _jumped := false
var _dashed := false
var _attack_log: Array = []
var _picked := false
var _pickup_done := false
var _say_id := 0
var _type_tween: Tween
var _radial: GradientTexture2D

var _sword: Area2D
var _sword_loops: Array[Tween] = []
var _heal: Area2D
var _heal_loops: Array[Tween] = []
var _heal_picked := false
var _heal_done := false
var _root: Control
var _vignette: TextureRect
var _dialogue: ColorRect
var _speaker: Label
var _line: Label
var _prompt: Label
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _fade: ColorRect
var _boot: VBoxContainer
var _flash: ColorRect


func start(p: CharacterBody2D, e: Node2D, h: CanvasLayer) -> void:
	player = p
	echo = e
	hud = h
	level = get_parent()
	player.controls_locked = true
	# Area 1 opens with the player damaged and lying flat beneath the spotlight.
	player.health = player.max_health * START_HEALTH_FRACTION
	player.set_weakened(true)
	player.cutscene_pose = true
	if player.sprite and player.sprite.sprite_frames:
		player.sprite.stop()
		player.sprite.animation = &"death"
		player.sprite.frame = 5
	# The tutorial plays in section 1: keep the exit door locked until healing is complete.
	if level.has_method("set_exits_locked"):
		level.set_exits_locked(true)
	player.jumped.connect(func() -> void: _jumped = true)
	player.dashed.connect(func(_direction: float) -> void: _dashed = true)
	player.attacked.connect(func(anim: String) -> void: _attack_log.append(anim))
	_build_ui()
	_build_heal()
	_run()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


# --------------------------------------------------------------------------------------------
# Flow (Section 1: Blackout -> Flickering Spotlight -> Player Slowly Rises -> Move & Heal Only -> Exit Door)
# --------------------------------------------------------------------------------------------

var _in_section_2 := false
var _dummy_light_hits := 0
var _dummy_heavy_hit := false

func _run() -> void:
	level.section_changed.connect(func(sec_id: String) -> void:
		if sec_id == "section_2":
			_in_section_2 = true
	)
	await _intro()
	await _step_move()
	await _step_heal()
	# Unlock Section 1's exit door and wait for the player to walk into Section 2.
	if level.has_method("set_exits_locked"):
		level.set_exits_locked(false)
	await _wait_until(func() -> bool: return _in_section_2)
	await _step_section_2_weapon()
	await _step_combat()
	await _step_heavy()
	await _step_dash()
	await _outro()


func _intro() -> void:
	_fade.modulate.a = 1.0
	var canvas_mod := level.get_node_or_null("CanvasModulate") as CanvasModulate
	var target_mod_color := canvas_mod.color if canvas_mod else Color(0.7, 0.68, 0.78, 1.0)
	if canvas_mod:
		canvas_mod.color = Color(0.02, 0.02, 0.03, 1.0)
	_set_factory_lights_energy(0.0)
	await _wait(1.0)
	var last: Label
	for entry in BOOT_LINES:
		var l := Label.new()
		l.text = entry["text"]
		l.add_theme_color_override("font_color", entry["color"])
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_font_override("font", _mono_font())
		l.visible_characters = 0
		_boot.add_child(l)
		var t := create_tween()
		t.tween_property(l, "visible_characters", l.text.length(), 0.55)
		await t.finished
		await _wait(0.3)
		last = l
	# Let "WEAPON SYSTEMS: NOT FOUND" sink in, with a stutter.
	var stutter := create_tween()
	stutter.tween_property(last, "modulate:a", 0.2, 0.08)
	stutter.tween_property(last, "modulate:a", 1.0, 0.08)
	stutter.tween_property(last, "modulate:a", 0.4, 0.08)
	stutter.tween_property(last, "modulate:a", 1.0, 0.08)
	await _wait(1.2)
	await _fade_to(_boot, 0.0, 0.5).finished
	await _wait(0.4)
	# Overhead spotlight flickers on and off above the lying player until it stays on.
	var wake := create_tween()
	wake.tween_callback(func() -> void: _set_factory_lights_energy(0.85, canvas_mod, target_mod_color, 0.45))
	wake.tween_property(_fade, "modulate:a", 0.35, 0.22)
	wake.tween_callback(func() -> void: _set_factory_lights_energy(0.04, canvas_mod, target_mod_color, 0.04))
	wake.tween_property(_fade, "modulate:a", 0.92, 0.1)
	wake.tween_callback(func() -> void: _set_factory_lights_energy(1.15, canvas_mod, target_mod_color, 0.7))
	wake.tween_property(_fade, "modulate:a", 0.2, 0.18)
	wake.tween_callback(func() -> void: _set_factory_lights_energy(0.12, canvas_mod, target_mod_color, 0.1))
	wake.tween_property(_fade, "modulate:a", 0.78, 0.09)
	wake.tween_callback(func() -> void: _set_factory_lights_energy(0.95, canvas_mod, target_mod_color, 0.6))
	wake.tween_property(_fade, "modulate:a", 0.25, 0.12)
	wake.tween_callback(func() -> void: _set_factory_lights_energy(0.25, canvas_mod, target_mod_color, 0.18))
	wake.tween_property(_fade, "modulate:a", 0.6, 0.08)
	wake.tween_callback(func() -> void: _set_factory_lights_energy(1.35, canvas_mod, target_mod_color, 1.0))
	wake.tween_property(_fade, "modulate:a", 0.0, 1.0)
	_fade_to(_vignette, 0.5, 2.5)
	await wake.finished
	await _wait(0.5)
	# Player slowly gets up beneath the light cone (playing death frames in reverse: 5 -> 0 -> idle).
	_say(LINES["intro"], 2.2)
	if player.sprite and player.sprite.sprite_frames:
		for f in [5, 4, 3, 2, 1, 0]:
			player.sprite.animation = &"death"
			player.sprite.frame = f
			await _wait(0.32)
		player.sprite.play("idle")
	player.cutscene_pose = false
	await _wait(0.4)
	# Letterbox bars slide away and tutorial begins.
	var h := get_viewport().get_visible_rect().size.y
	var bars := create_tween().set_parallel(true)
	bars.tween_property(_bar_top, "position:y", -BAR_HEIGHT, 1.1)
	bars.tween_property(_bar_bottom, "position:y", h, 1.1)
	await _wait(1.1)
	hud.reveal("health")


func _set_factory_lights_energy(energy: float, canvas_mod: CanvasModulate = null, target_mod: Color = Color.WHITE, ambient_weight: float = 0.0) -> void:
	if canvas_mod:
		canvas_mod.color = Color(0.02, 0.02, 0.03, 1.0).lerp(target_mod, ambient_weight)
	for light in get_tree().get_nodes_in_group("factory_light"):
		if light is PointLight2D:
			light.energy = energy
	for beam in get_tree().get_nodes_in_group("factory_beam"):
		if beam is CanvasItem:
			beam.modulate.a = clampf(energy, 0.0, 1.0)
	for bulb in get_tree().get_nodes_in_group("factory_bulb"):
		if bulb is CanvasItem:
			bulb.modulate.a = clampf(0.15 + energy * 0.85, 0.0, 1.0)


func _step_move() -> void:
	player.controls_locked = false
	_show_prompt(PROMPTS["move"])
	var start_x := player.global_position.x
	await _wait_until(func() -> bool: return absf(player.global_position.x - start_x) > MOVE_DISTANCE)
	player.controls_locked = true
	_hide_prompt()
	_move_echo(HEAL_POS.x - 70.0)
	_say(LINES["moved"], 2.0)


## Echo points out the repair cell; the player walks to it and heals, unlocking the exit door on the right.
func _step_heal() -> void:
	player.controls_locked = true
	await _wait(1.4)
	_say(LINES["heal_find"], 3.0)
	var reveal := create_tween()
	reveal.tween_property(_heal, "modulate:a", 0.8, 0.3)
	reveal.tween_property(_heal, "modulate:a", 0.1, 0.1)
	reveal.tween_property(_heal, "modulate:a", 1.0, 0.4)
	await reveal.finished
	_heal.set_deferred("monitoring", true)
	player.controls_locked = false
	_show_prompt(PROMPTS["heal"])
	await _wait_until(func() -> bool: return _heal_done)
	_say(LINES["healed"], 2.4)
	_move_echo(1740.0)


func _step_section_2_weapon() -> void:
	if level.has_method("set_exits_locked"):
		level.set_exits_locked(true)
	_build_sword()
	_move_echo(SWORD_POS.x - 100.0)
	_say(LINES["sec2_enter"], 2.4)
	await _wait_until(func() -> bool: return player.global_position.x > REVEAL_X)
	player.controls_locked = true
	_say(LINES["reveal"], 2.6)
	# Reveal the weapon pedestal under the spotlight with a flicker.
	var reveal := create_tween()
	reveal.tween_property(_sword, "modulate:a", 0.8, 0.3)
	reveal.tween_property(_sword, "modulate:a", 0.1, 0.1)
	reveal.tween_property(_sword, "modulate:a", 1.0, 0.4)
	await reveal.finished
	_sword.set_deferred("monitoring", true)
	player.controls_locked = false
	_show_prompt(PROMPTS["sword"])
	await _wait_until(func() -> bool: return _pickup_done)
	var dummy := get_tree().get_first_node_in_group("training_dummy")
	if dummy:
		dummy.hit_received.connect(func(heavy: bool) -> void:
			if heavy:
				_dummy_heavy_hit = true
			else:
				_dummy_light_hits += 1
		)
	_move_echo(1410.0)
	_say(LINES["pickup"], 2.6)


func _step_combat() -> void:
	_attack_log.clear()
	_dummy_light_hits = 0
	_show_prompt(PROMPTS["attack"])
	await _wait_until(func() -> bool: return _dummy_light_hits >= 1 or _attack_log.size() > 0)
	_show_prompt(PROMPTS["combo"])
	await _wait_until(func() -> bool: return _dummy_light_hits >= 3 or "attack3" in _attack_log)
	_hide_prompt()
	_say(LINES["combo"], 2.0)


func _step_heavy() -> void:
	player.controls_locked = true
	await _wait(1.6)
	player.heavy_unlocked = true
	hud.reveal("heavy")
	_say(LINES["heavy"], 2.8)
	_attack_log.clear()
	_dummy_heavy_hit = false
	player.controls_locked = false
	_show_prompt(PROMPTS["heavy"])
	await _wait_until(func() -> bool: return _dummy_heavy_hit or "heavy" in _attack_log)
	_hide_prompt()


func _step_dash() -> void:
	player.controls_locked = true
	await _wait(1.6)
	player.dash_unlocked = true
	hud.reveal("dash")
	_dashed = false
	_say(LINES["dash"], 2.8)
	player.controls_locked = false
	_show_prompt(PROMPTS["dash"])
	await _wait_until(func() -> bool: return _dashed)
	_hide_prompt()


func _outro() -> void:
	player.controls_locked = true
	await _wait(0.8)
	_move_echo(2450.0)
	await _say(LINES["outro"], 2.2)
	player.controls_locked = false
	if level.has_method("set_exits_locked"):
		level.set_exits_locked(false)
	finished.emit()


# --------------------------------------------------------------------------------------------
# Repair cell (heals the weakened player)
# --------------------------------------------------------------------------------------------

func _build_heal() -> void:
	_heal = Area2D.new()
	_heal.name = "RepairCellPickup"
	_heal.collision_layer = 0
	_heal.collision_mask = 2
	_heal.monitoring = false
	_heal.position = HEAL_POS
	_heal.modulate.a = 0.0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 40.0
	shape.shape = circle
	shape.position = Vector2(0, -20)
	_heal.add_child(shape)

	var art := Node2D.new()
	art.name = "Art"
	_heal.add_child(art)
	# A small canister with a plus sign (placeholder art).
	art.add_child(_poly(PackedVector2Array([Vector2(-9, -34), Vector2(9, -34), Vector2(9, -6), Vector2(-9, -6)]), Color(0.3, 0.62, 0.5)))
	art.add_child(_poly(PackedVector2Array([Vector2(-6, -38), Vector2(6, -38), Vector2(6, -34), Vector2(-6, -34)]), Color(0.5, 0.55, 0.55)))
	art.add_child(_poly(PackedVector2Array([Vector2(-6, -6), Vector2(6, -6), Vector2(6, -2), Vector2(-6, -2)]), Color(0.5, 0.55, 0.55)))
	art.add_child(_poly(PackedVector2Array([Vector2(-5, -21), Vector2(5, -21), Vector2(5, -17), Vector2(-5, -17)]), Color(0.9, 1.0, 0.95)))
	art.add_child(_poly(PackedVector2Array([Vector2(-2, -25), Vector2(2, -25), Vector2(2, -13), Vector2(-2, -13)]), Color(0.9, 1.0, 0.95)))
	var bob := create_tween().set_loops()
	bob.tween_property(art, "position:y", -4.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(art, "position:y", 4.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_heal_loops.append(bob)

	var light := PointLight2D.new()
	light.position = Vector2(0, -20)
	light.texture = _radial_texture()
	light.texture_scale = 2.0
	light.color = Color(0.5, 1.0, 0.7)
	light.energy = 1.1
	_heal.add_child(light)
	var pulse := create_tween().set_loops()
	pulse.tween_property(light, "energy", 0.6, 0.8)
	pulse.tween_property(light, "energy", 1.3, 0.8)
	_heal_loops.append(pulse)

	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(0, -20)
	sparks.amount = 8
	sparks.lifetime = 1.4
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(8, 16)
	sparks.direction = Vector2(0, -1)
	sparks.spread = 25.0
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = 8.0
	sparks.initial_velocity_max = 20.0
	sparks.scale_amount_min = 1.0
	sparks.scale_amount_max = 2.0
	sparks.color = Color(0.6, 1.0, 0.75, 0.9)
	_heal.add_child(sparks)

	level.add_child(_heal)
	_heal.body_entered.connect(_on_heal_body_entered)


func _on_heal_body_entered(body: Node2D) -> void:
	if body == player and not _heal_picked:
		_heal_sequence()


## The cell flies into the player, health fills up, and the weakened state ends with a reboot flash.
func _heal_sequence() -> void:
	_heal_picked = true
	_heal.set_deferred("monitoring", false)
	player.controls_locked = true
	_hide_prompt()
	_flash.color = Color(0.7, 1.0, 0.85)
	var flash := create_tween()
	flash.tween_property(_flash, "modulate:a", 0.45, 0.15)
	flash.tween_property(_flash, "modulate:a", 0.0, 0.9)
	var fly := create_tween().set_parallel(true)
	fly.tween_property(_heal, "global_position", player.global_position + Vector2(0, -24), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fly.tween_property(_heal, "scale", Vector2(0.3, 0.3), 0.45)
	await _wait(0.5)
	for loop_tween in _heal_loops:
		loop_tween.kill()
	_heal.queue_free()
	var player_light := player.get_node_or_null("Light") as PointLight2D
	if player_light:
		player_light.color = Color(0.7, 1.0, 0.85)
		player_light.energy = 2.5
		var light_tween := create_tween()
		light_tween.tween_property(player_light, "energy", 0.7, 1.6)
		light_tween.tween_callback(func() -> void: player_light.color = Color(0.9, 0.85, 0.85))
	var refill := create_tween()
	refill.tween_property(player, "health", player.max_health, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await refill.finished
	# Reboot flash: the dim, flickering tint is replaced by a bright pulse, then normal colours.
	player.set_weakened(false)
	if player.sprite:
		player.sprite.modulate = Color(2.0, 2.0, 2.0)
		create_tween().tween_property(player.sprite, "modulate", Color(1, 1, 1), 0.5)
	player.controls_locked = false
	_heal_done = true


# --------------------------------------------------------------------------------------------
# Weapon pickup
# --------------------------------------------------------------------------------------------

func _build_sword() -> void:
	_sword = Area2D.new()
	_sword.name = "WeaponPickup"
	_sword.collision_layer = 0
	_sword.collision_mask = 2
	_sword.monitoring = false
	_sword.position = SWORD_POS
	_sword.modulate.a = 0.0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 44.0
	shape.shape = circle
	shape.position = Vector2(0, -20)
	_sword.add_child(shape)

	var art := Sprite2D.new()
	art.name = "Art"
	art.texture = load("res://assets/area1/weapon_pedestal.png")
	art.centered = true
	art.offset = Vector2(0, -42)
	_sword.add_child(art)
	var bob := create_tween().set_loops()
	bob.tween_property(art, "position:y", -3.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(art, "position:y", 3.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sword_loops.append(bob)

	var light := PointLight2D.new()
	light.position = Vector2(0, -30)
	light.texture = _radial_texture()
	light.texture_scale = 2.4
	light.color = Color(0.55, 0.85, 1.0)
	light.energy = 1.3
	_sword.add_child(light)
	var pulse := create_tween().set_loops()
	pulse.tween_property(light, "energy", 0.7, 0.9)
	pulse.tween_property(light, "energy", 1.5, 0.9)
	_sword_loops.append(pulse)

	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(0, -30)
	sparks.amount = 10
	sparks.lifetime = 1.6
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(10, 30)
	sparks.direction = Vector2(0, -1)
	sparks.spread = 30.0
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = 8.0
	sparks.initial_velocity_max = 22.0
	sparks.scale_amount_min = 1.0
	sparks.scale_amount_max = 2.0
	sparks.color = Color(0.6, 0.9, 1.0, 0.9)
	_sword.add_child(sparks)

	level.add_child(_sword)
	_sword.body_entered.connect(_on_sword_body_entered)


func _on_sword_body_entered(body: Node2D) -> void:
	if body == player and not _picked:
		_pickup_sequence()


## The big moment: slow-motion, white flash, camera shake, the sword flies into the player's hand.
func _pickup_sequence() -> void:
	_picked = true
	_sword.set_deferred("monitoring", false)
	player.controls_locked = true
	_hide_prompt()
	_flash.color = Color(0.9, 0.97, 1.0)
	Engine.time_scale = 0.2
	var flash := create_tween().set_ignore_time_scale(true)
	flash.tween_property(_flash, "modulate:a", 0.85, 0.12)
	flash.tween_property(_flash, "modulate:a", 0.0, 0.7)
	player._shake_camera(9.0)
	var fly := create_tween().set_ignore_time_scale(true).set_parallel(true)
	fly.tween_property(_sword, "global_position", player.global_position + Vector2(10, -24), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fly.tween_property(_sword, "scale", Vector2(0.3, 0.3), 0.5)
	await get_tree().create_timer(0.7, true, false, true).timeout
	Engine.time_scale = 1.0
	player.equip_weapon()
	for loop_tween in _sword_loops:
		loop_tween.kill()
	_sword.queue_free()
	var player_light := player.get_node_or_null("Light") as PointLight2D
	if player_light:
		player_light.energy = 3.0
		create_tween().tween_property(player_light, "energy", 0.7, 1.2)
	player.controls_locked = false
	_pickup_done = true


# --------------------------------------------------------------------------------------------
# UI + helpers
# --------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vignette_gradient := Gradient.new()
	vignette_gradient.offsets = PackedFloat32Array([0.45, 1.0])
	vignette_gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 1)])
	var vignette_tex := GradientTexture2D.new()
	vignette_tex.gradient = vignette_gradient
	vignette_tex.fill = GradientTexture2D.FILL_RADIAL
	vignette_tex.fill_from = Vector2(0.5, 0.5)
	vignette_tex.fill_to = Vector2(1.0, 0.5)
	vignette_tex.width = 256
	vignette_tex.height = 256
	_vignette = TextureRect.new()
	_vignette.texture = vignette_tex
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 1.0
	_root.add_child(_vignette)
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Echo's dialogue box.
	_dialogue = ColorRect.new()
	_dialogue.color = Color(0, 0, 0, 0.6)
	_dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue.modulate.a = 0.0
	_root.add_child(_dialogue)
	_dialogue.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue.offset_left = 140.0
	_dialogue.offset_right = -140.0
	_dialogue.offset_top = -215.0
	_dialogue.offset_bottom = -120.0
	_speaker = Label.new()
	_speaker.text = "ECHO"
	_speaker.position = Vector2(16, 8)
	_speaker.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	_speaker.add_theme_font_size_override("font_size", 18)
	_dialogue.add_child(_speaker)
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
	_line.add_theme_font_size_override("font_size", 22)
	_dialogue.add_child(_line)
	_line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_line.offset_left = 16.0
	_line.offset_top = 36.0
	_line.offset_right = -16.0
	_line.offset_bottom = -8.0

	# Control prompt.
	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_font_size_override("font_size", 24)
	_prompt.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.modulate.a = 0.0
	_root.add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt.offset_top = -90.0
	_prompt.offset_bottom = -45.0

	# Cinematic bars (start fully covering the top/bottom edges).
	var size := get_viewport().get_visible_rect().size
	_bar_top = ColorRect.new()
	_bar_top.color = Color.BLACK
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_top.size = Vector2(size.x, BAR_HEIGHT)
	_bar_top.position = Vector2(0, 0)
	_root.add_child(_bar_top)
	_bar_bottom = ColorRect.new()
	_bar_bottom.color = Color.BLACK
	_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bottom.size = Vector2(size.x, BAR_HEIGHT)
	_bar_bottom.position = Vector2(0, size.y - BAR_HEIGHT)
	_root.add_child(_bar_bottom)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_boot = VBoxContainer.new()
	_boot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot.add_theme_constant_override("separation", 10)
	_boot.position = Vector2(90, size.y * 0.36)
	_root.add_child(_boot)

	_flash = ColorRect.new()
	_flash.color = Color(0.9, 0.97, 1.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	_root.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _say(line: String, hold := 3.0) -> void:
	_say_id += 1
	var my_id := _say_id
	if _type_tween:
		_type_tween.kill()
	_line.text = line
	_line.visible_ratio = 0.0
	_fade_to(_dialogue, 1.0, 0.25)
	_type_tween = create_tween()
	_type_tween.tween_property(_line, "visible_ratio", 1.0, maxf(0.6, line.length() * 0.03))
	await _type_tween.finished
	await get_tree().create_timer(hold).timeout
	if my_id == _say_id:
		_fade_to(_dialogue, 0.0, 0.4)


func _show_prompt(text: String) -> void:
	_prompt.text = text
	_fade_to(_prompt, 1.0, 0.4)


func _hide_prompt() -> void:
	_fade_to(_prompt, 0.0, 0.3)


func _fade_to(node: CanvasItem, alpha: float, duration: float) -> Tween:
	if node.has_meta("fade_tween"):
		var old: Tween = node.get_meta("fade_tween")
		if old and old.is_valid():
			old.kill()
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", alpha, duration)
	node.set_meta("fade_tween", tween)
	return tween


func _move_echo(x: float) -> void:
	var tween := create_tween()
	tween.tween_property(echo, "global_position:x", x, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _wait_until(condition: Callable) -> void:
	while not condition.call():
		await get_tree().process_frame


func _poly(points: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	return p


func _radial_texture() -> GradientTexture2D:
	if _radial == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_radial = GradientTexture2D.new()
		_radial.gradient = gradient
		_radial.fill = GradientTexture2D.FILL_RADIAL
		_radial.fill_from = Vector2(0.5, 0.5)
		_radial.fill_to = Vector2(1.0, 0.5)
		_radial.width = 128
		_radial.height = 128
	return _radial


func _mono_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	return font
