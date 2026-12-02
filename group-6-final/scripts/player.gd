extends CharacterBody2D
## Player (Unit). Walk + variable-height jump + melee (light combo, heavy attack) + evasive dash.
## Visuals come from the existing sprite sheet (player_frames.tres on the Sprite node).
## The dash itself lives in DashComponent, states live in PlayerStateMachine; this script moves the
## body, decides which state is current, and drives the animation.
##
## Controls:
##   Move            A / D or Arrow keys
##   Jump            Space (also W / Up); hold for a higher jump
##   Light attack    J or Left Click   (3-hit combo; press again during or just after a swing)
##   Heavy attack    K or Right Click  (slower, stronger, has a cooldown)
##   Dash            Shift             (0.10 s startup, 0.38 s travel, 0.17 s recovery)

signal jumped
signal attacked(anim: String)
signal dashed(direction: float)
signal weapon_equipped
signal died

## Tutorial gating: the player starts unarmed. The tutorial unlocks these step by step.
@export var has_weapon := false
@export var heavy_unlocked := false
@export var dash_unlocked := false
## Set true by cutscenes / the tutorial to freeze player input.
var controls_locked := false
var on_elevator := false

@export var speed := 210.0
@export var walk_speed := 125.0
@export var ground_accel := 1800.0
@export var ground_decel := 2200.0
@export var air_accel := 1100.0
@export var coyote_time := 0.11
@export var jump_buffer_time := 0.12
@export var jump_velocity := -440.0
@export var gravity := 980.0
@export var max_health := 100.0
## Seconds before the heavy attack can be used again.
@export var heavy_cooldown := 2.5
## Seconds after a hit finishes during which pressing attack continues the combo.
@export var combo_window := 0.5
## How long a hit stuns the player; no input and no dash until it ends.
@export var hurt_duration := 0.35
@export var hurt_knockback := 150.0
## Weakened state (Area 1 opening): damaged core and a lower jump until healed.
@export var weakened_jump_mult := 0.85

@export_group("Wall climbing")
## Hold toward a wall to cling to it, W/S to climb up and down, jump to kick away from it.
@export var wall_climb_unlocked := true
@export var wall_climb_speed := 120.0
## Sideways push of the wall jump, and its upward speed.
@export var wall_jump_push := 260.0
@export var wall_jump_velocity := -400.0
## After letting go or wall-jumping, this long before a wall can be grabbed again.
@export var wall_grab_cooldown := 0.15

const COMBO := ["attack1", "attack2", "attack3"]
const HEAVY := "heavy"

## How long each attack lasts, in seconds (the sprite animations use the same timings).
const DURATION := {"attack1": 0.36, "attack2": 0.30, "attack3": 0.30, "heavy": 0.6}
## Damage per hit (GDD starting values). Used by the hit detection once enemies exist.
const DAMAGE := {"attack1": 10.0, "attack2": 10.0, "attack3": 10.0, "heavy": 25.0}

## Slash effect drawn in front of the player (mirrored when facing left).
const HIT_FX := {
	"attack1": {"arc": [-60.0, 40.0], "radius": 38.0, "width": 4.0, "tint": Color(1, 1, 1), "delay": 0.06, "lunge": 60.0, "shake": 0.0},
	"attack2": {"arc": [-130.0, -10.0], "radius": 38.0, "width": 4.0, "tint": Color(0.8, 0.95, 1.0), "delay": 0.05, "lunge": 60.0, "shake": 0.0},
	"attack3": {"arc": [-75.0, 75.0], "radius": 52.0, "width": 7.0, "tint": Color(1.0, 0.75, 0.55), "delay": 0.08, "lunge": 160.0, "shake": 3.0},
	"heavy": {"arc": [-95.0, 65.0], "radius": 58.0, "width": 9.0, "tint": Color(1.0, 0.55, 0.4), "delay": 0.2, "lunge": 110.0, "shake": 3.5},
}
const FX_CENTER := Vector2(0, -26)
const FX_FADE := 0.18
const LUNGE_DECAY := 700.0
const HURT_FRICTION := 900.0
const AIR_DRAG := 90.0

