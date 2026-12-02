extends SceneTree
## Temporary harness: grab, climb up/down, let go, wall jump, and dash blocking on a wall.

var player: CharacterBody2D
var results: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	results.append("%s %s %s" % ["PASS" if ok else "FAIL", name, detail])
	print(results[-1])


func _block(pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	cs.shape = rect
	cs.position = pos + size * 0.5
	body.add_child(cs)
	root.add_child(body)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	_block(Vector2(-400, 0), Vector2(3000, 80))   # ground, top at y = 0
	_block(Vector2(300, -360), Vector2(40, 360))  # wall, left face at x = 300

	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(250, 0)
	root.add_child(player)
	player.controls_locked = false
	await _frames(30)
	_check("stands_on_floor", player.is_on_floor())

	# Grab the wall by walking into it.
	Input.action_press("ui_right")
	await _frames(40)
	_check("grabs_wall", player._climbing, "x=%.1f" % player.position.x)
	_check("state_wall_climb", player.get_node("StateMachine").state == 9)
	_check("dash_blocked_on_wall", not player.get_node("StateMachine").can_begin_dash())

	# Climb up.
	var y_before: float = player.position.y
	Input.action_press("ui_up")
	await _frames(40)
	Input.action_release("ui_up")
	var climbed: float = y_before - player.position.y
	_check("climbs_up", climbed > 30.0, "dy=%.1f" % climbed)
	_check("stays_clinging", player._climbing)

	# Climb down.
	var y_top: float = player.position.y
	Input.action_press("ui_down")
	await _frames(25)
	Input.action_release("ui_down")
	_check("climbs_down", player.position.y > y_top + 15.0, "dy=%.1f" % (player.position.y - y_top))

	# Wall jump away from the wall.
	Input.action_release("ui_right")
	await _frames(2)
	Input.action_press("ui_accept")
	await _frames(2)
	Input.action_release("ui_accept")
	await _frames(2)
	_check("wall_jump_leaves_wall", not player._climbing and player.velocity.x < -100.0, "vx=%.1f" % player.velocity.x)
	await _frames(60)

	# Letting go by pressing away also drops the player.
	player.position = Vector2(250, 0)
	player.velocity = Vector2.ZERO
	await _frames(30)
	Input.action_press("ui_right")
	await _frames(30)
	var grabbed_again: bool = player._climbing
	Input.action_release("ui_right")
	Input.action_press("ui_left")
	await _frames(12)
	Input.action_release("ui_left")
	_check("press_away_releases", grabbed_again and not player._climbing)

	# Height above the wall top: the climb lets the player reach a ledge it cannot jump to.
	var failed := 0
	for r in results:
		if r.begins_with("FAIL"):
			failed += 1
	print("RESULT %d passed, %d failed" % [results.size() - failed, failed])
	quit(0 if failed == 0 else 1)
