extends Area2D
## Collectible Memory Fragment pickup (used for skill upgrades & optional exploration rewards).

@export var fragment_id := ""

var _collected := false


func _ready() -> void:
	if fragment_id == "":
		var digits := ""
		for ch in str(name):
			if ch >= "0" and ch <= "9":
				digits += ch
		if digits != "":
			fragment_id = "frag_%s" % digits
	if fragment_id != "" and GameState.has_fragment(fragment_id):
		queue_free()
		return
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_entered)

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 28.0
	col.shape = circle
	col.position = Vector2(0, -24)
	add_child(col)

	var holder := Node2D.new()
	holder.position = Vector2(0, -28)
	add_child(holder)

	var outer := Polygon2D.new()
	outer.color = Color(0.55, 0.88, 1.0, 0.95)
	outer.polygon = PackedVector2Array([Vector2(0, -16), Vector2(11, 0), Vector2(0, 16), Vector2(-11, 0)])
	holder.add_child(outer)

	var inner := Polygon2D.new()
	inner.color = Color(0.92, 0.98, 1.0, 1.0)
	inner.polygon = PackedVector2Array([Vector2(0, -9), Vector2(5, 0), Vector2(0, 9), Vector2(-5, 0)])
	holder.add_child(inner)

	var light := PointLight2D.new()
	light.color = Color(0.55, 0.88, 1.0, 1.0)
	light.energy = 1.15
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	light.texture = tex
	light.texture_scale = 1.8
	holder.add_child(light)

	var bob := create_tween().set_loops()
	bob.tween_property(holder, "position:y", -34.0, 0.9).set_trans(Tween.TRANS_SINE)
	bob.tween_property(holder, "position:y", -24.0, 0.9).set_trans(Tween.TRANS_SINE)


func _on_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	if body.has_method("add_memory_fragment"):
		body.add_memory_fragment(1)
	AudioManager.play_sfx("pickup")
	var lore := GameState.collect_fragment(fragment_id)
	var area := get_tree().get_first_node_in_group("area_manager")
	if area:
		var hud := area.get_node_or_null("HUD")
		if hud and hud.has_method("show_fragment_toast"):
			hud.show_fragment_toast(str(lore.get("title", "MEMORY FRAGMENT")), str(lore.get("text", "")))
	queue_free()