var health := 100.0
var _repair_was_held := false
var memory_fragments := 0
var damage_mult := 1.0
var regen_rate := 0.0
## Remaining cooldown (seconds) of the heavy attack. 0 = ready. The HUD reads this.
var heavy_cd_left := 0.0
## True while the dash's invulnerability window is open; take_damage() ignores damage then.
var invincible := false
## Read by the enemies to stop chasing a dead player.
var dead := false
## True while the player is weakened (slower, dimmer). Set by the tutorial; cleared by set_weakened(false).
var weakened := false

## True while the intro cutscene / wake-up pose is overriding the player's sprite animation.
var cutscene_pose := false
## Developer cheat mode flags (toggled via Ctrl+Space+Enter -> "god").
var god_mode := false
var fly_mode := false

var _hurt_time := 0.0
var _jump_was_held := false
var _attack_was_held := false
var _heavy_was_held := false
var _dash_was_held := false
var _attacking := false
var _attack_anim := ""
var _attack_time := 0.0
var _combo_index := -1
var _combo_queued := false
var _combo_timer := 0.0
var _lunge := 0.0
var _facing := 1.0
var _climbing := false
var _wall_dir := 1.0
var _wall_lock := 0.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _was_on_floor := true
var _land_timer := 0.0
var _drop_through_timer := 0.0
var _fx: Line2D
var _fx_tween: Tween
var _flash_tween: Tween
var _cam_base := Vector2.ZERO

@onready var body: Node2D = $Body
@onready var weapon: Node2D = $Body/Weapon
@onready var sprite: AnimatedSprite2D = $Sprite
@onready var dash: DashComponent = $DashComponent
@onready var states: PlayerStateMachine = $StateMachine


func _ready() -> void:
	health = max_health
	weapon.visible = has_weapon
	_fx = Line2D.new()
	_fx.name = "SlashFx"
	_fx.z_index = 1
	_fx.visible = false
	_fx.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_fx.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_fx)
	var cam := get_node_or_null("Camera") as Camera2D
	if cam:
		_cam_base = cam.offset
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")


func _physics_process(delta: float) -> void:
	if fly_mode and not controls_locked:
		var fx := _read_move_axis()
		var fy := float(Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down")) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"))
		velocity = Vector2(fx, fy).normalized() * 480.0
		if fx != 0.0:
			_facing = signf(fx)
		global_position += velocity * delta
		_update_animation()
		return

	var on_floor_now := is_on_floor()
	if on_floor_now:
		_coyote_timer = coyote_time
		if not _was_on_floor and velocity.y >= 0.0:
			_land_timer = 0.12
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y += gravity * delta
	_was_on_floor = on_floor_now

	if _land_timer > 0.0:
		_land_timer = maxf(_land_timer - delta, 0.0)
	if _drop_through_timer > 0.0:
		_drop_through_timer = maxf(_drop_through_timer - delta, 0.0)
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	heavy_cd_left = maxf(heavy_cd_left - delta, 0.0)
	if _hurt_time > 0.0:
		_hurt_time = maxf(_hurt_time - delta, 0.0)
	if not _attacking and _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_index = -1
	if _attacking:
		_attack_time -= delta
		if _attack_time <= 0.0:
			_on_attack_finished()

	dash.tick(delta)
	invincible = dash.is_invulnerable()
	if not controls_locked and not dead:
		var repair_held := Input.is_physical_key_pressed(KEY_R)
		if repair_held and not _repair_was_held and GameState.repair_kits > 0 and health < max_health:
			GameState.repair_kits -= 1
			health = minf(max_health, health + 40.0)
			AudioManager.play_sfx("heal")
			if sprite:
				sprite.modulate = Color(0.7, 1.25, 0.85)
				create_tween().tween_property(sprite, "modulate", Color(1, 1, 1), 0.3)
		_repair_was_held = repair_held
	if regen_rate > 0.0 and not dead and not weakened and health < max_health:
		health = minf(max_health, health + regen_rate * delta)

	var dir := _read_move_axis()
	_read_attack_input()
	_read_dash_input(dir)
	_update_wall_climb(delta, dir)
	_update_state(dir)

	if controls_locked:
		dir = 0.0
	if _climbing:
		_apply_climb(delta)
	else:
		_apply_movement(delta, dir)
	_apply_jump()
	move_and_slide()
	if dash.is_dashing() and is_on_wall():
		dash.stop_on_wall()
	_update_animation()
	_apply_weak_tint()


# --------------------------------------------------------------------------------------------
# Input
# --------------------------------------------------------------------------------------------

