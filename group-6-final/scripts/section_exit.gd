extends Area2D
## Doorway between two sections: a gap at the edge of a room. Walking into it fades to the target
## section and places the player at the matching entry marker.
##
## Setup: give the node a CollisionShape2D (a tall, thin rectangle at the room's edge) and set:
##   target_section  id of the section to load (empty = leave the area, e.g. towards the next area)
##   target_entry    name of the Marker2D under the target section's Entries node
##   edge_side       1 = on the right edge of its room, -1 = on the left edge, 0 = no blocker
## While exits are locked (the tutorial does this) a solid blocker beyond the doorway stops the player.
## required_ability is reserved for ability gates (wall climb, etc.): the exit stays shut until the
## player has it.

@export var target_section := ""
@export var target_entry := "from_left"
@export var edge_side := 1
## Name of a player ability that must be unlocked to use this exit ("" = always open).
@export var required_ability := ""
@export var starts_locked := false

var _blocker_shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # the player
	add_to_group("section_exit")
	_blocker_shape = get_node_or_null("Blocker/CollisionShape2D") as CollisionShape2D
	var area := _area_manager()
	set_locked(starts_locked or (area != null and area.exits_locked))


## Checked every physics frame (not just on "entered") so an exit that unlocks, or a transition cooldown
## that ends, while the player is already standing in the doorway still works.
func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			_try_use(body)
			return


## Locks or unlocks the doorway (the blocker becomes solid while locked).
func set_locked(value: bool) -> void:
	if _blocker_shape:
		_blocker_shape.set_deferred("disabled", not value)


func _try_use(body: Node2D) -> void:
	if required_ability != "" and not _player_has_ability(body):
		return
	var area := _area_manager()
	if area == null:
		return
	if target_section == "":
		area.exit_area(target_entry)
	else:
		area.go_to(target_section, target_entry)


func _player_has_ability(player: Node) -> bool:
	return player.has_method("has_ability") and player.has_ability(required_ability)


func _area_manager() -> Node:
	return get_tree().get_first_node_in_group("area_manager")


