extends CharacterBody2D
## Base enemy: health, detection, a state machine and telegraphed melee attacks (GDD, Opponent AI).
## States: Idle, Patrol, Chase, Windup (telegraph), Attack, Recover (vulnerable), Stagger, Dead.
## Visuals are PLACEHOLDER shapes: subclasses override _build_visual() and _animate() and set their stats
## in _init() (see broken_worker.gd). Enemy stats follow the GDD "Enemy Minion Stats" table.
##
## Combat rules:
##   - A light hit damages and nudges the enemy; it does NOT interrupt an attack wind-up (souls-like trade).
##   - A heavy hit staggers the enemy and interrupts whatever it was doing.
##   - Every attack has a visible wind-up, then a recovery window where the enemy can be punished.
##   - The special skill is used whenever it is off cooldown, otherwise the basic attack. The cooldown
##     starts after the skill resolves.

signal died(enemy: Node2D)

enum State { IDLE, PATROL, CHASE, WINDUP, ATTACK, RECOVER, STAGGER, DEAD }

const ATTACK_ACTIVE_TIME := 0.15
const BAR_WIDTH := 32.0

@export var enemy_name := "Enemy"
@export var max_health := 20.0
@export var patrol_speed := 28.0
@export var chase_speed := 48.0
@export var detection_radius := 220.0
@export var patrol_distance := 70.0
@export var gravity := 980.0
@export var knockback_force := 110.0
@export var stagger_time := 0.5
@export var body_width := 18.0
@export var body_height := 44.0
## Basic attack.
@export var attack_range := 34.0
@export var attack_reach := 36.0
@export var attack_damage := 8.0
@export var attack_windup := 0.55
@export var attack_recover := 0.9
## Special skill (used whenever it is off cooldown).
@export var special_name := "Special"
@export var special_damage := 10.0
@export var special_windup := 0.8
@export var special_cooldown := 2.0
@export var special_recover := 1.1

var health := 0.0
var state := State.IDLE
## A dormant enemy ignores the player until it is woken up (by the tutorial ending, or by being hit).
var dormant := false

var _state_time := 0.0
var _home_x := 0.0
var _patrol_dir := 1.0
var _facing := 1.0
var _special_cd_left := 0.0
var _use_special := false
var _hit_done := false
var _flash_time := 0.0
var _bar_time := 0.0
var _player: Node2D
var _visual: Node2D
var _hitbox: Area2D
var _hitbox_shape: CollisionShape2D
var _collision: CollisionShape2D
var _bar: Node2D
var _bar_fill: ColorRect


func _ready() -> void:
	health = max_health
	collision_layer = 4  # enemies
	collision_mask = 1   # world only: enemies don't push the player
	add_to_group("enemies")
	if max_health >= 200.0:
		add_to_group("boss_enemy")
	_home_x = global_position.x
	_patrol_dir = 1.0 if randf() < 0.5 else -1.0

	_collision = CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = body_width * 0.5
	capsule.height = body_height
	_collision.shape = capsule
	_collision.position = Vector2(0, -body_height * 0.5)
	add_child(_collision)

	_visual = Node2D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_build_visual(_visual)

	_hitbox = Area2D.new()
	_hitbox.name = "AttackHitbox"
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2  # the player
	_hitbox.monitoring = false
	_hitbox_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(attack_reach, body_height * 0.8)
	_hitbox_shape.shape = rect
	_hitbox.add_child(_hitbox_shape)
	add_child(_hitbox)

	_build_bar()
	_player = get_tree().get_first_node_in_group("player")


# --------------------------------------------------------------------------------------------
# Overridable (placeholder visuals)
# --------------------------------------------------------------------------------------------

## Build the placeholder shapes under `root`.
func _build_visual(root: Node2D) -> void:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2(-9, -44), Vector2(9, -44), Vector2(9, 0), Vector2(-9, 0)])
	p.color = Color(0.5, 0.3, 0.22)
	root.add_child(p)


## Pose the placeholder every frame. `progress` is 0..1 through the current state (windup, attack, ...).
func _animate(_current: State, _progress: float) -> void:
	pass


# --------------------------------------------------------------------------------------------
# State machine
# --------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	_special_cd_left = maxf(_special_cd_left - delta, 0.0)
	_state_time += delta
	if _flash_time > 0.0:
		_flash_time -= delta
	if _bar_time > 0.0:
		_bar_time -= delta
		if _bar_time <= 0.0:
			_bar.visible = false

	match state:
		State.IDLE:
			_tick_idle(delta)
		State.PATROL:
			_tick_patrol()
		State.CHASE:
			_tick_chase()
		State.WINDUP:
			velocity.x = 0.0
			if _state_time >= _windup_duration():
				_enter(State.ATTACK)
		State.ATTACK:
			velocity.x = _facing * 40.0
			_check_attack_hit()
			if _state_time >= ATTACK_ACTIVE_TIME:
				_enter(State.RECOVER)
		State.RECOVER:
			velocity.x = 0.0
			if _state_time >= _recover_duration():
				_enter(State.CHASE)
		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if _state_time >= stagger_time:
				_enter(State.CHASE)
		State.DEAD:
			velocity.x = 0.0

	move_and_slide()
	_update_visual()


func _enter(new_state: State) -> void:
	if state == State.ATTACK:
		_hitbox.set_deferred("monitoring", false)
		if _use_special:
			_special_cd_left = special_cooldown  # the cooldown starts after the skill resolves
	state = new_state
	_state_time = 0.0
	if new_state == State.ATTACK:
		_hit_done = false
		_hitbox.position = Vector2(_facing * (attack_reach * 0.5 + body_width * 0.5 - 2.0), -body_height * 0.5)
		_hitbox.monitoring = true


