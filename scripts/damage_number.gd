extends Node3D
## Floating damage number (billboarded Label3D). Group "damage_number": the boon screen clears them.
## Round 5 (spec A1.1, QA 4 bug 2: 30 overlapping pairs in 33 samples, numbers printed on the enemy's bar):
## - one STACK per target for as long as ANY older number of that target is alive (round 4 used a 0.25 s window,
##   but real swings land 0.3-0.5 s apart, so every new number started on top of the last one);
## - the stack is laid out every frame: the newest number sits lowest, every older one stays >= STACK_STEP above
##   the one under it (48 px at 1080p, >= 30), pushed up smoothly, so a fast new number can never rise into an old one;
## - consecutive numbers alternate left / right of the target by SIDE_OFF along the camera's right axis (+-29 px at
##   1080p, 58 px between neighbours: two neighbours are never closer than 40 px across, the QA overlap rule);
## - the anchor is the top of the target's health bar (enemy.gd passes it) plus a gap that grows with the glyph,
##   so the number's bottom edge starts >= 8 px above the bar (bar half-height 4 px + 1 px frame).
## Screen scale (ortho camera, size 15.5 m over 1080 px): 69.7 px per metre for a billboard; a world-Y offset
## shows at x cos(30 deg) = 60 px per metre.
const STACK_STEP := 0.80       # m between neighbours in a stack: 48 px on screen (>= 30; glyph 35 px, heavy 46 px)
const SIDE_OFF := 0.42         # m left / right of the target, alternating: +-29 px at 1080p
const PUSH_RATE := 30.0        # 1/s: how fast an older number is pushed up to its slot (half-way in 1.4 frames)
const LIFE := 0.8
const RISE := 1.2
const PX_PER_M_Y := 60.0       # world-Y metre on screen at 1080p (69.7 x cos 30 deg)
const BAR_CLEAR_PX := 16.0     # bar half-height 4 + frame 1 + 8 px clear + 3 px safety

var anchor := Vector3.ZERO
var side := Vector3.ZERO       # world offset (camera right x +-SIDE_OFF)
var lift := 0.0                # current push-up (m), eased toward _lift_goal
var _lift_goal := 0.0
var drift := 0.0
var t := 0.0
var label: Label3D
var _stack = null              # the target's burst array (shared with the other numbers of that target)
var glyph_px := 35.0           # digit height at 1080p
var _hud = null                # round 6 (spec A2): the HUD layer; numbers hide while one of its modals is open
var target = null              # round 6 (A1.1): the enemy hit; while it carries a status the stack sits above the icons
var _row := 0.0                # m: current lift above the target's status-icon row (eased)
const ICON_ROW_PX := 40.0      # icon row on top of the bar: 4 px gap + 26 px disc (x1.25 pulse when frozen) + margin

func _ready() -> void:
	add_to_group("damage_number")
	_hud = get_tree().get_first_node_in_group("hud")

## round 6 (spec A2, QA 5 bug 8): a number never shows over a menu (boon screen, shop, Fate Gate, pause ...)
func _modal_up() -> bool:
	if _hud == null or not is_instance_valid(_hud): return false
	var m = _hud.get("modal")
	return m != null and is_instance_valid(m)

## round 6 (spec A2): the number's glyph box on screen (viewport px), for the bar fade in ui.gd and the checks
func screen_box(cam: Camera3D) -> Rect2:
	if label == null or cam == null or cam.is_position_behind(global_position): return Rect2()
	var c := cam.unproject_position(global_position)
	var k := float(get_viewport().get_visible_rect().size.y) / 1080.0
	var h := glyph_px * k
	var w := h * 0.62 * float(maxi(1, label.text.length())) + 4.0 * k
	return Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)

## amount / pos as before; heavy = third swing, dash strike, special (bigger); crit = backstab (biggest, orange).
## pos = the top of the target's health bar (world). burst: the target's list (enemy.gd / kilnwarden.gd keep it):
## [state dict, oldest number, ..., newest number]; the dict holds the side toggle.
func show_num(amount: float, pos: Vector3, crit: bool, heavy := false, burst = null, tgt = null) -> void:
	target = tgt
	_row = _row_goal()
	if _hud == null and is_inside_tree(): _hud = get_tree().get_first_node_in_group("hud")
	visible = not _modal_up()
	drift = randf_range(-0.06, 0.06)   # one global randf per number, as before (the fixed-seed test run stays aligned)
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
	glyph_px = float(l.font_size) * l.pixel_size * 69.7 * 0.69
	# bottom of the glyph >= 8 px above the bar: centre = bar top + BAR_CLEAR_PX + half the glyph
	anchor = pos + Vector3(0, (BAR_CLEAR_PX + glyph_px * 0.5) / PX_PER_M_Y, 0)
	var right := Vector3.RIGHT
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		right = cam.global_transform.basis.x
		right.y = 0.0
		right = right.normalized() if right.length() > 0.01 else Vector3.RIGHT
	var sgn := 1.0
	if burst is Array:
		if burst.is_empty() or not (burst[0] is Dictionary):
			burst.clear(); burst.append({"side": 1.0})
		for i in range(burst.size() - 1, 0, -1):
			var o = burst[i]
			if not is_instance_valid(o) or o.is_queued_for_deletion(): burst.remove_at(i)
		sgn = -float(burst[0].get("side", 1.0))
		burst[0]["side"] = sgn
		burst.append(self)
		_stack = burst
	side = right * SIDE_OFF * sgn
	position = anchor + side + Vector3(0, _row, 0)
	_layout(0.0)

## round 6 (A1.1): how far above the bar the stack starts: clear of the status icons while the target has any
func _row_goal() -> float:
	if target == null or not is_instance_valid(target): return _row
	if not bool(target.get("alive")): return _row
	return ICON_ROW_PX / PX_PER_M_Y if not Status.active_on(target).is_empty() else 0.0

## the newest number of the stack lays the whole stack out (older ones keep >= STACK_STEP above the one below)
func _layout(dt: float) -> void:
	if not (_stack is Array) or _stack.is_empty() or _stack[_stack.size() - 1] != self: return
	var below := -1e9
	for i in range(_stack.size() - 1, 0, -1):
		var o = _stack[i]
		if not is_instance_valid(o): continue
		var nat: float = o._natural()
		o._lift_goal = maxf(0.0, below + STACK_STEP - nat) if below > -1e8 else 0.0
		if dt <= 0.0 and o == self: o.lift = o._lift_goal
		below = nat + o._lift_goal

func _natural() -> float:
	var k := clampf(t / LIFE, 0.0, 1.0)
	return RISE * (1.0 - pow(1.0 - k, 3.0))     # ease-out cubic, as before

func _process(dt: float) -> void:
	t += dt
	_layout(dt)
	# the top of a stack that lost its newest number (freed) still eases toward its last goal
	lift += (_lift_goal - lift) * minf(1.0, dt * PUSH_RATE)
	var k := clampf(t / LIFE, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	_row += (_row_goal() - _row) * minf(1.0, dt * PUSH_RATE)
	position = anchor + side + Vector3(drift * e, _natural() + lift + _row, 0.0)
	# fully opaque for the first 0.4 s (>= 0.6 s readable), then fades out
	if label:
		var a := 1.0 - clampf((t - 0.4) / 0.4, 0.0, 1.0)
		label.modulate.a = a
		label.outline_modulate.a = a
	visible = not _modal_up()
	if t >= LIFE: queue_free()