func _read_move_axis() -> float:
	var dir := Input.get_axis("ui_left", "ui_right")
	dir += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	return clampf(dir, -1.0, 1.0)


func _input_blocked() -> bool:
	return controls_locked or dead or _hurt_time > 0.0 or dash.is_dashing()


func _read_attack_input() -> void:
	var blocked := _input_blocked()
	var attack_held := (Input.is_physical_key_pressed(KEY_J) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and not blocked
	if attack_held and not _attack_was_held:
		_try_attack()
	_attack_was_held = attack_held

	var heavy_held := (Input.is_physical_key_pressed(KEY_K) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) and not blocked
	if heavy_held and not _heavy_was_held:
		_try_heavy()
	_heavy_was_held = heavy_held


## Dash presses are buffered for dash_input_buffer seconds, then start as soon as the rules allow.
func _read_dash_input(dir: float) -> void:
	var held := (Input.is_action_pressed("dash") or Input.is_physical_key_pressed(KEY_SHIFT)) and not controls_locked
	if held and not _dash_was_held:
		dash.queue_input()
	_dash_was_held = held
	if not dash.has_buffered_input():
		return
	if not dash_unlocked or dead or _hurt_time > 0.0 or _attacking:
		return
	if not states.can_begin_dash():
		return  # mid-dash, mid-recovery, hurt or dead
	if not dash.can_start(is_on_floor()):
		return  # cooldown running, dash in progress, or airborne with air dash disabled
	var dash_dir := dir if dir != 0.0 else _facing
	if dash.start(dash_dir, is_on_floor()):
		_facing = dash_dir
		_combo_index = -1
		_combo_queued = false
		_combo_timer = 0.0
		AudioManager.play_sfx("dash")
		dashed.emit(dash_dir)


# --------------------------------------------------------------------------------------------
# State + movement
# --------------------------------------------------------------------------------------------

func _update_state(dir: float) -> void:
	if dead:
		states.set_state(PlayerStateMachine.State.DEATH)
		return
	if dash.is_dashing():
		match dash.phase:
			DashComponent.Phase.STARTUP:
				states.set_state(PlayerStateMachine.State.DASH_STARTUP)
			DashComponent.Phase.ACTIVE:
				states.set_state(PlayerStateMachine.State.DASH_ACTIVE)
			DashComponent.Phase.RECOVERY:
				states.set_state(PlayerStateMachine.State.DASH_RECOVERY)
		return
	if _hurt_time > 0.0:
		states.set_state(PlayerStateMachine.State.HURT)
		return
	if _climbing:
		states.set_state(PlayerStateMachine.State.WALL_CLIMB)
		return
	if not is_on_floor():
		states.set_state(PlayerStateMachine.State.JUMP if velocity.y < 0.0 else PlayerStateMachine.State.FALL)
		return
	states.set_state(PlayerStateMachine.State.RUN if (dir != 0.0 or absf(velocity.x) > 18.0) else PlayerStateMachine.State.IDLE)


func _apply_movement(delta: float, dir: float) -> void:
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, HURT_FRICTION * delta)
		return
	if dash.is_dashing():
		velocity.x = dash.velocity_x()
		return
	if _hurt_time > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, HURT_FRICTION * delta)
		return
	if _attacking:
		if is_on_floor():
			velocity.x = _facing * _lunge
			_lunge = move_toward(_lunge, 0.0, LUNGE_DECAY * delta)
		else:
			velocity.x = move_toward(velocity.x, dir * _move_speed(), air_accel * delta)
		return
	if dir != 0.0:
		_facing = signf(dir)
		var accel := ground_accel if is_on_floor() else air_accel
		velocity.x = move_toward(velocity.x, dir * _move_speed(), accel * delta)
	elif is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, ground_decel * delta)
	else:
		# In the air with no input, keep the momentum (wall jumps, running off a ledge).
		velocity.x = move_toward(velocity.x, 0.0, AIR_DRAG * delta)


