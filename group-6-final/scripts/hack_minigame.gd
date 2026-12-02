extends CanvasLayer
## Hack Mode mini-game (GDD Section II & V):
## Top-down arena in the style of 9S in NieR: Automata:
##   - Pale grey floor (#D4D2CC)
##   - Orange-red striped cube walls
##   - Dark grey enemy programs & purple orbs
##   - White bullets & circular range ring around player
##   - 3 hits = fail; destroy all enemy nodes = success!

signal completed(success: bool)

const ARENA_SIZE := Vector2(680, 480)
const PLAYER_SPEED := 230.0
const FIRE_COOLDOWN := 0.14
const RANGE_RADIUS := 210.0

var _arena: Control
var _player_pos := Vector2(340, 390)
var _player_aim := Vector2(0, -1)
var _hp := 3
var _fire_cd := 0.0
var _invuln := 0.0
var _active := true
var _bullets: Array = []        # {pos: Vector2, vel: Vector2, enemy: bool}
var _enemies: Array = []        # {pos: Vector2, hp: int, max_hp: int, cd: float, angle: float, orb: bool}
var _blocks: Array[Rect2] = []
var _hud_label: Label
var _canvas: Control


func _ready() -> void:
	layer = 80
	add_to_group("hack_minigame_active")
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_arena = Control.new()
	_arena.custom_minimum_size = ARENA_SIZE
	center.add_child(_arena)

	_canvas = Control.new()
	_canvas.custom_minimum_size = ARENA_SIZE
	_canvas.draw.connect(_on_draw_arena)
	_arena.add_child(_canvas)

	_hud_label = Label.new()
	_hud_label.position = Vector2(14, 10)
	_hud_label.add_theme_font_size_override("font_size", 15)
	_hud_label.add_theme_color_override("font_color", Color(0.18, 0.18, 0.2))
	_arena.add_child(_hud_label)

	_blocks = [
		Rect2(140, 140, 64, 64),
		Rect2(476, 140, 64, 64),
		Rect2(308, 250, 64, 64),
	]
	_enemies = [
		{"pos": Vector2(340, 105), "hp": 10, "max_hp": 10, "cd": 0.9, "angle": 0.0, "orb": false},
		{"pos": Vector2(120, 90), "hp": 6, "max_hp": 6, "cd": 1.3, "angle": 1.2, "orb": true},
		{"pos": Vector2(560, 90), "hp": 6, "max_hp": 6, "cd": 1.5, "angle": 2.4, "orb": true},
	]
	_update_hud()


func _process(delta: float) -> void:
	if not _active:
		return
	if _invuln > 0.0:
		_invuln -= delta
	if _fire_cd > 0.0:
		_fire_cd -= delta

	# Movement (WASD / Arrows)
	var move := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right")) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left")),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down")) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"))
	)
	if move.length() > 0.0:
		move = move.normalized()
		_player_aim = move
		var next := _player_pos + move * PLAYER_SPEED * delta
		next.x = clampf(next.x, 18.0, ARENA_SIZE.x - 18.0)
		next.y = clampf(next.y, 18.0, ARENA_SIZE.y - 18.0)
		if not _hits_block(next, 12.0):
			_player_pos = next

	# Shoot (Space / J / Left Click)
	var firing := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_J) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if firing and _fire_cd <= 0.0:
		_fire_cd = FIRE_COOLDOWN
		var aim := _player_aim
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var mp := _canvas.get_local_mouse_position()
			if mp.distance_to(_player_pos) > 4.0:
				aim = (mp - _player_pos).normalized()
				_player_aim = aim
		_bullets.append({"pos": _player_pos + aim * 14.0, "vel": aim * 440.0, "enemy": false, "origin": _player_pos})

	# Enemy AI & firing
	for e in _enemies:
		e["angle"] += delta * (1.8 if e["orb"] else 0.9)
		if e["orb"]:
			var to_p: Vector2 = (_player_pos - e["pos"]).normalized()
			e["pos"] += to_p * 42.0 * delta
		e["cd"] -= delta
		if e["cd"] <= 0.0:
			if e["orb"]:
				e["cd"] = 1.4
				for k in 4:
					var a: float = e["angle"] + k * TAU * 0.25
					_bullets.append({"pos": e["pos"], "vel": Vector2(cos(a), sin(a)) * 140.0, "enemy": true})
			else:
				e["cd"] = 1.1
				for k in 6:
					var a: float = e["angle"] + k * TAU / 6.0
					_bullets.append({"pos": e["pos"], "vel": Vector2(cos(a), sin(a)) * 165.0, "enemy": true})

	# Update bullets
	for i in range(_bullets.size() - 1, -1, -1):
		var b: Dictionary = _bullets[i]
		b["pos"] += b["vel"] * delta
		var bp: Vector2 = b["pos"]
		if bp.x < 0 or bp.x > ARENA_SIZE.x or bp.y < 0 or bp.y > ARENA_SIZE.y or _hits_block(bp, 4.0):
			_bullets.remove_at(i)
			continue
		if not b["enemy"]:
			if bp.distance_to(b["origin"]) > RANGE_RADIUS:
				_bullets.remove_at(i)
				continue
			var hit_e := false
			for ei in range(_enemies.size() - 1, -1, -1):
				var e: Dictionary = _enemies[ei]
				if bp.distance_to(e["pos"]) < 18.0:
					e["hp"] -= 1
					hit_e = true
					if e["hp"] <= 0:
						_enemies.remove_at(ei)
					break
			if hit_e:
				_bullets.remove_at(i)
		else:
			if _invuln <= 0.0 and bp.distance_to(_player_pos) < 12.0:
				_bullets.remove_at(i)
				_hp -= 1
				_invuln = 0.8
				_update_hud()
				if _hp <= 0:
					_finish(false)
					return

	if _enemies.is_empty():
		_finish(true)
		return
	_update_hud()
	_canvas.queue_redraw()


