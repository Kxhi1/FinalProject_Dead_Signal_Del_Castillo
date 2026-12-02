extends Node
class_name DashComponent
## Blasphemous-style evasive dash in three phases: startup, active travel and recovery.
## Owns dash timing, the locked direction, cooldown, input buffer and the invulnerability window.
## It never moves the body itself: player.gd asks for the horizontal speed and calls move_and_slide().
##
## Distance: the active phase travels dash_speed * dash_duration (450 * 0.38 ~= 171 px), which is the
## dash_distance target. The startup ramp and the recovery slide add a small drift on top of that.

signal dash_started(direction: float)
signal phase_changed(phase: int)
signal dash_ended
signal invulnerability_changed(active: bool)

enum Phase { NONE, STARTUP, ACTIVE, RECOVERY }

@export_group("Timing")
## Seconds of crouching anticipation; movement starts here and ramps up.
@export var dash_startup_duration := 0.10
## Seconds of fast, constant-speed travel.
@export var dash_duration := 0.38
## Seconds of standing back up; velocity fades out and no new dash may start.
@export var dash_recovery_duration := 0.17

@export_group("Movement")
## Horizontal speed during the active phase.
@export var dash_speed := 450.0
## Target travel of the active phase, in pixels: dash_speed * dash_duration.
@export var dash_distance := 170.0

@export_group("Rules")
## Seconds after a dash starts before another one may start.
@export var dash_cooldown := 0.85
## How long the player ignores damage, counted from the start of the active phase.
@export var dash_invulnerability_duration := 0.30
## A dash pressed up to this long before it becomes available still happens.
@export var dash_input_buffer := 0.12
## Air dash is off for the first implementation.
@export var air_dash_enabled := false

var phase: Phase = Phase.NONE
## Direction of the current dash. Locked at startup and never changes until the dash ends.
var direction := 1.0

var _phase_time := 0.0
var _cooldown_left := 0.0
var _buffer_left := 0.0
var _invulnerability_left := 0.0
var _wall_blocked := false


func _ready() -> void:
	set_physics_process(false)  # ticked by the player so the order is explicit


func total_duration() -> float:
	return dash_startup_duration + dash_duration + dash_recovery_duration


func active_distance() -> float:
	return dash_speed * dash_duration


func is_dashing() -> bool:
	return phase != Phase.NONE


func is_invulnerable() -> bool:
	return _invulnerability_left > 0.0


func cooldown_left() -> float:
	return _cooldown_left


func cooldown_fraction() -> float:
	if dash_cooldown <= 0.0:
		return 0.0
	return clampf(_cooldown_left / dash_cooldown, 0.0, 1.0)


## Remember a dash press so it can fire as soon as the dash is allowed again.
func queue_input() -> void:
	_buffer_left = dash_input_buffer


func has_buffered_input() -> bool:
	return _buffer_left > 0.0


func clear_buffer() -> void:
	_buffer_left = 0.0


func can_start(grounded: bool) -> bool:
	if phase != Phase.NONE:
		return false
	if _cooldown_left > 0.0:
		return false
	if not grounded and not air_dash_enabled:
		return false
	return true


## Starts the dash. `dir` is +1 right, -1 left; only the sign is used.
func start(dir: float, grounded: bool) -> bool:
	if not can_start(grounded):
		return false
	direction = 1.0 if dir >= 0.0 else -1.0
	_wall_blocked = false
	_buffer_left = 0.0
	_cooldown_left = dash_cooldown  # arm the cooldown once, at the start
	_enter(Phase.STARTUP)
	dash_started.emit(direction)
	return true


## Called every physics frame by the player, before movement is applied.
func tick(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _buffer_left > 0.0:
		_buffer_left = maxf(_buffer_left - delta, 0.0)
	if _invulnerability_left > 0.0:
		_invulnerability_left = maxf(_invulnerability_left - delta, 0.0)
		if _invulnerability_left <= 0.0:
			invulnerability_changed.emit(false)
	if phase == Phase.NONE:
		return
	_phase_time += delta
	match phase:
		Phase.STARTUP:
			if _phase_time >= dash_startup_duration:
				_enter(Phase.ACTIVE)
		Phase.ACTIVE:
			if _phase_time >= dash_duration:
				_enter(Phase.RECOVERY)
		Phase.RECOVERY:
			if _phase_time >= dash_recovery_duration:
				_finish()


## Horizontal speed this frame. Phase clamped so a long frame cannot overshoot the curve.
func velocity_x() -> float:
	if _wall_blocked:
		return 0.0
	match phase:
		Phase.STARTUP:
			var p := clampf(_phase_time / maxf(dash_startup_duration, 0.001), 0.0, 1.0)
			return direction * dash_speed * p * p
		Phase.ACTIVE:
			return direction * dash_speed
		Phase.RECOVERY:
			var p := clampf(_phase_time / maxf(dash_recovery_duration, 0.001), 0.0, 1.0)
			var remaining := 1.0 - p
			return direction * dash_speed * remaining * remaining
	return 0.0


## The path is blocked: stop travelling, skip straight to recovery, keep the cooldown running.
func stop_on_wall() -> void:
	if phase == Phase.NONE:
		return
	_wall_blocked = true
	if phase != Phase.RECOVERY:
		_enter(Phase.RECOVERY)


## Death and other hard interruptions: the dash is over and the body is not invulnerable.
func interrupt() -> void:
	if phase == Phase.NONE:
		return
	_phase_time = 0.0
	_end_invulnerability()
	phase = Phase.NONE
	phase_changed.emit(phase)
	dash_ended.emit()


func _enter(new_phase: Phase) -> void:
	phase = new_phase
	_phase_time = 0.0
	phase_changed.emit(phase)
	if new_phase == Phase.ACTIVE:
		var window: float = minf(dash_invulnerability_duration, dash_duration)
		if window > 0.0:
			_invulnerability_left = window
			invulnerability_changed.emit(true)
	elif new_phase == Phase.RECOVERY:
		_end_invulnerability()


func _finish() -> void:
	phase = Phase.NONE
	_phase_time = 0.0
	_end_invulnerability()
	phase_changed.emit(phase)
	dash_ended.emit()


func _end_invulnerability() -> void:
	if _invulnerability_left > 0.0:
		_invulnerability_left = 0.0
		invulnerability_changed.emit(false)
