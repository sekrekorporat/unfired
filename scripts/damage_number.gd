extends Node3D
## Floating damage number (billboarded Label3D).
func show_num(amount: float, pos: Vector3, crit: bool) -> void:
	position = pos
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.font_size = 64 if crit else 44
	l.modulate = Color(1.0, 0.5, 0.3) if crit else Color(1,1,1)
	l.outline_size = 8
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position", pos + Vector3(randf_range(-0.3,0.3), 1.2, 0), 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(queue_free)