func _hits_block(p: Vector2, r: float) -> bool:
	for blk in _blocks:
		if blk.grow(r).has_point(p):
			return true
	return false


func _update_hud() -> void:
	_hud_label.text = "HACK MODE  |  INTEGRITY: %d/3  |  NODES LEFT: %d   [WASD: Move | SPACE/J: Fire]" % [_hp, _enemies.size()]


func _finish(ok: bool) -> void:
	_active = false
	AudioManager.play_sfx("hack_ok" if ok else "hack_fail")
	completed.emit(ok)
	queue_free()


func _on_draw_arena() -> void:
	# Pale grey floor (NieR: Automata style)
	_canvas.draw_rect(Rect2(Vector2.ZERO, ARENA_SIZE), Color(0.84, 0.83, 0.80))
	# Subtle grid
	for x in range(0, int(ARENA_SIZE.x), 40):
		_canvas.draw_line(Vector2(x, 0), Vector2(x, ARENA_SIZE.y), Color(0.76, 0.75, 0.72), 1.0)
	for y in range(0, int(ARENA_SIZE.y), 40):
		_canvas.draw_line(Vector2(0, y), Vector2(ARENA_SIZE.x, y), Color(0.76, 0.75, 0.72), 1.0)
	# Orange-red striped cube walls
	for blk in _blocks:
		_canvas.draw_rect(blk, Color(0.86, 0.34, 0.22))
		for s in range(0, int(blk.size.y), 10):
			_canvas.draw_line(Vector2(blk.position.x, blk.position.y + s), Vector2(blk.end.x, blk.position.y + s), Color(0.45, 0.14, 0.10), 3.0)
	# Range ring around player
	_canvas.draw_arc(_player_pos, RANGE_RADIUS, 0.0, TAU, 48, Color(0.3, 0.3, 0.32, 0.35), 1.5)
	# Enemies
	for e in _enemies:
		var ep: Vector2 = e["pos"]
		if e["orb"]:
			_canvas.draw_circle(ep, 14.0, Color(0.52, 0.25, 0.72))
			_canvas.draw_circle(ep, 7.0, Color(0.85, 0.65, 1.0))
		else:
			_canvas.draw_rect(Rect2(ep - Vector2(16, 16), Vector2(32, 32)), Color(0.22, 0.22, 0.25))
			_canvas.draw_rect(Rect2(ep - Vector2(7, 7), Vector2(14, 14)), Color(0.9, 0.35, 0.22))
	# Bullets
	for b in _bullets:
		var col := Color(0.55, 0.2, 0.75) if b["enemy"] else Color(1.0, 1.0, 1.0)
		_canvas.draw_circle(b["pos"], 5.0 if b["enemy"] else 4.0, col)
	# Player triangle
	if int(_invuln * 12) % 2 == 0:
		var fwd := _player_aim
		var side := Vector2(-fwd.y, fwd.x)
		var pts := PackedVector2Array([_player_pos + fwd * 14.0, _player_pos - fwd * 10.0 + side * 9.0, _player_pos - fwd * 10.0 - side * 9.0])
		_canvas.draw_colored_polygon(pts, Color(0.15, 0.16, 0.18))
