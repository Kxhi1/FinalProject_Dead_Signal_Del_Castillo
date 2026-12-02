extends "res://scripts/enemy.gd"
## Cyber Turret (Area 3): hovering prism drone (42 HP, 10 Bolt / 16 Prism Beam).
## Uses 4x4 sprite sheet: res://assets/area3/cyber_turret_sheet.png (128x128 cells).

var _anim: AnimatedSprite2D


func _init() -> void:
	enemy_name = "Cyber Turret"
	max_health = 42.0
	patrol_speed = 52.0
	chase_speed = 132.0
	detection_radius = 380.0
	patrol_distance = 130.0
	knockback_force = 125.0
	stagger_time = 0.24
	body_width = 32.0
	body_height = 70.0
	attack_range = 80.0
	attack_reach = 94.0
	attack_damage = 10.0
	attack_windup = 0.42
	attack_recover = 0.65
	special_name = "Prism Beam"
	special_damage = 16.0
	special_windup = 0.6
	special_cooldown = 3.4
	special_recover = 0.85


func _build_visual(root: Node2D) -> void:
	var tex: Texture2D = load("res://assets/area3/cyber_turret_sheet.png")
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	_add_row(sf, &"idle", tex, 0, 4, 6.0, true)
	_add_row(sf, &"walk", tex, 0, 4, 10.0, true)
	_add_row(sf, &"windup", tex, 1, 4, 9.5, false)
	_add_row(sf, &"attack", tex, 2, 4, 16.0, false)
	_add_row(sf, &"hurt", tex, 3, 2, 10.0, false)
	_add_row(sf, &"death", tex, 3, 4, 8.0, false)

	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = sf
	_anim.position = Vector2(0, -72)
	_anim.play(&"idle")
	root.add_child(_anim)


func _add_row(sf: SpriteFrames, anim_name: StringName, tex: Texture2D, row: int, count: int, fps: float, loop: bool) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for c in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(c * 128, row * 128, 128, 128)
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
			_anim.speed_scale = 1.3 if current == State.CHASE else 0.95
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
