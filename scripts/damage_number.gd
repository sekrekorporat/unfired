extends Node3D
## (group "damage_number": the boon screen clears them)
func _ready() -> void:
	add_to_group("damage_number")
## Floating damage number (billboarded Label3D).
func show_num(amount: float, pos: Vector3, crit: bool) -> void:
	position = pos
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.font_size = 80 if crit else 60   # round 3: >= 28 px glyphs at 1080p
	l.modulate = Color(1.0, 0.5, 0.3) if crit else Color(1,1,1)
	l.outline_size = 10
	l.pixel_size = 0.012   # iter-01 eval: numbers were ~10 px tall at the Hades-scale camera
	l.font = preload("res://art/fonts/FiraSans-Bold.ttf")
	l.outline_modulate = Color(0.08, 0.03, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	# round 3: rise for 0.8 s, fully opaque for the first 0.4 s (>= 0.6 s readable on screen)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position", pos + Vector3(randf_range(-0.3,0.3), 1.2, 0), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.4)
	tw.chain().tween_callback(queue_free)
