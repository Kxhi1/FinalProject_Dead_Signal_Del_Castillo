extends CanvasLayer
## Minimal HUD (placeholder look): a health bar plus a cooldown indicator for the heavy attack.
## The tutorial reveals each element when it becomes relevant; call reveal_all() for free roam.
## A cooldown bar fills up while the skill recharges and turns bright when it is ready to use.

const BAR_WIDTH := 220.0
const BAR_HEIGHT := 14.0
const BAR_X := 62.0
const CIRCLE_SIZE := 44.0
const READY_COLOR := Color(0.82, 0.72, 0.42)
const CHARGING_COLOR := Color(0.42, 0.38, 0.27)
const DASH_READY_COLOR := Color(0.45, 0.86, 1.0)
const DASH_CHARGING_COLOR := Color(0.22, 0.42, 0.54)

var player: CharacterBody2D

var _health_box: Control
var _health_fill: ColorRect
var _heavy_circle: CooldownCircle
var _dash_circle: CooldownCircle
var _frag_label: Label
var _econ_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _boss_bar_box: Control
var _boss_name_label: Label
var _boss_fill: ColorRect
var _defeat_overlay: ColorRect


func setup(p: CharacterBody2D) -> void:
	player = p
	layer = 10
	_health_box = _make_bar("HP", 24.0, BAR_WIDTH, BAR_HEIGHT, Color(0.82, 0.36, 0.32))
	_health_fill = _health_box.get_node("Fill")
	_heavy_circle = _make_circle("K", Vector2(24.0, 48.0), READY_COLOR, CHARGING_COLOR)
	_dash_circle = _make_circle("SHIFT", Vector2(78.0, 48.0), DASH_READY_COLOR, DASH_CHARGING_COLOR)
	for box in [_health_box, _heavy_circle, _dash_circle]:
		box.modulate.a = 0.0

	_frag_label = Label.new()
	_frag_label.position = Vector2(24, 100)
	_frag_label.add_theme_font_size_override("font_size", 13)
	_frag_label.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
	_frag_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_frag_label.add_theme_constant_override("outline_size", 4)
	_frag_label.visible = false
	add_child(_frag_label)

	_econ_label = Label.new()
	_econ_label.position = Vector2(24, 120)
	_econ_label.add_theme_font_size_override("font_size", 13)
	_econ_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.55))
	_econ_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_econ_label.add_theme_constant_override("outline_size", 4)
	add_child(_econ_label)

	# Bottom Boss Health Bar
	_boss_bar_box = Control.new()
	_boss_bar_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_boss_bar_box.offset_top = -72.0
	_boss_bar_box.offset_bottom = -20.0
	_boss_bar_box.visible = false
	_boss_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss_bar_box)

	_boss_name_label = Label.new()
	_boss_name_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_label.add_theme_font_size_override("font_size", 16)
	_boss_name_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72))
	_boss_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_boss_name_label.add_theme_constant_override("outline_size", 5)
	_boss_bar_box.add_child(_boss_name_label)

	var boss_back := ColorRect.new()
	boss_back.color = Color(0.04, 0.04, 0.06, 0.8)
	boss_back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	boss_back.offset_left = -280.0
	boss_back.offset_right = 280.0
	boss_back.offset_top = -22.0
	boss_back.offset_bottom = -6.0
	_boss_bar_box.add_child(boss_back)

	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.86, 0.22, 0.26)
	_boss_fill.position = Vector2(2, 2)
	_boss_fill.size = Vector2(556, 12)
	boss_back.add_child(_boss_fill)

	# Defeat ("MEMORY LOST") Overlay
	_defeat_overlay = ColorRect.new()
	_defeat_overlay.color = Color(0.02, 0.02, 0.03, 0.88)
	_defeat_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_defeat_overlay.visible = false
	add_child(_defeat_overlay)

	var dlbl := Label.new()
	dlbl.text = "MEMORY LOST\nRESTORING AT LAST CHECKPOINT..."
	dlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dlbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dlbl.add_theme_font_size_override("font_size", 32)
	dlbl.add_theme_color_override("font_color", Color(0.9, 0.35, 0.35))
	_defeat_overlay.add_child(dlbl)

	if player.has_signal("died"):
		player.died.connect(_on_player_died)

	_toast_label = Label.new()
	_toast_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast_label.offset_top = 86.0
	_toast_label.offset_bottom = 148.0
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", Color(0.75, 0.94, 1.0))
	_toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_toast_label.add_theme_constant_override("outline_size", 6)
	_toast_label.modulate.a = 0.0
	add_child(_toast_label)

	var pause := preload("res://scripts/pause_menu.gd").new()
	pause.name = "PauseMenu"
	add_child(pause)

	var skills := preload("res://scripts/skill_tree_ui.gd").new()
	skills.name = "SkillTreeUI"
	add_child(skills)
	skills.setup(player)


func show_fragment_toast(title: String, text: String) -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast_label.text = "%s\n%s" % [title, text]
	_toast_label.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_label, "modulate:a", 1.0, 0.3)
	_toast_tween.tween_interval(4.2)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.6)