func _apply_jump() -> void:
	# Drop down through one-way floors/catwalks when holding W + pressing Space.
	var w_held := Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S)
	var space_held := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_action_pressed("ui_accept")
	if w_held and space_held and is_on_floor() and not _climbing and not _input_blocked() and _is_standing_on_one_way():
		_drop_through_timer = 0.22
		set_collision_mask_value(4, false)
		position.y += 3.0
		velocity.y = 40.0
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_jump_was_held = true
		return

	# While clinging or on an elevator, W / Up are contextual controls, so only SPACE jumps.
	var up_or_w := Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W)
	var jump_held := (Input.is_action_pressed("ui_accept") or (up_or_w and not _climbing and not on_elevator)) and not _input_blocked()
	var jump_just_pressed := jump_held and not _jump_was_held
	if jump_just_pressed:
		_jump_buffer_timer = jump_buffer_time
	if jump_just_pressed and _climbing:
		# Kick away from the wall.
		_climbing = false
		_wall_lock = wall_grab_cooldown
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		velocity = Vector2(-_wall_dir * wall_jump_push, wall_jump_velocity)
		AudioManager.play_sfx("jump")
		jumped.emit()
	elif _jump_buffer_timer > 0.0 and (is_on_floor() or _coyote_timer > 0.0) and not _attacking:
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0
		velocity.y = jump_velocity * (weakened_jump_mult if weakened else 1.0)
		AudioManager.play_sfx("jump")
		jumped.emit()
	elif not jump_held and velocity.y < -140.0:
		velocity.y = -140.0
	_jump_was_held = jump_held


func _is_standing_on_one_way() -> bool:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is CollisionObject2D and (collider.collision_layer & 8) != 0:
			return true
	return false


func _move_speed() -> float:
	return walk_speed if weakened else speed


# --------------------------------------------------------------------------------------------
# Wall climbing
# --------------------------------------------------------------------------------------------

## Grabs a wall when holding toward it, and lets go when the player presses away, jumps, lands,
## is hit, dies or the ability is off. `_climbing` drives the WALL_CLIMB state and the movement.
func _update_wall_climb(delta: float, dir: float) -> void:
	if _wall_lock > 0.0:
		_wall_lock = maxf(_wall_lock - delta, 0.0)
	if not wall_climb_unlocked or dead or controls_locked or _hurt_time > 0.0 or dash.is_dashing() or _attacking:
		_climbing = false
		return
	if not is_on_wall():
		_climbing = false
		return
	var wall_dir := -signf(get_wall_normal().x)
	if _climbing:
		if dir != 0.0 and signf(dir) == -wall_dir:
			# Pressed away from the wall: let go.
			_climbing = false
			_wall_lock = wall_grab_cooldown
			return
		_wall_dir = wall_dir
		_facing = wall_dir
		return
	if _wall_lock > 0.0:
		return
	if dir != 0.0 and signf(dir) == wall_dir:
		_climbing = true
		_wall_dir = wall_dir
		_facing = wall_dir
		velocity = Vector2.ZERO


## While clinging there is no gravity: W/Up climbs, S/Down descends, neither holds position.
func _apply_climb(delta: float) -> void:
	_facing = _wall_dir
	velocity.x = 0.0
	var up := Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W)
	var down := Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S)
	var vertical := float(down) - float(up)
	if vertical != 0.0:
		velocity.y = vertical * wall_climb_speed
	else:
		velocity.y = move_toward(velocity.y, 0.0, 1600.0 * delta)


## Abilities the world can ask about (SectionExit gates use these names).
func has_ability(ability: String) -> bool:
	match ability:
		"dash":
			return dash_unlocked
		"wall_climb":
			return wall_climb_unlocked
	return false


func unlock_ability(ability: String) -> void:
	match ability:
		"dash":
			dash_unlocked = true
		"wall_climb":
			wall_climb_unlocked = true


# --------------------------------------------------------------------------------------------
# Attacks
# --------------------------------------------------------------------------------------------

func _try_attack() -> void:
	if not has_weapon or dash.is_dashing() or _hurt_time > 0.0 or dead:
		return
	if _attacking:
		# Mid-attack: queue the next hit of the combo (the heavy attack can't be chained into).
		if _attack_anim in COMBO:
			_combo_queued = true
		return
	# Not mid-attack: continue the combo if we're still inside the combo window, else start over.
	var next := 0
	if _combo_timer > 0.0 and _combo_index >= 0 and _combo_index < COMBO.size() - 1:
		next = _combo_index + 1
	_combo_index = next
	_combo_timer = 0.0
	_combo_queued = false
	_attacking = true
	_play_attack(COMBO[_combo_index])


