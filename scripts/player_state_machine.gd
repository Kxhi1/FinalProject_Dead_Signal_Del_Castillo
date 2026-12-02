extends Node
class_name PlayerStateMachine
## Player states and the rules for moving between them. It holds no timing of its own: the player
## and DashComponent decide when a state begins, this node only validates the transition and reports it.
##
## Rules:
##   - DEATH is terminal: nothing interrupts the death animation.
##   - DASH_STARTUP / DASH_ACTIVE / DASH_RECOVERY are owned by DashComponent; the player mirrors its
##     phase into this state machine and freezes normal movement while they are active.
##   - HURT blocks movement input, attacks and dashes until the hurt timer runs out.
##   - Only IDLE and RUN may begin a dash (ground-only for now), so attacking cannot be cancelled.
##   - WALL_CLIMB is entered while clinging to a wall with the wall-climb ability.

signal state_changed(state: int, previous: int)

enum State { IDLE, RUN, DASH_STARTUP, DASH_ACTIVE, DASH_RECOVERY, JUMP, FALL, HURT, DEATH, WALL_CLIMB }

const DASH_STATES: Array[State] = [State.DASH_STARTUP, State.DASH_ACTIVE, State.DASH_RECOVERY]

var state: State = State.IDLE
var previous: State = State.IDLE


func set_state(new_state: State) -> void:
	if new_state == state:
		return
	if state == State.DEATH:
		return  # the death animation always finishes
	previous = state
	state = new_state
	state_changed.emit(state, previous)


## Force a state, for a respawn or a scene reset. The only way out of DEATH.
func reset(new_state: State = State.IDLE) -> void:
	previous = state
	state = new_state
	state_changed.emit(state, previous)


func is_dashing() -> bool:
	return state in DASH_STATES


func is_dead() -> bool:
	return state == State.DEATH


func is_hurt() -> bool:
	return state == State.HURT


## States in which walking, jumping, attacking or dashing input is ignored.
func blocks_input() -> bool:
	return state in [State.HURT, State.DEATH] or is_dashing()


## States from which a dash may begin (attacks are checked by the player).
func can_begin_dash() -> bool:
	return state == State.IDLE or state == State.RUN


func state_name() -> String:
	return State.keys()[state]
