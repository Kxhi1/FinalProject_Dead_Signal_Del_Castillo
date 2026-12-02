extends "res://scripts/enemy.gd"
## Spire Sentinel (Area 3): white-gold spear android (60 HP, 11 Thrust / 17 Piercing Dash).
## Uses 4x4 sprite sheet: res://assets/area3/spire_sentinel_sheet.png (160x160 cells).

var _anim: AnimatedSprite2D


func _init() -> void:
	enemy_name = "Spire Sentinel"
	max_health = 60.0
	patrol_speed = 50.0
	chase_speed = 124.0
	detection_radius = 360.0
	patrol_distance = 120.0
	knockback_force = 95.0
	stagger_time = 0.26
	body_width = 30.0
	body_height = 92.0
	attack_range = 70.0
	attack_reach = 84.0
	attack_damage = 11.0
	attack_windup = 0.4
	attack_recover = 0.62
	special_name = "Piercing Dash"
	special_damage = 17.0
	special_windup = 0.56
	special_cooldown = 3.2
	special_recover = 0.85


func _build_visual(root: Node2D) -> void:
	var tex: Texture2D = load("res://assets/area3/spire_sentinel_sheet.png")
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	_add_row(sf, &"idle", tex, 0, 1, 1.0, false)
	_add_row(sf, &"walk", tex, 0, 4, 10.5, true)
	_add_row(sf, &"windup", tex, 1, 4, 9.5, false)
	_add_row(sf, &"attack", tex, 2, 4, 16.0, false)
	_add_row(sf, &"hurt", tex, 3, 2, 10.0, false)
	_add_row(sf, &"death", tex, 3, 4, 8.0, false)

	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = sf
	_anim.position = Vector2(0, -68)
	_anim.play(&"idle")
	root.add_child(_anim)


func _add_row(sf: SpriteFrames, anim_name: StringName, tex: Texture2D, row: int, count: int, fps: float, loop: bool) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for c in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(c * 160, row * 160, 160, 160)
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
			_anim.speed_scale = 1.35 if current == State.CHASE else 0.95
		State.WINDUP:
			target = &"windup"
			_anim.speed_scale = 1.0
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