func _try_heavy() -> void:
	if not has_weapon or not heavy_unlocked or _attacking or heavy_cd_left > 0.0:
		return
	if dash.is_dashing() or _hurt_time > 0.0 or dead:
		return
	_combo_index = -1
	_combo_queued = false
	_combo_timer = 0.0
	_attacking = true
	heavy_cd_left = heavy_cooldown
	_play_attack(HEAVY)


## Starts an attack and fires its effects: slash arc, forward lunge, camera shake, and melee hit check.
func _play_attack(anim: String) -> void:
	_attack_anim = anim
	_attack_time = DURATION[anim]
	AudioManager.play_sfx("heavy" if anim == "heavy" else "slash")
	attacked.emit(anim)
	var cfg: Dictionary = HIT_FX[anim]
	_lunge = cfg["lunge"]
	if cfg["shake"] > 0.0:
		_shake_camera(cfg["shake"])
	_spawn_slash(anim, cfg)
	_check_melee_hit(anim, cfg)


func _check_melee_hit(anim: String, cfg: Dictionary) -> void:
	var delay: float = cfg["delay"]
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if not _attacking or _attack_anim != anim:
			return
	var space := get_world_2d().direct_space_state
	var shape := RectangleShape2D.new()
	var reach: float = cfg["radius"] + 28.0
	shape.size = Vector2(reach, 86.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position + Vector2(_facing * (reach * 0.5 + 8.0), -46.0))
	query.collision_mask = 4  # enemies & training dummy
	var hits := space.intersect_shape(query, 8)
	var hit_bodies: Array = []
	for h in hits:
		var b: Object = h.get("collider")
		if b and not (b in hit_bodies) and b.has_method("take_hit"):
			hit_bodies.append(b)
			b.take_hit(DAMAGE[anim] * damage_mult, global_position.x, anim == HEAVY)


func _on_attack_finished() -> void:
	var finished := _attack_anim
	if finished in COMBO and _combo_queued and _combo_index < COMBO.size() - 1:
		_combo_index += 1
		_combo_queued = false
		_play_attack(COMBO[_combo_index])
		return
	_attacking = false
	_attack_anim = ""
	_combo_queued = false
	if finished in COMBO and _combo_index < COMBO.size() - 1:
		_combo_timer = combo_window  # keep _combo_index so the next press continues the combo
	else:
		_combo_index = -1
		_combo_timer = 0.0


func _spawn_slash(anim: String, cfg: Dictionary) -> void:
	var delay: float = cfg["delay"]
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		# The attack may have ended or changed during the delay.
		if not _attacking or _attack_anim != anim:
			return
	var arc: Array = cfg["arc"]
	var radius: float = cfg["radius"]
	var points := PackedVector2Array()
	for i in 13:
		var angle := deg_to_rad(lerpf(arc[0], arc[1], i / 12.0))
		points.append(FX_CENTER + Vector2(cos(angle) * _facing, sin(angle)) * radius)
	_fx.points = points
	_fx.width = cfg["width"]
	_fx.default_color = cfg["tint"]
	_fx.modulate.a = 1.0
	_fx.visible = true
	if _fx_tween:
		_fx_tween.kill()
	_fx_tween = create_tween()
	_fx_tween.tween_property(_fx, "modulate:a", 0.0, FX_FADE)
	_fx_tween.tween_callback(func() -> void: _fx.visible = false)


func _shake_camera(strength: float) -> void:
	if not GameState.screen_shake_enabled:
		return
	var cam := get_node_or_null("Camera") as Camera2D
	if cam == null:
		return
	var tween := create_tween()
	for i in 4:
		tween.tween_property(cam, "offset", _cam_base + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength, 0.025)
	tween.tween_property(cam, "offset", _cam_base, 0.04)


# --------------------------------------------------------------------------------------------
# Damage, hurt and death
# --------------------------------------------------------------------------------------------

## Called by enemies (and later projectiles). Ignored during the dash invulnerability window.
func take_damage(amount: float, from_x: float) -> void:
	if dead or god_mode:
		return
	invincible = dash.is_invulnerable()
	if invincible:
		return
	health = maxf(health - amount, 0.0)
	if health <= 0.0:
		_die()
		return
	dash.interrupt()  # a hit cancels the dash: no dashing out of a hurt animation
	_hurt_time = hurt_duration
	_attacking = false
	_attack_anim = ""
	_combo_index = -1
	_combo_queued = false
	_combo_timer = 0.0
	var dir := signf(global_position.x - from_x)
	if dir == 0.0:
		dir = -_facing
	velocity.x = dir * hurt_knockback
	if is_on_floor():
		velocity.y = -140.0
	states.set_state(PlayerStateMachine.State.HURT)
	_flash(Color(2.0, 1.4, 1.4))