func _tick_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	if dormant:
		return
	if _player_within(detection_radius):
		_enter(State.CHASE)
	elif _state_time > 1.0:
		_enter(State.PATROL)


func _tick_patrol() -> void:
	if dormant:
		_enter(State.IDLE)
		return
	if _player_within(detection_radius):
		_enter(State.CHASE)
		return
	var offset := global_position.x - _home_x
	if absf(offset) > patrol_distance and signf(offset) == _patrol_dir:
		_patrol_dir = -_patrol_dir
	elif is_on_wall():
		_patrol_dir = -_patrol_dir
	_facing = _patrol_dir
	velocity.x = _patrol_dir * patrol_speed


func _tick_chase() -> void:
	if not _player_within(detection_radius * 1.6):
		_enter(State.PATROL)
		return
	var dx := _player.global_position.x - global_position.x
	if dx != 0.0:
		_facing = signf(dx)
	velocity.x = _facing * chase_speed if absf(dx) > attack_range * 0.85 else 0.0
	if absf(dx) <= attack_range and _state_time > 0.3 and is_on_floor():
		_use_special = _special_cd_left <= 0.0
		_enter(State.WINDUP)


func _check_attack_hit() -> void:
	if _hit_done:
		return
	for body in _hitbox.get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(special_damage if _use_special else attack_damage, global_position.x)
			_hit_done = true
			return


func _player_within(radius: float) -> bool:
	if dormant or _player == null or not is_instance_valid(_player) or _player.get("dead"):
		return false
	var d := _player.global_position - global_position
	return absf(d.x) <= radius and absf(d.y) <= 90.0


func _windup_duration() -> float:
	return special_windup if _use_special else attack_windup


func _recover_duration() -> float:
	return special_recover if _use_special else attack_recover


# --------------------------------------------------------------------------------------------
# Taking damage
# --------------------------------------------------------------------------------------------

## Called by the player's attack hitbox. A heavy hit staggers the enemy and interrupts what it was doing.
func take_hit(damage: float, from_x: float, heavy := false) -> void:
	if state == State.DEAD:
		return
	dormant = false
	health -= damage
	AudioManager.play_sfx("hit")
	_flash_time = 0.09
	_show_bar()
	var dir := signf(global_position.x - from_x)
	if dir == 0.0:
		dir = 1.0
	if health <= 0.0:
		_die(dir)
		return
	if heavy:
		_enter(State.STAGGER)
		velocity.x = dir * knockback_force
	elif state in [State.IDLE, State.PATROL]:
		_enter(State.CHASE)
		velocity.x = dir * knockback_force * 0.5
	elif state in [State.CHASE, State.RECOVER]:
		velocity.x = dir * knockback_force * 0.5


## Wake a dormant enemy (the tutorial calls this when it ends).
func wake() -> void:
	dormant = false


func _die(dir: float) -> void:
	state = State.DEAD
	var scrap_reward := 100 if max_health >= 200.0 else maxi(10, int(max_health * 0.4))
	GameState.add_scrap(scrap_reward)
	_hitbox.set_deferred("monitoring", false)
	_collision.set_deferred("disabled", true)
	velocity = Vector2(dir * 60.0, -80.0)
	died.emit(self)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_visual, "modulate:a", 0.0, 0.7)
	tween.tween_property(_visual, "rotation", dir * 1.3, 0.5)
	tween.chain().tween_callback(queue_free)


# --------------------------------------------------------------------------------------------
# Visuals
# --------------------------------------------------------------------------------------------

func _update_visual() -> void:
	_visual.scale.x = _facing
	var tint := Color(1, 1, 1)
	var progress := 0.0
	match state:
		State.WINDUP:
			progress = clampf(_state_time / _windup_duration(), 0.0, 1.0)
			var heat := progress * (0.5 if _use_special else 0.3)
			tint = Color(1.0 + heat, 1.0 - heat * 0.8, 1.0 - heat * 0.8)  # warms up as the hit gets closer
		State.ATTACK:
			progress = clampf(_state_time / ATTACK_ACTIVE_TIME, 0.0, 1.0)
		State.RECOVER:
			progress = clampf(_state_time / _recover_duration(), 0.0, 1.0)
		State.STAGGER:
			progress = clampf(_state_time / stagger_time, 0.0, 1.0)
	if _flash_time > 0.0:
		tint = Color(2.2, 2.2, 2.2)
	if state != State.DEAD:
		_visual.modulate = tint
	_animate(state, progress)


func _build_bar() -> void:
	_bar = Node2D.new()
	_bar.position = Vector2(0, -body_height - 14.0)
	_bar.visible = false
	add_child(_bar)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.7)
	back.position = Vector2(-BAR_WIDTH * 0.5 - 1.0, -1.0)
	back.size = Vector2(BAR_WIDTH + 2.0, 6.0)
	_bar.add_child(back)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(0.82, 0.36, 0.32)
	_bar_fill.position = Vector2(-BAR_WIDTH * 0.5, 0.0)
	_bar_fill.size = Vector2(BAR_WIDTH, 4.0)
	_bar.add_child(_bar_fill)


func _show_bar() -> void:
	_bar.visible = true
	_bar_time = 3.0
	_bar_fill.size.x = BAR_WIDTH * clampf(health / max_health, 0.0, 1.0)
