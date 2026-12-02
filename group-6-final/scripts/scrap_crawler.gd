extends "res://scripts/enemy.gd"
## Scrap Crawler (GDD Section VI): fast, low-profile Scrapyard scavenger (15 HP, 6 basic / 12 Pounce).

var _anim: AnimatedSprite2D


func _init() -> void:
	enemy_name = "Scrap Crawler"
	max_health = 15.0
	patrol_speed = 58.0
	chase_speed = 115.0
	detection_radius = 320.0
	patrol_distance = 120.0
	body_width = 36.0
	body_height = 46.0
	attack_range = 82.0
	attack_reach = 62.0
	attack_damage = 6.0
	attack_windup = 0.45
	attack_recover = 0.75
	special_name = "Pounce"
	special_damage = 12.0
	special_windup = 0.5
	special_cooldown = 3.0
	special_recover = 1.0


func _build_visual(root: Node2D) -> void:
	var tex: Texture2D = load("res://assets/area1/scrap_crawler_sheet.png")
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	_add_row(sf, &"idle", tex, 0, 1, 1.0, false)
	_add_row(sf, &"walk", tex, 0, 4, 10.0, true)
	_add_row(sf, &"windup", tex, 1, 4, 9.0, false)
	_add_row(sf, &"attack", tex, 2, 4, 14.0, false)
	_add_row(sf, &"hurt", tex, 3, 2, 10.0, false)
	_add_row(sf, &"death", tex, 3, 4, 9.0, false)

	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = sf
	_anim.position = Vector2(0, -36)
	_anim.play(&"idle")
	root.add_child(_anim)


func _add_row(sf: SpriteFrames, anim_name: StringName, tex: Texture2D, row: int, count: int, fps: float, loop: bool) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for c in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(c * 96, row * 80, 96, 80)
		sf.add_frame(anim_name, atlas)


func _animate(current: State, _progress: float) -> void:
	if _anim == null:
		return
	var target := &"idle"
	match current:
		State.IDLE:
			target = &"idle"
		State.PATROL, State.CHASE:
			target = &"walk"
			_anim.speed_scale = 1.4 if current == State.CHASE else 0.9
		State.WINDUP:
			target = &"windup"
			_anim.speed_scale = 1.0
		State.ATTACK:
			if _use_special:
				velocity.x = _facing * 240.0
			target = &"attack"
			_anim.speed_scale = 1.0
		State.RECOVER:
			target = &"idle"
			_anim.speed_scale = 1.0
		State.STAGGER:
			target = &"hurt"
			_anim.speed_scale = 1.0
		State.DEAD:
			target = &"death"
			_anim.speed_scale = 1.0
	if _anim.animation != target:
		_anim.play(target)