## A dash does not survive the player's death; the death animation is never interrupted.
func _die() -> void:
	if dead:
		return
	dead = true
	health = 0.0
	_hurt_time = 0.0
	dash.interrupt()
	invincible = false
	_attacking = false
	_attack_anim = ""
	velocity.x = 0.0
	states.set_state(PlayerStateMachine.State.DEATH)
	died.emit()


func _flash(tint: Color) -> void:
	if sprite == null:
		return
	if _flash_tween:
		_flash_tween.kill()
	sprite.modulate = tint
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color(1, 1, 1), 0.14)


## Called by the tutorial when the weapon is picked up: unlocks attacking and shows the sword.
func equip_weapon() -> void:
	has_weapon = true
	weapon.visible = true
	weapon_equipped.emit()


## Restores health (used by the repair pickup). Never exceeds max_health.
func heal(amount: float) -> void:
	if dead:
		return
	health = minf(health + amount, max_health)


func add_memory_fragment(amount: int) -> void:
	memory_fragments += amount


func apply_upgrades(dmg_mult: float, spd_mult: float, heavy_mult: float, dash_mult: float, bonus_hp: float, regen: float) -> void:
	damage_mult = dmg_mult
	speed = 210.0 * spd_mult
	heavy_cooldown = 2.5 * heavy_mult
	var prev_max := max_health
	max_health = 100.0 + bonus_hp
	if max_health > prev_max and not weakened:
		health = max_health
	else:
		health = minf(health, max_health)
	regen_rate = regen
	if dash:
		dash.dash_cooldown = 0.85 * dash_mult


## The weakened state: damaged core, slower walk, lower jump, dim flickering body.
func set_weakened(value: bool) -> void:
	weakened = value
	if not value and sprite != null:
		sprite.modulate = Color(1, 1, 1)


func _apply_weak_tint() -> void:
	if not weakened or sprite == null:
		return
	if _flash_tween and _flash_tween.is_running():
		return  # let a hit flash play over the tint
	var flicker := 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.02)
	sprite.modulate = Color(0.62, 0.64, 0.72, flicker)


# --------------------------------------------------------------------------------------------
# Animation
# --------------------------------------------------------------------------------------------

func _update_animation() -> void:
	if sprite == null or sprite.sprite_frames == null or cutscene_pose:
		return
	sprite.flip_h = _facing < 0.0
	var anim := "idle"
	match states.state:
		PlayerStateMachine.State.DEATH:
			anim = "death"
		PlayerStateMachine.State.HURT:
			anim = "hurt"
		PlayerStateMachine.State.DASH_STARTUP:
			anim = "dash_start"
		PlayerStateMachine.State.DASH_ACTIVE:
			anim = "dash"
		PlayerStateMachine.State.DASH_RECOVERY:
			anim = "dash_recovery"
		PlayerStateMachine.State.JUMP:
			anim = "jump"
		PlayerStateMachine.State.FALL:
			anim = "fall"
		PlayerStateMachine.State.WALL_CLIMB:
			# NOTE: the character sheet has no wall-climb frames yet, so the fall pose stands in.
			anim = "fall"
		_:
			if _attacking:
				anim = HEAVY if _attack_anim == HEAVY else _attack_anim
			elif states.state == PlayerStateMachine.State.RUN:
				var spd := absf(velocity.x)
				anim = "walk" if (weakened or spd < 155.0) else "run"
			elif _land_timer > 0.0 and sprite.sprite_frames.has_animation("land"):
				anim = "land"
	if not sprite.sprite_frames.has_animation(anim):
		return
	if anim in ["walk", "run"]:
		sprite.speed_scale = clampf(absf(velocity.x) / (walk_speed if anim == "walk" else speed), 0.65, 1.25)
	else:
		sprite.speed_scale = 1.0
	if sprite.animation != anim:
		sprite.play(anim)
	elif not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(anim):
		sprite.play(anim)
