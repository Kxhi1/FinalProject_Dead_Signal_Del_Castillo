extends "res://scripts/enemy.gd"
## Corrupted Android (Area 2): fast, agile rogue combat unit (45 HP, 9 slash / 14 Surge Lunge).
## Uses 4x4 sprite sheet: res://assets/area2/corrupted_android_sheet.png (160x160 cells).

var _anim: AnimatedSprite2D


func _init() -> void:
	enemy_name = "Corrupted Android"
	max_health = 45.0
	patrol_speed = 46.0
	chase_speed = 115.0
	detection_radius = 340.0
	patrol_distance = 110.0
	knockback_force = 110.0
	stagger_time = 0.28
	body_width = 28.0
	body_height = 88.0
	attack_range = 62.0
	attack_reach = 74.0
	attack_damage = 9.0
	attack_windup = 0.42
	attack_recover = 0.65
	special_name = "Surge Lunge"
	special_damage = 14.0
	special_windup = 0.58
	special_cooldown = 3.5
	special_recover = 0.85


func _build_visual(root: Node2D) -> void:
	var tex: Texture2D = load("res://assets/area2/corrupted_android_sheet.png")
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	_add_row(sf, &"idle", tex, 0, 1, 1.0, false)
	_add_row(sf, &"walk", tex, 0, 4, 10.0, true)
	_add_row(sf, &"windup", tex, 1, 4, 9.0, false)
	_add_row(sf, &"attack", tex, 2, 4, 15.0, false)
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
			_anim.speed_scale = 1.35 if current == State.CHASE else 0.9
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