func _on_player_died() -> void:
	AudioManager.play_sfx("defeat")
	_defeat_overlay.visible = true
	await get_tree().create_timer(2.0).timeout
	GameState.pending_section = GameState.current_section
	get_tree().reload_current_scene()


func _process(_delta: float) -> void:
	if player == null:
		return
	_health_fill.size.x = BAR_WIDTH * clampf(player.health / player.max_health, 0.0, 1.0)
	# Below 30% the bar pulses so the weakened state is obvious.
	var low: bool = player.health / player.max_health < 0.3
	_health_fill.modulate.a = (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)) if low else 1.0
	_heavy_circle.set_cooldown(player.heavy_cd_left, player.heavy_cooldown)
	var dash_comp = player.get("dash")
	if dash_comp:
		_dash_circle.set_cooldown(dash_comp.cooldown_left(), dash_comp.dash_cooldown)
	var frags := maxi(int(player.get("memory_fragments")), GameState.collected_fragments.size())
	if frags > 0:
		_frag_label.visible = true
		_frag_label.text = "MEMORY FRAGMENTS: %d / 6  ([TAB] SKILLS | [ESC] LOG)" % frags
	_econ_label.text = "SCRAP: %d    |    REPAIR KITS [R]: %d / %d" % [GameState.scrap, GameState.repair_kits, GameState.max_repair_kits]
	var hostiles := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and float(e.get("health")) > 0.0:
			hostiles += 1
	if hostiles > 0:
		_econ_label.text += "    |    HOSTILES: %d" % hostiles

	var active_boss: Node2D = null
	for b in get_tree().get_nodes_in_group("boss_enemy"):
		if is_instance_valid(b) and float(b.get("health")) > 0.0:
			active_boss = b
			break
	if active_boss:
		_boss_bar_box.visible = true
		_boss_name_label.text = str(active_boss.get("enemy_name")).to_upper()
		_boss_fill.size.x = 556.0 * clampf(float(active_boss.get("health")) / maxf(1.0, float(active_boss.get("max_health"))), 0.0, 1.0)
	else:
		_boss_bar_box.visible = false


## which: "health", "heavy", or "dash".
func reveal(which: String) -> void:
	var box: Control
	match which:
		"health":
			box = _health_box
		"heavy":
			box = _heavy_circle
		"dash":
			box = _dash_circle
		_:
			return
	create_tween().tween_property(box, "modulate:a", 1.0, 0.6)


func reveal_all() -> void:
	reveal("health")
	reveal("heavy")
	reveal("dash")


func _make_circle(label_text: String, pos: Vector2, ready_col: Color, charging_col: Color) -> CooldownCircle:
	var circle := CooldownCircle.new(label_text, ready_col, charging_col)
	circle.position = pos
	circle.size = Vector2(CIRCLE_SIZE, CIRCLE_SIZE)
	circle.custom_minimum_size = Vector2(CIRCLE_SIZE, CIRCLE_SIZE)
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(circle)
	return circle


class CooldownCircle extends Control:
	var _ready_color: Color
	var _charging_color: Color
	var _progress := 1.0
	var _is_ready := true
	var _label: Label

	func _init(label_text: String, ready_col: Color, charging_col: Color) -> void:
		_ready_color = ready_col
		_charging_color = charging_col
		_label = Label.new()
		_label.text = label_text
		_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.add_theme_font_size_override("font_size", 10 if label_text.length() > 2 else 13)
		_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
		_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		_label.add_theme_constant_override("outline_size", 4)
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_label)

	func set_cooldown(left: float, total: float) -> void:
		var new_prog := 1.0 - clampf(left / maxf(total, 0.001), 0.0, 1.0)
		var new_ready := left <= 0.0
		if absf(new_prog - _progress) > 0.003 or new_ready != _is_ready:
			_progress = new_prog
			_is_ready = new_ready
			_label.modulate.a = 1.0 if _is_ready else 0.65
			queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 4.0
		draw_circle(center, radius, Color(0.05, 0.07, 0.1, 0.82))
		draw_arc(center, radius, 0.0, TAU, 36, Color(0.2, 0.24, 0.3, 0.75), 3.5, true)
		if _progress > 0.005:
			var col := _ready_color if _is_ready else _charging_color
			var start_ang := -PI * 0.5
			var end_ang := start_ang + _progress * TAU
			draw_arc(center, radius, start_ang, end_ang, 36, col, 4.0, true)


func _make_bar(label_text: String, y: float, width: float, height: float, color: Color) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var label := Label.new()
	label.text = label_text
	label.position = Vector2(24, y - 3)
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	box.add_child(label)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.6)
	back.position = Vector2(BAR_X - 2, y - 2)
	back.size = Vector2(width + 4, height + 4)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(back)
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = color
	fill.position = Vector2(BAR_X, y)
	fill.size = Vector2(width, height)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(fill)
	return box
