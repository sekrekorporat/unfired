extends Node3D
## Floating damage number (billboarded Label3D). Group "damage_number": the boon screen clears them.
## Round 4 (spec A1.3): hits that land on one target within STACK_WINDOW stack upward: every older number of
## that burst is lifted by STACK_STEP, so consecutive numbers sit >= 30 px apart on screen and never overlap.
## Screen scale (ortho camera, size 15.5 m over 1080 px): 69.7 px per metre for a billboard; a world-Y offset
## shows at x cos(30 deg) = 60 px per metre.
const STACK_WINDOW := 0.25
const STACK_STEP := 0.80       # m of lift per newer number: 48 px on screen (>= 30; normal glyph 35 px, heavy 47 px)
const LIFE := 0.8
const RISE := 1.2

var anchor := Vector3.ZERO
var lift := 0.0
var drift := 0.0
var t := 0.0
var label: Label3D

func _ready() -> void:
	add_to_group("damage_number")

## amount / pos as before; heavy = third swing, dash strike, special (bigger); crit = backstab (biggest, orange).
## burst: the target's list of recent numbers (enemy.gd keeps it) so this number can push the older ones up.
func show_num(amount: float, pos: Vector3, crit: bool, heavy := false, burst = null) -> void:
	anchor = pos
	drift = randf_range(-0.18, 0.18)
	position = pos
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	# glyph height at 1080p = font_size x pixel_size x 69.7 px/m x 0.69 (Fira Sans digit height):
	# 60 -> 35 px (>= 28 normal), 80 -> 46 px (>= 36 heavy), 92 -> 53 px (crit)
	l.font_size = 92 if crit else (80 if heavy else 60)
	l.modulate = Color(1.0, 0.5, 0.3) if crit else (Color(1.0, 0.86, 0.55) if heavy else Color(1, 1, 1))
	l.outline_size = 12 if (crit or heavy) else 10     # 10 font px = 8.4 px on screen (>= 3 px dark outline)
	l.pixel_size = 0.012
	l.font = preload("res://art/fonts/FiraSans-Bold.ttf")
	l.outline_modulate = Color(0.08, 0.03, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.outline_render_priority = 9
	add_child(l)
	label = l
	if burst is Array:
		var now := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)   # game time (hitstop and the test's fixed fps agree)
		var last := float(burst[0]) if burst.size() > 0 else -10.0
		if now - last > STACK_WINDOW:
			burst.clear(); burst.append(now)
		else:
			burst[0] = now
		for i in range(burst.size() - 1, 0, -1):
			var o = burst[i]
			if not is_instance_valid(o): burst.remove_at(i)
			else: o.lift += STACK_STEP
		burst.append(self)

func _process(dt: float) -> void:
	t += dt
	var k := clampf(t / LIFE, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)          # ease-out cubic, as before
	position = anchor + Vector3(drift * e, RISE * e + lift, 0.0)
	# fully opaque for the first 0.4 s (>= 0.6 s readable), then fades out
	if label:
		var a := 1.0 - clampf((t - 0.4) / 0.4, 0.0, 1.0)
		label.modulate.a = a
		label.outline_modulate.a = a
	if t >= LIFE: queue_free()
