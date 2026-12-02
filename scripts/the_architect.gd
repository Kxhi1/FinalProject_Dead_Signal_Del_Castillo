extends "res://scripts/enemy.gd"
## Final Boss: The Architect (Area 3 Sovereign AI Core).
## 400 HP, two phases: Judgement Slash, Singularity Cleave, and Phase 2 overdrive at 50% HP.
## Uses 4x4 sprite sheet: res://assets/area3/the_architect_sheet.png (192x192 cells).

var _anim: AnimatedSprite2D
var _phase2 := false
var _core_light: PointLight2D


func _init() -> void:
	enemy_name = "The Architect"
	max_health = 400.0
	patrol_speed = 0.0
	chase_speed = 94.0
	detection_radius = 900.0
	patrol_distance = 0.0
	knockback_force = 25.0
	stagger_time = 0.26
	body_width = 60.0
	body_height = 148.0
	attack_range = 112.0
	attack_reach = 124.0
	attack_damage = 18.0
	attack_windup = 0.52
	attack_recover = 0.8
	special_name = "Singularity Cleave"
	special_damage = 28.0
	special_windup = 0.78
	special_cooldown = 2.6
	special_recover = 1.05


func _build_visual(root: Node2D) -> void:
	var tex: Texture2D = load("res://assets/area3/the_architect_sheet.png")
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	_add_row(sf, &"idle", tex, 0, 1, 1.0, false)
	_add_row(sf, &"walk", tex, 0, 4, 8.5, true)
	_add_row(sf, &"windup", tex, 1, 4, 8.0, false)
	_add_row(sf, &"attack", tex, 2, 4, 15.0, false)
	_add_row(sf, &"hurt", tex, 3, 2, 10.0, false)
	_add_row(sf, &"death", tex, 3, 4, 7.0, false)

	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = sf
	_anim.scale = Vector2(1.25, 1.25)
	_anim.position = Vector2(0, -108)
	_anim.play(&"idle")
	root.add_child(_anim)

	_core_light = PointLight2D.new()
	_core_light.position = Vector2(4, -90)
	_core_light.color = Color(1.0, 0.85, 0.45, 1.0)
	_core_light.energy = 1.5
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = g
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 64
	gtex.height = 64
	_core_light.texture = gtex
	_core_light.texture_scale = 2.8
	root.add_child(_core_light)


func _add_row(sf: SpriteFrames, anim_name: StringName, tex: Texture2D, row: int, count: int, fps: float, loop: bool) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for c in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(c * 192, row * 192, 192, 192)
		sf.add_frame(anim_name, atlas)


func _animate(current: State, _progress: float) -> void:
	if _anim == null:
		return
	var target := &"idle"
	match current:
		State.IDLE, State.RECOVER:
			target = &"idle"
			_anim.speed_scale = 1.0
		State.PATROL, State.CHASE:
			target = &"walk"
			_anim.speed_scale = 1.35 if _phase2 else 1.0
		State.WINDUP:
			target = &"windup"
			_anim.speed_scale = 1.25 if _phase2 else 1.0
		State.ATTACK:
			target = &"attack"
			_anim.speed_scale = 1.0
		State.STAGGER:
			target = &"hurt"
			_anim.speed_scale = 1.0
		State.DEAD:
			target = &"death"
			_anim.speed_scale = 1.0
	if _anim.animation != target:
		_anim.play(target)


func take_hit(damage: float, from_x: float, heavy := false) -> void:
	super.take_hit(damage, from_x, heavy)
	if not _phase2 and health > 0.0 and health <= max_health * 0.5:
		_phase2 = true
		chase_speed = 126.0
		attack_windup = 0.4
		special_windup = 0.6
		special_cooldown = 2.0
		if _core_light:
			_core_light.energy = 2.6
			_core_light.color = Color(1.0, 0.25, 0.38, 1.0)
