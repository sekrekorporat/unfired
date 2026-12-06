extends CanvasLayer
## Round 6 (spec 6 M1.3 + M1.7, sean msg 38336): the plane card. On the first stop of each kiln plane (and at the
## Kiln Mouth before the boss) a dark band across the screen names the chamber and its firing stage, Hades-region-card
## style: "II · THE SMOKE CHAMBER" / "Burnout — 300 to 800 °C". Fade in 0.4 s, hold 2.5 s, fade out 0.6 s, all on game
## time (a pause holds it and hides it, so the pause menu reads). In group "plane_card" while a card is up (SIDE A's
## status explainer waits for it). It also draws the small pyrometric cone left of the room label (M1.7).
## Layer 11: above the UI layer (10). The card hides itself whenever a modal or the pause menu is open.

const FONT_BOLD := preload("res://art/fonts/FiraSans-Bold.ttf")
const FONT_SEMI := preload("res://art/fonts/FiraSans-SemiBold.ttf")
const FADE_IN := 0.4
const HOLD := 2.5
const FADE_OUT := 0.6
const BAND_Y0 := 380.0
const BAND_Y1 := 560.0
const TEXT_COL := Color(0.961, 0.910, 0.784)   # #F5E8C8

var ui                 # the UI layer (modal / pause state)
var t := -1.0          # seconds since the card started (-1 = no card)
var _root: Control
var _band: ColorRect
var _l1: Label
var _l2: Label
var _rule: ColorRect
var _cone: Control
var shown := []        # stop indices a card was shown at (tests)
var last_lines := []   # [line1, line2] of the newest card (tests)

class Cone extends Control:
	## a 28 x 56 px pyrometric cone; bend 0 (upright) .. 90 (flat), degrees
	var bend := 0.0
	var col := Color(0.86, 0.68, 0.36)
	func _draw() -> void:
		var base := Vector2(14, 54)
		var a := deg_to_rad(bend)
		var tip := base + Vector2(sin(a), -cos(a)) * 46.0
		var mid := base + Vector2(sin(a * 0.45), -cos(a * 0.45)) * 24.0
		var nrm := Vector2(cos(a * 0.45), sin(a * 0.45))
		var pts := PackedVector2Array([base - Vector2(9, 0), mid - nrm * 5.5, tip, mid + nrm * 5.5, base + Vector2(9, 0)])
		draw_rect(Rect2(1, 52, 26, 4), Color(0, 0, 0, 0.75))
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.05, 0.035, 0.04), 2.0, true)

func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = Vector2(1920, 1080)
	add_child(_root)
	_band = ColorRect.new()
	_band.color = Color(0, 0, 0, 0.72)
	_band.position = Vector2(0, BAND_Y0); _band.size = Vector2(1920, BAND_Y1 - BAND_Y0)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_band)
	_l1 = _label(FONT_BOLD, 72); _l1.position = Vector2(0, 392); _l1.name = "PlaneCardTitle"
	_rule = ColorRect.new(); _rule.size = Vector2(520, 3); _rule.position = Vector2(700, 486)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_rule)
	_l2 = _label(FONT_SEMI, 32); _l2.position = Vector2(0, 498); _l2.name = "PlaneCardLine"
	_root.add_child(_l1); _root.add_child(_l2)
	_root.visible = false
	_cone = Cone.new()
	_cone.size = Vector2(28, 56)
	_cone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cone.visible = false
	add_child(_cone)

func _label(f: Font, px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", TEXT_COL)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(1920, 0)
	l.size = Vector2(1920, px * 1.25)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Starts a card. lines = [title, stage line]; glow = the plane's glow colour (the rule under the title).
func show_card(stop_idx: int, lines: Array, glow: Color) -> void:
	_l1.text = String(lines[0]); _l2.text = String(lines[1])
	_rule.color = glow
	last_lines = lines.duplicate()
	shown.append(stop_idx)
	t = 0.0
	add_to_group("plane_card")
	_apply()

func total() -> float:
	return FADE_IN + HOLD + FADE_OUT

func alpha() -> float:
	if t < 0.0: return 0.0
	if t < FADE_IN: return t / FADE_IN
	if t < FADE_IN + HOLD: return 1.0
	if t < total(): return 1.0 - (t - FADE_IN - HOLD) / FADE_OUT
	return 0.0

func active() -> bool:
	return t >= 0.0

## SIDE A's status strip (ui.gd _plane_card_up) waits while this returns true. The layer itself stays visible
## because it also carries the HUD cone.
func showing() -> bool:
	return active()

func at_full() -> bool:
	return t >= FADE_IN and t < FADE_IN + HOLD

## The HUD cone: bend per plane (0 upright, 20 / 45 / 80, 90 flat at the boss); placed left of the room label text.
func set_cone(plane: int, boss: bool, label_text: String, label_font: Font, label_px: int) -> void:
	_cone.bend = 90.0 if boss else [0.0, 20.0, 45.0, 80.0][clampi(plane, 0, 3)]
	var w := 0.0
	if label_font: w = label_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_px).x
	_cone.position = Vector2(960.0 - w * 0.5 - 28.0 - 16.0, 34.0 + 2.0)
	_cone.visible = true
	_cone.modulate.a = 1.0
	_cone.queue_redraw()

func hide_cone() -> void:
	_cone.visible = false

func _blocked() -> bool:
	if get_tree().paused: return true
	if ui != null and is_instance_valid(ui) and String(ui.get("_modal_name")) != "": return true
	return false

func _process(dt: float) -> void:
	# the cone follows the room label's own fade (the label fades out 3 s after a room starts)
	if _cone.visible and ui != null and is_instance_valid(ui) and ui.get("room_lbl") != null:
		var rl: Label = ui.room_lbl
		_cone.modulate.a = rl.modulate.a if rl.visible else 0.0
	if t < 0.0: return
	if _blocked():
		_root.visible = false   # held, and out of the way of the pause menu / a modal
		return
	t += dt
	if t >= total():
		t = -1.0
		remove_from_group("plane_card")
	_apply()

func _apply() -> void:
	var a := alpha()
	_root.visible = a > 0.0 and not _blocked()
	_root.modulate.a = a
