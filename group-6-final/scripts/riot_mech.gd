extends "res://scripts/enemy.gd"
## Riot Mech (Area 2): heavy armored city-defense sentinel (75 HP, 12 Slam / 20 Riot Smash).
## Uses 4x4 sprite sheet: res://assets/area2/riot_mech_sheet.png (160x160 cells).

var _anim: AnimatedSprite2D


func _init() -> void:
	enemy_name = "Riot Mech"
	max_health = 75.0
	patrol_speed = 26.0
	chase_speed = 54.0
	detection_radius = 300.0
	patrol_distance = 80.0
	knockback_force = 55.0
	stagger_time = 0.36
	body_width = 44.0
	body_height = 114.0
	attack_range = 74.0
	attack_reach = 86.0
	attack_damage = 12.0
	attack_windup = 0.65
	attack_recover = 0.95
	special_name = "Riot Smash"
	special_damage = 20.0
	special_windup = 0.82
	special_cooldown = 3.8
	special_recover = 1.2


func _build_visual(root: Node2D) -> void:
	var tex: Texture2D = load("res://assets/area2/riot_mech_sheet.png")
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	_add_row(sf, &"idle", tex, 0, 1, 1.0, false)
	_add_row(sf, &"walk", tex, 0, 4, 7.0, true)
	_add_row(sf, &"windup", tex, 1, 4, 7.0, false)
	_add_row(sf, &"attack", tex, 2, 4, 13.0, false)
	_add_row(sf, &"hurt", tex, 3, 2, 10.0, false)
	_add_row(sf, &"death", tex, 3, 4, 8.0, false)

	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = sf
	_anim.scale = Vector2(1.15, 1.15)
	_anim.position = Vector2(0, -82)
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
			_anim.speed_scale = 1.25 if current == State.CHASE else 0.9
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
