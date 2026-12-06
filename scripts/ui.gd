extends CanvasLayer
## UI — HUD + every overlay, built in code (no .tscn). In group "hud".
## Run/Hub/Main call the show_*/hide_*/set_* methods. Overlays are also driveable
## headlessly because Run/Hub keep the authoritative logic and just notify the UI.
##
## v2.1 (sean msgs 37547/37670): Hades-style readable UI. New type (Alegreya SC headings,
## Alegreya Sans body, both OFL), slate panels with a double gold frame and corner studs,
## a slim health bar bottom-left, boon diamonds up the left edge, currencies bottom-right,
## full-height character portraits in conversations, and a boon screen with the god's
## portrait, a title banner and three cards. Reference layout ideas only: no outside art or text.

const WARM := Color(0.86, 0.47, 0.22)
const BONE := Color(0.95, 0.91, 0.83)
const INK := Color(0.05, 0.035, 0.04)
const GOLD := Color(0.86, 0.68, 0.36)
const GOLD_HI := Color(1.0, 0.86, 0.55)
const SLATE := Color(0.075, 0.07, 0.085, 0.96)
# v2.2 readability pass (sean msg 37795): body text in Fira Sans (tall x-height, built for screens),
# titles stay Alegreya SC Bold; the thin Medium small caps are gone.
const FONT_BODY := preload("res://art/fonts/FiraSans-Medium.ttf")
const FONT_BOLD := preload("res://art/fonts/FiraSans-SemiBold.ttf")
const FONT_HEAD := preload("res://art/fonts/AlegreyaSC-Bold.ttf")
const FONT_SC := preload("res://art/fonts/AlegreyaSC-Bold.ttf")
static var FONT_NUM: Font = FONT_BOLD

## Who speaks: epithet (our own wording), accent colour, portrait file key.
const SPEAKERS := {
	"Ananke":     {"title":"The Potter · Fate's Hand",   "col":Color(0.92, 0.72, 0.32), "key":"ananke"},
	"Boreas":     {"title":"God of the North Wind",      "col":Color(0.55, 0.80, 0.98), "key":"boreas"},
	"Hephaestus": {"title":"God of the Forge",           "col":Color(1.00, 0.52, 0.20), "key":"hephaestus"},
	"Demeter":    {"title":"Goddess of the Harvest",     "col":Color(0.55, 0.85, 0.40), "key":"demeter"},
	"Nyx":        {"title":"Mother Night",               "col":Color(0.70, 0.55, 0.92), "key":"nyx"},
	"Charon":     {"title":"The Ferryman",               "col":Color(0.62, 0.52, 0.85), "key":"charon"},
	"Hades":      {"title":"The Dying God · Your Maker", "col":Color(0.90, 0.28, 0.22), "key":"hades"},
	"Kilnwarden": {"title":"Keeper of the Heart",        "col":Color(1.00, 0.50, 0.15), "key":"kilnwarden"},
}
const SLOT_GLYPH := {"attack":"A", "special":"S", "cast":"C", "dash":"D", "plea":"P"}
const SLOT_NAME := {"attack":"Attack", "special":"Special", "cast":"Cast", "dash":"Dash", "plea":"Plea"}
## Round 3 P2c: the number each boon changes, shown as its own row under the sentence (label left, value right,
## in the rarity colour), like the stat line on a Hades boon card. The value uses the same val x rarity as the
## sentence; a format without % is shown as written (boons whose effect has no number).
const BOON_STAT := {
	"B1": ["Damage to Rimed foes", "+%d %%"], "B2": ["Rime per Special", "+%d"], "B3": ["Rime per shard", "+%d"],
	"B4": ["Rime from the frost trail", "+%d"], "B5": ["Blizzard damage", "%d"], "B6": ["Shatter burst damage", "+%d %%"],
	"B7": ["Damage Rimed foes deal you", "-%d %%"], "B8": ["Rime stack limit", "%d"],
	"H1": ["Scorch damage", "%d / s"], "H2": ["Fire ring damage", "%d"], "H3": ["Shard detonation damage", "%d"],
	"H4": ["Dash-strike fire damage", "+%d"], "H5": ["Kiln column damage", "%d"], "H6": ["Scorch explosion damage", "+%d %%"],
	"H7": ["Heat-shield absorbs", "%d"], "H8": ["Damage to full-Scorch foes", "+%d %%"],
	"D1": ["Root time", "%.1f s"], "D2": ["Bloom motes", "%d"], "D3": ["Thorn patch damage", "%d"],
	"D4": ["Healing per mote", "+%d HP"], "D5": ["Root time", "%d s"], "D6": ["Mote healing", "+%d %%"],
	"D7": ["Damage to rooted foes", "+%d %%"], "D8": ["Bloom", "lasts longer, spreads"],
	"N1": ["Backstab damage", "×1.5 crit"], "N2": ["Cloak time", "0.8 s"], "N3": ["Blind time", "%d s"],
	"N4": ["Decoy taunt time", "%d s"], "N5": ["Guaranteed crits", "%d s"], "N6": ["Umbra crit damage", "+%d %%"],
	"N7": ["Chance to be hit", "-%d %%"], "N8": ["Decoy burst", "applies Umbra"],
}

var hud_root: Control       # whole in-game HUD (hidden on the title screen)
var hp_bar: ProgressBar
var plea_bar: ProgressBar
var curr_lbl: Label
var room_lbl: Label
var boon_lbl: Label           # kept for tests/back-compat (hidden); the column below is what shows
var boon_col: VBoxContainer
var prompt_lbl: Label
var boss_box: VBoxContainer
const BOSS_X := 580.0
var boss_bar: ProgressBar
var dlg_box: Control          # whole conversation layer (dim + portrait + nameplate + text box)
var dlg_who: Label
var dlg_title: Label
var dlg_txt: Label
var dlg_portrait: TextureRect
var dlg_plate: PanelContainer
var dlg_card: PanelContainer
var dlg_next: Polygon2D
var hp_lbl: Label
var modal: Control            # the one active overlay
var _dim: Control
var paused := false
var _modal_name := ""
var _last_line := {"who":"", "text":""}
var _ebars: Control           # round 3 P3: enemy health bars (drawn over the 3D view)
var _btn_w := 1030.0          # button / paragraph width of the open modal (narrower for a choice beside a portrait)
var _room_tw: Tween
var _modal_talk := false      # the open modal is a choice someone is asking you (their line stays up under it)
var _reopening := false
var _edge_cache := {}         # portrait texture -> rightmost opaque column (0..1)

# ---------------------------------------------------------------- frame helpers
## Ornament drawn over a panel: inner hairline inset, corner studs (Hades-like double frame).
class Ornament extends Control:
	var col := Color(0.86, 0.68, 0.36)
	var inset := 7.0
	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	var mx := 0.0   # the PanelContainer's content margins: this control is laid out INSIDE them,
	var my := 0.0   # so draw outward by that much (iter-01 eval: hairline ran through the text)
	var mr := -1.0  # right / bottom margins when they differ from left / top (-1 = same)
	var mb := -1.0
	func _draw() -> void:
		var r_ := mx if mr < 0.0 else mr; var b_ := my if mb < 0.0 else mb
		var o := Vector2(-mx, -my); var full := size + Vector2(mx + r_, my + b_)
		var r := Rect2(o + Vector2(inset, inset), full - Vector2(inset, inset) * 2.0)
		if r.size.x < 20 or r.size.y < 20: return
		draw_rect(r, Color(col, 0.55), false, 1.0)
		for c in [o, o + Vector2(full.x, 0), o + Vector2(0, full.y), o + full]:
			var p: Vector2 = c
			var d := 7.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3), p + Vector2(3, 0), p + Vector2(0, 3), p + Vector2(-3, 0)]), Color(0.1, 0.06, 0.04))

## A boon / god diamond icon with a glyph in the middle.
class Diamond extends Control:
	var col := Color.WHITE
	var glyph := ""
	var font: Font
	var fsize := 22
	var slot := ""     # round 3 P2c: when set, a drawn symbol (72x72, frame gold) replaces the letter
	var sym_s := 36.0  # half the symbol box (36 on the cards; round 4 M2.2: 23 in the HUD column = ~44 px symbols)
	const ICON_GOLD := Color(0.86, 0.68, 0.36)
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		var r: float = min(size.x, size.y) * 0.5 - 2.0
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		draw_colored_polygon(pts, Color(0.06, 0.05, 0.07, 0.95))
		var ri := r * 0.72
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -ri), c + Vector2(ri, 0), c + Vector2(0, ri), c + Vector2(-ri, 0)]), Color(col.darkened(0.45), 0.95))
		pts.append(pts[0])
		draw_polyline(pts, ICON_GOLD, 2.0, true)
		if slot != "":
			_symbol(c, sym_s)
			return
		if font and glyph != "":
			var ts := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
			draw_string_outline(font, c + Vector2(-ts.x * 0.5, ts.y * 0.32), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, Color(0, 0, 0, 0.9))
			draw_string(font, c + Vector2(-ts.x * 0.5, ts.y * 0.32), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1, 0.96, 0.88))

	# ---- round 3 P2c slot symbols (own drawing): strike = blade, special = ring, cast = spark, dash = wing,
	# plea = flame, passive = star, upgrade = chevrons. s = half the 72 px icon box.
	func _poly(c: Vector2, s: float, pts: Array, rot := 0.0, fill := ICON_GOLD) -> void:
		var out := PackedVector2Array()
		for p in pts: out.append(c + (Vector2(p[0], p[1]) * s).rotated(rot))
		var line := out.duplicate(); line.append(out[0])
		draw_polyline(line, Color(0, 0, 0, 0.85), 5.0, true)
		draw_colored_polygon(out, fill)
	func _symbol(c: Vector2, s: float) -> void:
		var dk := Color(0.10, 0.07, 0.06)
		match slot:
			"attack":   # a short blade, point up-right
				var rot := PI * 0.25
				_poly(c, s, [[0.0, -0.95], [0.15, -0.72], [0.15, 0.3], [-0.15, 0.3], [-0.15, -0.72]], rot)
				_poly(c, s, [[-0.45, 0.3], [0.45, 0.3], [0.45, 0.44], [-0.45, 0.44]], rot)
				_poly(c, s, [[-0.08, 0.44], [0.08, 0.44], [0.08, 0.8], [-0.08, 0.8]], rot)
				draw_circle(c + (Vector2(0, 0.9) * s).rotated(rot), 0.12 * s, ICON_GOLD)
				draw_line(c + (Vector2(0, -0.7) * s).rotated(rot), c + (Vector2(0, 0.25) * s).rotated(rot), dk, 2.0, true)
			"special":  # a ring with a gem on top
				draw_arc(c, 0.6 * s, 0.0, TAU, 48, Color(0, 0, 0, 0.85), 0.3 * s, true)
				draw_arc(c, 0.6 * s, 0.0, TAU, 48, ICON_GOLD, 0.19 * s, true)
				_poly(c, s, [[0.0, -0.98], [0.2, -0.72], [0.0, -0.48], [-0.2, -0.72]])
			"cast":     # a four-point spark with small rays
				_poly(c, s, [[0.0, -0.95], [0.16, -0.16], [0.95, 0.0], [0.16, 0.16], [0.0, 0.95], [-0.16, 0.16], [-0.95, 0.0], [-0.16, -0.16]])
				for k in 4:
					var a := PI * 0.25 + k * PI * 0.5
					draw_line(c + Vector2(cos(a), sin(a)) * 0.38 * s, c + Vector2(cos(a), sin(a)) * 0.66 * s, ICON_GOLD, 3.0, true)
			"dash":     # a swept wing with feather notches
				_poly(c, s, [[-0.85, 0.55], [-0.55, -0.05], [-0.1, -0.55], [0.55, -0.85], [0.95, -0.8], [0.6, -0.55], [0.85, -0.45],
					[0.45, -0.22], [0.7, -0.08], [0.25, 0.1], [0.45, 0.25], [-0.05, 0.38], [0.1, 0.5], [-0.45, 0.55]])
			"plea":     # a flame with a darker heart
				_poly(c, s, [[0.05, -0.98], [0.3, -0.55], [0.55, -0.15], [0.6, 0.25], [0.45, 0.62], [0.15, 0.85], [-0.15, 0.85],
					[-0.45, 0.62], [-0.6, 0.25], [-0.5, -0.1], [-0.3, 0.1], [-0.25, -0.35], [-0.05, -0.55]])
				_poly(c, s, [[0.0, -0.15], [0.22, 0.22], [0.28, 0.5], [0.1, 0.7], [-0.1, 0.7], [-0.28, 0.5], [-0.2, 0.2]], 0.0, Color(0.55, 0.2, 0.08))
			"upgrade":  # two chevrons pointing up
				for k in 2:
					var y := -0.5 + k * 0.55
					_poly(c, s, [[0.0, y - 0.35], [0.7, y + 0.3], [0.45, y + 0.3], [0.0, y - 0.08], [-0.45, y + 0.3], [-0.7, y + 0.3]])
			_:          # passive: an eight-point star
				var pts := []
				for k in 16:
					var a := -PI * 0.5 + k * PI / 8.0
					var rr := 0.92 if k % 2 == 0 else 0.42
					if k % 4 == 2: rr = 0.62
					pts.append([cos(a) * rr, sin(a) * rr])
				_poly(c, s, pts)

func _slate(alpha := 0.96, border := GOLD, bw := 2, margin := 22) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(SLATE.r, SLATE.g, SLATE.b, alpha)
	s.border_color = border; s.set_border_width_all(bw)
	s.set_corner_radius_all(1)
	s.shadow_color = Color(0, 0, 0, 0.6); s.shadow_size = 12
	s.set_content_margin_all(margin)
	return s

func _framed(p: PanelContainer, style: StyleBoxFlat = null) -> PanelContainer:
	var st: StyleBoxFlat = style if style else _slate()
	p.add_theme_stylebox_override("panel", st)
	var o := Ornament.new()
	o.mx = st.content_margin_left; o.my = st.content_margin_top
	o.mr = st.content_margin_right; o.mb = st.content_margin_bottom
	o.name = "Ornament"
	p.add_child(o)
	return p

func _lbl(text: String, font: Font, size: int, col: Color, outline := 5) -> Label:
	var l := Label.new(); l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", outline)
	if outline == 0:   # ink on parchment: no theme drop-shadow (it smudged the dialogue text once the theme reached the HUD)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return l

func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = FONT_BODY
	th.default_font_size = 24
	th.set_stylebox("panel", "PanelContainer", _slate())
	th.set_stylebox("panel", "Panel", _slate())
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var b := StyleBoxFlat.new()
		b.bg_color = {"normal": Color(0.10, 0.09, 0.11, 0.95), "hover": Color(0.20, 0.15, 0.12, 0.98), "pressed": Color(0.32, 0.20, 0.10), "focus": Color(0.16, 0.12, 0.10), "disabled": Color(0.08, 0.07, 0.08)}[st]
		b.border_color = Color(0.55, 0.43, 0.25) if st == "normal" else (GOLD_HI if st != "disabled" else Color(0.3, 0.27, 0.24))
		b.set_border_width_all(1 if st == "normal" else 2)
		b.set_corner_radius_all(1)
		b.content_margin_left = 18; b.content_margin_right = 18; b.content_margin_top = 9; b.content_margin_bottom = 9
		if st == "focus": b.draw_center = false
		th.set_stylebox(st, "Button", b)
	th.set_font("font", "Button", FONT_BOLD)
	th.set_color("font_color", "Button", BONE)
	th.set_color("font_hover_color", "Button", GOLD_HI)
	th.set_color("font_focus_color", "Button", GOLD_HI)
	th.set_color("font_outline_color", "Button", INK)
	th.set_constant("outline_size", "Button", 4)
	th.set_color("font_outline_color", "Label", INK)
	th.set_constant("outline_size", "Label", 5)
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.04, 0.03, 0.03, 0.92)
	bg.border_color = Color(0, 0, 0); bg.set_border_width_all(2)
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.80, 0.16, 0.12)
	th.set_stylebox("background", "ProgressBar", bg)
	th.set_stylebox("fill", "ProgressBar", fill)
	th.set_color("font_outline_color", "ProgressBar", INK)
	th.set_constant("outline_size", "ProgressBar", 4)
	return th

func _ready() -> void:
	add_to_group("hud")
	layer = 10
	# round 3 P2a (QA 2 S1): the UI must keep running while the tree is paused, or the pause menu is
	# dead and the second Esc never arrives. Gameplay nodes (world, player, enemies) stay pausable.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var th := _make_theme()
	if get_tree() and get_tree().root: get_tree().root.theme = th
	# v2.2: a CanvasLayer breaks theme inheritance, so modal buttons fell back to Godot's default font.
	# Give every top-level Control of this layer the game theme.
	child_entered_tree.connect(func(n: Node) -> void:
		if n is Control and (n as Control).theme == null: (n as Control).theme = th)
	_build_hud()
	Game.hp_changed.connect(_on_hp)
	Game.plea_changed.connect(_on_plea)
	Game.currency_changed.connect(_on_curr)
	Game.boons_changed.connect(_on_boons)

# ---------------- HUD ----------------
func _bar(w: float, h: float, fill: Color, top: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var f := StyleBoxFlat.new(); f.bg_color = fill
	f.border_color = top; f.border_width_top = 2
	b.add_theme_stylebox_override("fill", f)
	b.add_theme_stylebox_override("background", _bar_bg(Color(0.05, 0.03, 0.03, 0.92)))
	var cap := BarCaps.new(); cap.name = "Caps"
	b.add_child(cap)
	return b

## Round 4 M2.3: bar track with a 3 px gold frame drawn just outside the bar (the fill is never covered).
const BAR_FRAME := Color(0.839, 0.667, 0.353)   # #d6aa5a
func _bar_bg(track: Color) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new(); bg.bg_color = track
	bg.border_color = BAR_FRAME; bg.set_border_width_all(3)
	bg.expand_margin_left = 3; bg.expand_margin_right = 3; bg.expand_margin_top = 3; bg.expand_margin_bottom = 3
	return bg

## End caps on a bar: a gold diamond stud with a dark heart at each end, over the frame.
class BarCaps extends Control:
	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var hh := size.y * 0.5 + 7.0
		var w := hh * 0.62
		for x in [-3.0, size.x + 3.0]:
			var c := Vector2(x, size.y * 0.5)
			var pts := PackedVector2Array([c + Vector2(0, -hh), c + Vector2(w, 0), c + Vector2(0, hh), c + Vector2(-w, 0)])
			draw_colored_polygon(pts, Color(0.839, 0.667, 0.353))
			var o := pts.duplicate(); o.append(pts[0])
			draw_polyline(o, Color(0.05, 0.03, 0.02, 0.9), 1.5, true)
			var hi := hh * 0.38; var wi := w * 0.38
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -hi), c + Vector2(wi, 0), c + Vector2(0, hi), c + Vector2(-wi, 0)]), Color(0.18, 0.09, 0.05))

func _build_hud() -> void:
	var root := Control.new()
	root.name = "HUD"
	hud_root = root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- bottom-left: Plea gauge (thin, gold) over a long slim health bar + "hp / max" ---
	var hv := VBoxContainer.new(); hv.add_theme_constant_override("separation", 8)
	hv.position = Vector2(44, 1080 - 114)
	root.add_child(hv)
	var prow := HBoxContainer.new(); prow.add_theme_constant_override("separation", 12)
	hv.add_child(prow)
	var pl := _lbl("PLEA", FONT_HEAD, 34, GOLD, 6)   # round 3: >= 20 px glyphs (textcheck)
	pl.custom_minimum_size = Vector2(104, 0)
	prow.add_child(pl)
	plea_bar = _bar(290, 14, GOLD, GOLD_HI)
	plea_bar.add_theme_stylebox_override("background", _bar_bg(Color(0.30, 0.22, 0.12, 0.95)))   # visible empty track
	plea_bar.min_value = 0; plea_bar.max_value = 100; plea_bar.value = 0
	prow.add_child(plea_bar)
	var hrow := HBoxContainer.new(); hrow.add_theme_constant_override("separation", 16)
	hv.add_child(hrow)
	hp_bar = _bar(440, 24, Color(0.78, 0.13, 0.10), Color(1.0, 0.45, 0.32))
	hp_bar.min_value = 0; hp_bar.max_value = 80; hp_bar.value = 80
	hrow.add_child(hp_bar)
	hp_lbl = _lbl("80 / 80", FONT_BOLD, 32, Color(1.0, 0.95, 0.88), 8)
	hrow.add_child(hp_lbl)

	# --- left edge: boon diamonds (one per slot) with the boon name next to each ---
	boon_col = VBoxContainer.new()
	boon_col.position = Vector2(30, 290)
	boon_col.add_theme_constant_override("separation", 6)   # round 4: 58 px icons; 10 rows still end above the PLEA row (y 966)
	root.add_child(boon_col)
	boon_lbl = Label.new(); boon_lbl.visible = false; root.add_child(boon_lbl)

	# --- bottom-right: currencies ---
	curr_lbl = _lbl("", FONT_BOLD, 28, BONE, 8)
	curr_lbl.position = Vector2(1920 - 1144, 1080 - 66)
	curr_lbl.custom_minimum_size = Vector2(1100, 0)
	curr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(curr_lbl)

	# --- room nameplate: shows on entry, then fades (Hades keeps the top of the screen clear) ---
	room_lbl = _lbl("", FONT_HEAD, 38, GOLD_HI, 9)
	room_lbl.position = Vector2(0, 34)
	room_lbl.custom_minimum_size = Vector2(1920, 0)
	room_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(room_lbl)

	prompt_lbl = _lbl("", FONT_BOLD, 28, GOLD_HI, 7)
	prompt_lbl.position = Vector2(0, 700)
	prompt_lbl.custom_minimum_size = Vector2(1920, 0)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_lbl)

	# --- boss bar: top centre, name above ---
	# round 5 (spec 5 M2.2, QA 4 bug 4): name 30 px at y 18-52, bar 760x18 at y 58-76 (x 580-1340); nothing below
	# y 100, so the bar no longer crosses the Kilnwarden's head; the room label hides while the bar shows.
	boss_box = VBoxContainer.new()
	boss_box.position = Vector2(BOSS_X, 18)
	boss_box.custom_minimum_size = Vector2(760, 0)
	boss_box.add_theme_constant_override("separation", 4)
	boss_box.visible = false
	root.add_child(boss_box)
	var bn := _lbl("THE KILNWARDEN", FONT_HEAD, 32, GOLD_HI, 7)   # round 6 A4.2: 32 px (caps >= 20)
	bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bn.custom_minimum_size = Vector2(760, 36)
	boss_box.add_child(bn)
	# round 3 P2b: bright red fill, 2 px gold frame; round 5: 760x18
	boss_bar = _bar(760, 18, Color(0.90, 0.13, 0.08), Color(1.0, 0.45, 0.28))
	var bbg := (boss_bar.get_theme_stylebox("background") as StyleBoxFlat).duplicate() as StyleBoxFlat
	bbg.border_color = GOLD; bbg.set_border_width_all(2)
	bbg.bg_color = Color(0.10, 0.03, 0.03, 0.95)
	boss_bar.add_theme_stylebox_override("background", bbg)
	boss_box.add_child(boss_bar)

	_build_dialogue(root)
	# round 3 P2b: the boss name + bar sit ABOVE the conversation dim, so they never read dimmed
	root.move_child(boss_box, -1)
	_build_enemy_bars(root)
	_build_door_marks(root)

## Round 3 P3: every enemy that has taken damage shows a 64x8 px health bar over its head
## (red fill on a dark track), drawn on the HUD so its size is fixed in screen pixels. Hidden with the
## rest of the HUD chrome under talk and menus.
func _build_enemy_bars(root: Control) -> void:
	_ebars = Control.new()
	_ebars.name = "EnemyBars"
	_ebars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ebars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ebars.draw.connect(_draw_enemy_bars)
	root.add_child(_ebars)
	root.move_child(_ebars, 0)

const _BAR_H := {"lunger": 1.75, "lobber": 2.05, "brute": 2.45, "elite": 2.7, "exploder": 1.35}
const BAR_FADE_A := 0.4        # round 6 (spec A2): a bar under a live damage number drops to this alpha
var bar_log := []              # round 6: the bars of the last draw [{e, rect, frac, alpha, over}] (tests read it)

## round 6 (spec A2): live damage-number glyph boxes on screen (viewport px)
func number_boxes(cam: Camera3D) -> Array:
	var out := []
	for d in get_tree().get_nodes_in_group("damage_number"):
		if not is_instance_valid(d) or d.is_queued_for_deletion() or not d.visible: continue
		var l = d.get("label")
		if l == null or float(l.modulate.a) <= 0.05 or not d.has_method("screen_box"): continue
		var b: Rect2 = d.screen_box(cam)
		if b.size.x > 0.0: out.append({"d": d, "box": b})
	return out

## the enemy bars to draw this frame: one per live enemy that is damaged OR carries a status (round 6 A1.1).
## A bar that a live number crosses is drawn at BAR_FADE_A, so the number reads on top (the reference prints
## numbers over bars; ours drew the 2D bar over the 3D number).
func enemy_bar_rects(cam: Camera3D) -> Array:
	var out := []
	if cam == null: return out
	var nums := number_boxes(cam)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node3D) or not e.get("alive"): continue
		var kv = e.get("kind")   # the Kilnwarden (kilnwarden.gd) has no "kind": String(null) threw every frame of the boss fight
		if kv == null or String(kv) == "boss": continue   # the boss has its own bar
		var k := String(kv)
		var hp := float(e.get("hp")); var mx := float(e.get("maxhp"))
		if mx <= 0.0 or hp <= 0.0: continue
		var sts := Status.active_on(e)
		if hp >= mx and sts.is_empty(): continue
		var top: Vector3 = (e as Node3D).global_position + Vector3(0, float(_BAR_H.get(k, 1.9)), 0)
		if cam.is_position_behind(top): continue
		var p := cam.unproject_position(top)
		var r := Rect2(p.x - 32.0, p.y - 4.0, 64.0, 8.0)   # canvas px (= 1080p px with the canvas_items stretch)
		var over := false
		for n in nums:
			if (n.box as Rect2).intersects(r.grow(1.0)): over = true; break
		out.append({"e": e, "rect": r, "frac": clampf(hp / mx, 0.0, 1.0), "alpha": BAR_FADE_A if over else 1.0,
			"over": over, "statuses": sts, "top": p, "icons": status_icon_layout(r, sts)})
	return out

# ---------------- round 6 (spec A1.1, sean msg 38302): status icons over the enemy bar ----------------
const ICON_D := 26.0           # disc diameter at 1920x1080 (>= 24)
const ICON_GAP := 6.0          # between icons in the row
const ICON_LIFT := 4.0         # gap between the bar frame and the row
const ICON_COUNT_PX := 30      # Rime stack digits: Fira Sans Bold 30 px -> digit caps 20.7 px (>= 20)
const ICON_COUNT_OUTLINE := 10 # outline size (5 px of black each side)
const FONT_ICON_NUM := preload("res://art/fonts/FiraSans-Bold.ttf")
var _icon_t := 0.0             # game time for the frozen pulse (stops while paused)

## one row, centred over the bar: [{id, centre, disc (Rect2), count, count_rect, frozen, frac}]
func status_icon_layout(bar: Rect2, sts: Array) -> Array:
	var items := []
	var w := 0.0
	for s in sts:
		var cnt := ""
		if String(s.id) == "rime": cnt = str(int(s.stacks))
		var cw := 0.0
		if cnt != "": cw = FONT_ICON_NUM.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, ICON_COUNT_PX).x + 3.0
		items.append({"s": s, "cnt": cnt, "cw": cw})
		w += ICON_D + cw
	if items.is_empty(): return []
	w += ICON_GAP * float(items.size() - 1)
	var x := bar.get_center().x - w * 0.5
	var cy := bar.position.y - 1.0 - ICON_LIFT - ICON_D * 0.5
	var out := []
	for it in items:
		var c := Vector2(x + ICON_D * 0.5, cy)
		var disc := Rect2(c - Vector2(ICON_D, ICON_D) * 0.5, Vector2(ICON_D, ICON_D))
		var cr := Rect2()
		if it.cnt != "":
			var dh := float(ICON_COUNT_PX) * 0.69   # Fira Sans digit height
			cr = Rect2(Vector2(disc.end.x + 3.0, cy - dh * 0.5), Vector2(float(it.cw) - 3.0, dh))
		out.append({"id": String(it.s.id), "centre": c, "disc": disc, "count": it.cnt, "count_rect": cr,
			"frozen": bool(it.s.get("frozen", false)), "frac": float(it.s.get("frac", 1.0))})
		x += ICON_D + float(it.cw) + ICON_GAP
	return out

func _draw_enemy_bars() -> void:
	var cam := get_viewport().get_camera_3d()
	bar_log = enemy_bar_rects(cam)
	for b in bar_log:
		var r: Rect2 = b.rect
		var a: float = b.alpha
		_ebars.draw_rect(r.grow(1.0), Color(0, 0, 0, 0.9 * a))
		_ebars.draw_rect(r, Color(0.16, 0.05, 0.05, 0.95 * a))
		_ebars.draw_rect(Rect2(r.position, Vector2(r.size.x * float(b.frac), r.size.y)), Color(0.92, 0.16, 0.10, a))
		_draw_status_icons(b)

# ---------------- round 6 (spec A1.2): first-time status explainer strip ----------------
## The first time each status lands on any enemy in a run, one strip under the boss-bar zone says what it does:
## icon + NAME in the god colour + Status.short_line (built from the game's numbers). 4 s of game time, 0.4 s fade,
## queued, never under a menu, never during the plane card's hold (any visible node in group "plane_card"),
## switch in Options ("Status hints"). Text 30 px (caps 20.7 px; the spec's 26 px measures 18 px caps).
const HINT_Y := 196.0
const HINT_H := 48.0
const HINT_HOLD := 4.0
const HINT_FADE := 0.4
const HINT_PX := 30
const HINT_ICON := 28.0
var _hint_box: PanelContainer
var _hint_id := ""
var _hint_queue := []
var _hint_t := 0.0
var hint_log := []             # [{id, text}] every strip shown this session (tests)

func status_hints_on() -> bool:
	return bool(Save.data.get("status_hints", true))

## enemy.gd calls this (group "hud") whenever a status lands
func status_landed(id: String) -> void:
	if not status_hints_on(): return
	var run = get_tree().get_first_node_in_group("run")
	if run == null or not is_instance_valid(run): return
	var seen: Dictionary = run.get_meta("status_seen", {})
	if seen.has(id): return
	seen[id] = true
	run.set_meta("status_seen", seen)
	_hint_queue.append(id)

func _plane_card_up() -> bool:
	for n in get_tree().get_nodes_in_group("plane_card"):
		if not is_instance_valid(n) or not n.is_inside_tree(): continue
		if n.has_method("showing"):
			if bool(n.showing()): return true
		elif n.get("visible") == null or bool(n.get("visible")):
			return true
	return false

func _hint_tick(dt: float) -> void:
	if _hint_box and is_instance_valid(_hint_box):
		if get_tree().paused: return
		var block := modal != null and is_instance_valid(modal)
		_hint_box.visible = not block
		if block: return
		_hint_t += dt
		var a := 1.0
		if _hint_t > HINT_HOLD: a = 1.0 - (_hint_t - HINT_HOLD) / HINT_FADE
		_hint_box.modulate.a = clampf(a, 0.0, 1.0)
		var vw := get_viewport().get_visible_rect().size.x
		_hint_box.position = Vector2(roundf((vw - _hint_box.size.x) * 0.5), HINT_Y)
		if _hint_t >= HINT_HOLD + HINT_FADE:
			_hint_box.queue_free(); _hint_box = null; _hint_id = ""
		return
	if _hint_queue.is_empty() or get_tree().paused or (modal != null and is_instance_valid(modal)) or _plane_card_up(): return
	if not hud_root or not hud_root.visible: return
	_show_hint(String(_hint_queue.pop_front()))

func _show_hint(id: String) -> void:
	var pc := PanelContainer.new()
	pc.name = "StatusHint"
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.025, 0.03, 0.8)
	sb.content_margin_left = 16; sb.content_margin_right = 20; sb.content_margin_top = 4; sb.content_margin_bottom = 4
	sb.set_corner_radius_all(4)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(0, HINT_H)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(row)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(HINT_ICON, HINT_ICON)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.draw.connect(func(): draw_status_icon(ic, id, ic.size * 0.5, HINT_ICON))
	row.add_child(ic)
	var nm := _lbl(Status.status_name(id).to_upper(), FONT_BOLD, HINT_PX, Status.color(id), 4)
	nm.name = "HintName"
	row.add_child(nm)
	var tx := _lbl(Status.short_line(id), FONT_BOLD, HINT_PX, BONE, 4)
	tx.name = "HintText"
	row.add_child(tx)
	hud_root.add_child(pc)
	pc.reset_size()
	var vw := get_viewport().get_visible_rect().size.x
	pc.position = Vector2(roundf((vw - pc.get_combined_minimum_size().x) * 0.5), HINT_Y)
	_hint_box = pc
	_hint_id = id
	_hint_t = 0.0
	hint_log.append({"id": id, "text": Status.short_line(id)})

## the strip's box and its two text labels' boxes (canvas px), or {} when none is up (tests / textcheck)
func hint_layout() -> Dictionary:
	if _hint_box == null or not is_instance_valid(_hint_box) or not _hint_box.visible: return {}
	var out := {"id": _hint_id, "box": _hint_box.get_global_rect(), "alpha": _hint_box.modulate.a}
	var nm := _hint_box.find_child("HintName", true, false)
	var tx := _hint_box.find_child("HintText", true, false)
	if nm: out["name"] = (nm as Control).get_global_rect()
	if tx: out["text"] = (tx as Control).get_global_rect()
	return out

func _draw_status_icons(b: Dictionary) -> void:
	var a: float = float(b.alpha)
	for ic in b.get("icons", []):
		draw_status_icon(_ebars, String(ic.id), ic.centre, ICON_D, float(ic.frac), bool(ic.frozen), a)
		if String(ic.count) != "":
			var cr: Rect2 = ic.count_rect
			var base := Vector2(cr.position.x, cr.end.y)
			_ebars.draw_string_outline(FONT_ICON_NUM, base, ic.count, HORIZONTAL_ALIGNMENT_LEFT, -1, ICON_COUNT_PX,
				ICON_COUNT_OUTLINE, Color(0, 0, 0, a))
			_ebars.draw_string(FONT_ICON_NUM, base, ic.count, HORIZONTAL_ALIGNMENT_LEFT, -1, ICON_COUNT_PX, Color(1, 1, 1, a))

## one status icon (dark disc, ring in the god colour, own glyph) on canvas item ci; also used by the explainer
## strip, the keyword boxes and the Status page. frac < 1: the ring is an arc of the time left. All own drawing.
func draw_status_icon(ci: CanvasItem, id: String, c: Vector2, d: float, frac := 1.0, frozen := false, a := 1.0) -> void:
	var col := Status.color(id)
	col.a = a
	var sc := d / ICON_D
	if frozen:
		sc *= 1.0 + 0.125 * (1.0 - cos(TAU * 2.0 * _icon_t))   # 1 -> 1.25 at 2 Hz
	var r := d * 0.5 * (sc / (d / ICON_D))
	ci.draw_circle(c, r, Color(col.r, col.g, col.b, a) if frozen else Color(0, 0, 0, 0.78 * a))
	if id in ["scorch", "bloom", "blind"] and frac < 0.999:
		ci.draw_arc(c, r - 1.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.28 * a), 2.0 * sc, true)
		ci.draw_arc(c, r - 1.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(frac, 0.0, 1.0), 40, col, 2.0 * sc, true)
	else:
		ci.draw_arc(c, r - 1.0, 0.0, TAU, 40, col, 2.0 * sc, true)
	var g := Color(INK.r, INK.g, INK.b, a) if frozen else col
	_draw_glyph(ci, id, c, sc, g)

func _draw_glyph(ci: CanvasItem, id: String, c: Vector2, s: float, g: Color) -> void:
	match id:
		"rime":   # six-arm snowflake, 18 px tall
			for i in 3:
				var ang := PI * 0.5 + float(i) * PI / 3.0
				var dv := Vector2(cos(ang), sin(ang)) * 9.0 * s
				ci.draw_line(c - dv, c + dv, g, 2.0 * s, true)
				for sgn in [-1.0, 1.0]:
					var m: Vector2 = c + dv * 0.55 * sgn
					var dn: Vector2 = dv.normalized() * sgn
					ci.draw_line(m, m + dn.rotated(0.8) * 3.6 * s, g, 1.6 * s, true)
					ci.draw_line(m, m + dn.rotated(-0.8) * 3.6 * s, g, 1.6 * s, true)
		"scorch":   # flame, 17.5 px tall, lighter inner tongue
			var pts := PackedVector2Array()
			for q in [Vector2(0, -9), Vector2(2.5, -5.5), Vector2(5, -1.5), Vector2(5.6, 2.2), Vector2(4.4, 5.6),
					Vector2(2.0, 7.9), Vector2(0, 8.5), Vector2(-2.0, 7.9), Vector2(-4.4, 5.6), Vector2(-5.6, 2.2),
					Vector2(-4.6, -1.0), Vector2(-3.0, -3.0), Vector2(-1.6, -1.0), Vector2(-1.0, -5.0)]:
				pts.append(c + q * s)
			ci.draw_colored_polygon(pts, g)
			var inner := PackedVector2Array()
			for q in [Vector2(0, -1.5), Vector2(2.4, 2.6), Vector2(2.2, 5.6), Vector2(0, 7.0), Vector2(-2.2, 5.6), Vector2(-2.4, 2.6)]:
				inner.append(c + q * s)
			ci.draw_colored_polygon(inner, g.lerp(Color(1, 0.95, 0.8, g.a), 0.6))
		"bloom":   # sprout with two leaves, 17 px tall
			ci.draw_line(c + Vector2(0, 8.5) * s, c + Vector2(0, -3.0) * s, g, 2.0 * s, true)
			ci.draw_line(c + Vector2(-5, 8.5) * s, c + Vector2(5, 8.5) * s, g, 1.6 * s, true)
			for leaf in [[Vector2(-4.6, -3.0), -0.6], [Vector2(4.4, -5.6), 0.7]]:
				var lp := PackedVector2Array()
				for k in 12:
					var t := TAU * float(k) / 12.0
					lp.append(c + (leaf[0] + Vector2(cos(t) * 4.6, sin(t) * 2.3).rotated(leaf[1])) * s)
				ci.draw_colored_polygon(lp, g)
		"umbra":   # crescent: outer disc (r 8.5) minus an offset inner disc
			var R := 8.5; var ic := Vector2(4.2, -2.6); var ir := 7.2
			var dd := ic.length(); var th := ic.angle()
			var al := acos(clampf((R * R + dd * dd - ir * ir) / (2.0 * R * dd), -1.0, 1.0))
			var poly := PackedVector2Array()
			for k in 25:   # the visible outer arc, away from the inner disc
				var t := th + al + (TAU - 2.0 * al) * float(k) / 24.0
				poly.append(c + Vector2(cos(t), sin(t)) * R * s)
			var p1 := Vector2(cos(th + al), sin(th + al)) * R
			var p2 := Vector2(cos(th - al), sin(th - al)) * R
			var a0 := (p2 - ic).angle()
			var span := fposmod((p1 - ic).angle() - a0, TAU)
			var mid := a0 + span * 0.5
			if Vector2(cos(mid), sin(mid)).dot(-ic.normalized()) <= 0.0: span -= TAU   # take the arc facing the centre
			for k in range(1, 24):
				var t := a0 + span * float(k) / 24.0
				poly.append(c + (ic + Vector2(cos(t), sin(t)) * ir) * s)
			ci.draw_colored_polygon(poly, g)
		"blind":   # grey eye with a slash
			var ep := PackedVector2Array()
			for k in 25:
				var t := TAU * float(k) / 24.0
				ep.append(c + Vector2(cos(t) * 9.0, sin(t) * 5.0) * s)
			ci.draw_polyline(ep, g, 1.8 * s, true)
			ci.draw_circle(c, 2.6 * s, g)
			ci.draw_line(c + Vector2(-8, 7) * s, c + Vector2(8, -7) * s, g, 2.2 * s, true)

func _process(_dt: float) -> void:
	if not get_tree().paused: _icon_t += _dt
	_hint_tick(_dt)
	if _ebars and _ebars.is_visible_in_tree(): _ebars.queue_redraw()
	if _doormarks and _doormarks.is_visible_in_tree(): _doormarks.queue_redraw()
	_boss_bar_fade()

# ---------------- round 6 A4.3: the Kilnwarden's head never sits under an opaque boss bar ----------------
const BOSS_BAR_FADE := 0.4
var _boss_top := {}            # boss instance id -> local top height of its visible meshes (m)
var boss_bar_alpha := 1.0      # tests

## the boss's head box in canvas px (top of its visible meshes, 1 m tall, 2 m wide), or an empty Rect2
func boss_head_box(cam: Camera3D) -> Rect2:
	var b = get_tree().get_first_node_in_group("boss")
	if b == null or not is_instance_valid(b) or not (b is Node3D) or cam == null: return Rect2()
	var id: int = b.get_instance_id()
	if not _boss_top.has(id):
		var top := 0.0
		for m in (b as Node).find_children("*", "VisualInstance3D", true, false):
			if not (m as VisualInstance3D).visible or m == b.get("_tele"): continue
			var ab: AABB = (m as VisualInstance3D).get_aabb()
			var gt: Transform3D = (b as Node3D).global_transform.affine_inverse() * (m as Node3D).global_transform
			for i in 8: top = maxf(top, (gt * ab.get_endpoint(i)).y)
		_boss_top[id] = clampf(top, 1.0, 12.0)
	var g := (b as Node3D).global_position
	var head := g + Vector3(0, float(_boss_top[id]), 0)
	if cam.is_position_behind(head): return Rect2()
	var p1 := cam.unproject_position(head)
	var p0 := cam.unproject_position(head - Vector3(0, 1.0, 0))
	var pr := cam.unproject_position(head + cam.global_transform.basis.x * 1.0)
	var hw := maxf(8.0, absf(pr.x - p1.x))
	return Rect2(p1.x - hw, p1.y, hw * 2.0, maxf(8.0, p0.y - p1.y))

func _boss_bar_fade() -> void:
	if boss_box == null or not boss_box.visible:
		boss_bar_alpha = 1.0
		return
	var hb := boss_head_box(get_viewport().get_camera_3d())
	var want := BOSS_BAR_FADE if hb.size != Vector2.ZERO and hb.intersects(boss_box.get_global_rect()) else 1.0
	boss_bar_alpha = move_toward(boss_bar_alpha, want, 0.15)
	boss_box.modulate.a = boss_bar_alpha

# ---------------- round 5 (spec 5 M3.3 / M3.5): reward emblems over the lit doors ----------------
var _doormarks: Control
const DOOR_EMBLEM := 76.0      # px box of the drawn reward icon (>= 64)
const DOOR_LABEL_PX := 30      # label font px: caps measure 23 px (>= 21 glyphs; 26 px caps measured 18)
const DOOR_CHEVRON := 40.0     # edge chevron size (>= 28)

func _build_door_marks(root: Control) -> void:
	_doormarks = Control.new()
	_doormarks.name = "DoorMarks"
	_doormarks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_doormarks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doormarks.draw.connect(_draw_door_marks)
	root.add_child(_doormarks)
	root.move_child(_doormarks, 1)

func _run_node():
	return get_tree().get_first_node_in_group("run")

## Screen layout of the marks: one entry per lit door {door, text, emblem: Rect2, label: Rect2, door_px: Rect2,
## on_screen}, plus the chevron when no lit door is in frame. Shared by the drawing and the test.
func door_layout() -> Dictionary:
	var out := {"doors": [], "chevron": {}}
	var r = _run_node()
	var cam := get_viewport().get_camera_3d()
	if r == null or cam == null or not r.has_method("lit_doors") or String(r.get("awaiting")) != "doors": return out
	var lit: Array = r.lit_doors()
	if lit.is_empty(): return out
	var pulse := 1.0 + 0.045 * sin(Time.get_ticks_msec() * 0.0035)   # <= 10 % swing
	var scr := get_viewport().get_visible_rect().size   # the frame the marks must stay inside
	var any_on := false
	for d in lit:
		var g: Vector3 = d.gate.global_position
		if cam.is_position_behind(g): continue
		# the door's own frame on screen: veil bottom / top corners and the lintel ends
		var pts := [g + Vector3(-1.95, 0, 0.45), g + Vector3(1.95, 0, 0.45), g + Vector3(-1.95, 4.75, 0.45), g + Vector3(1.95, 4.75, 0.45),
			g + Vector3(-1.95, 0, -0.45), g + Vector3(1.95, 4.75, -0.45)]
		var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
		for q in pts:
			var sp := cam.unproject_position(q)
			lo = Vector2(min(lo.x, sp.x), min(lo.y, sp.y)); hi = Vector2(max(hi.x, sp.x), max(hi.y, sp.y))
		var door_px := Rect2(lo, hi - lo)
		var anchor := cam.unproject_position(g + Vector3(0, 4.75, 0.5))   # the lintel's top edge
		var text := String(d.reward.get("short", d.reward.get("label", "")))
		var tw := FONT_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, DOOR_LABEL_PX).x
		var lh := float(DOOR_LABEL_PX) * 1.25
		var es := DOOR_EMBLEM * pulse
		var stack_h := DOOR_EMBLEM + 6.0 + lh
		var top := anchor.y - 10.0 - stack_h
		if top < 8.0: top = 8.0          # near the top edge the marks slide down over the lintel, never off frame
		var ec := Vector2(anchor.x, top + DOOR_EMBLEM * 0.5)
		var emblem := Rect2(ec - Vector2(es, es) * 0.5, Vector2(es, es))
		var label := Rect2(Vector2(anchor.x - tw * 0.5, top + DOOR_EMBLEM + 6.0), Vector2(tw, lh))
		var on := Rect2(Vector2.ZERO, scr).encloses(emblem) and door_px.intersects(Rect2(Vector2.ZERO, scr))
		any_on = any_on or on
		out.doors.append({"door": d, "type": String(d.reward.get("type", "")), "text": text, "emblem": emblem,
			"label": label, "door_px": door_px, "on_screen": on, "pulse": pulse})
	if not any_on:
		# the nearest lit door, as seen from the hero: a chevron at the frame edge points at it
		var hero = r.get("player")
		var best = null; var bd := 1e9
		for d in lit:
			var dd: float = (d.threshold() - hero.global_position).length() if hero and is_instance_valid(hero) else 0.0
			if dd < bd: bd = dd; best = d
		if best != null:
			var tp := cam.unproject_position(best.gate.global_position + Vector3(0, 2.0, 0.5))
			var c := scr * 0.5
			var dir := (tp - c).normalized() if tp.distance_to(c) > 1.0 else Vector2.UP
			var m := 70.0
			var tx: float = INF if abs(dir.x) < 1e-4 else ((scr.x * 0.5 - m) / abs(dir.x))
			var ty: float = INF if abs(dir.y) < 1e-4 else ((scr.y * 0.5 - m) / abs(dir.y))
			var at: Vector2 = c + dir * min(tx, ty)
			out.chevron = {"pos": at, "dir": dir, "size": DOOR_CHEVRON, "text": "Doors"}
	return out

func _draw_door_marks() -> void:
	var L := door_layout()
	var ci := _doormarks
	for e in L.doors:
		if not bool(e.on_screen): continue   # round 6 A4.4: a door's marks are drawn only when its whole emblem box is on screen
		var a := 0.95 + 0.05 * (float(e.pulse) - 1.0) / 0.045   # alpha 0.90-1.00
		var er: Rect2 = e.emblem
		_draw_emblem(ci, String(e.type), er.get_center(), er.size.x * 0.5, a)
		var lr: Rect2 = e.label
		var base := Vector2(lr.position.x, lr.position.y + float(DOOR_LABEL_PX))
		ci.draw_string_outline(FONT_BOLD, base, String(e.text), HORIZONTAL_ALIGNMENT_LEFT, -1, DOOR_LABEL_PX, 7, Color(INK, 0.95))
		ci.draw_string(FONT_BOLD, base, String(e.text), HORIZONTAL_ALIGNMENT_LEFT, -1, DOOR_LABEL_PX, Color(GOLD_HI, a))
	if not L.chevron.is_empty():
		var ch: Dictionary = L.chevron
		var p: Vector2 = ch.pos; var dv: Vector2 = ch.dir; var sz: float = ch.size
		var nrm := Vector2(-dv.y, dv.x)
		var tip := p + dv * sz * 0.5
		var tri := PackedVector2Array([tip, p - dv * sz * 0.5 + nrm * sz * 0.55, p - dv * sz * 0.15, p - dv * sz * 0.5 - nrm * sz * 0.55])
		var ol := PackedVector2Array(tri)
		ol.append(tri[0])
		ci.draw_polyline(ol, INK, 7.0, true)
		ci.draw_colored_polygon(tri, GOLD_HI)
		var tw := FONT_BOLD.get_string_size("Doors", HORIZONTAL_ALIGNMENT_LEFT, -1, DOOR_LABEL_PX).x
		var lp := p - dv * (sz * 0.5 + 26.0) - Vector2(tw * 0.5, -float(DOOR_LABEL_PX) * 0.35)
		var vs := get_viewport().get_visible_rect().size
		lp.x = clampf(lp.x, 8.0, vs.x - tw - 8.0); lp.y = clampf(lp.y, float(DOOR_LABEL_PX) + 4.0, vs.y - 8.0)
		ci.draw_string_outline(FONT_BOLD, lp, "Doors", HORIZONTAL_ALIGNMENT_LEFT, -1, DOOR_LABEL_PX, 7, INK)
		ci.draw_string(FONT_BOLD, lp, "Doors", HORIZONTAL_ALIGNMENT_LEFT, -1, DOOR_LABEL_PX, GOLD_HI)

func _epoly(ci: CanvasItem, c: Vector2, s: float, pts: Array, col: Color) -> void:
	var pv := PackedVector2Array()
	for q in pts: pv.append(c + Vector2(q[0], q[1]) * s)
	ci.draw_colored_polygon(pv, col)

## The reward marks, in the HUD icon style: a dark backing with a gold rim, a flat coloured symbol inside.
## Boon uses the diamond of the boon cards.
func _draw_emblem(ci: CanvasItem, kind: String, c: Vector2, s: float, a: float) -> void:
	var rim := Color(GOLD, a); var dk := Color(0.07, 0.05, 0.05, 0.92 * a)
	if kind == "boon":
		var dia := [[0.0, -1.0], [1.0, 0.0], [0.0, 1.0], [-1.0, 0.0]]
		_epoly(ci, c, s * 1.06, dia, Color(0, 0, 0, 0.9 * a))
		_epoly(ci, c, s, dia, rim)
		_epoly(ci, c, s * 0.86, dia, dk)
		var st := []
		for k in 16:
			var an := -PI * 0.5 + k * PI / 8.0
			var rr := 0.92 if k % 2 == 0 else 0.42
			if k % 4 == 2: rr = 0.62
			st.append([cos(an) * rr, sin(an) * rr])
		_epoly(ci, c, s * 0.5, st, Color(GOLD_HI, a))
		return
	ci.draw_circle(c, s * 1.04, Color(0, 0, 0, 0.9 * a))
	ci.draw_circle(c, s, rim)
	ci.draw_circle(c, s * 0.86, dk)
	var k := s * 0.62
	match kind:
		"heal":   # a red cross
			var red := Color(0.90, 0.22, 0.18, a)
			ci.draw_rect(Rect2(c - Vector2(k * 0.28, k * 0.9), Vector2(k * 0.56, k * 1.8)), red)
			ci.draw_rect(Rect2(c - Vector2(k * 0.9, k * 0.28), Vector2(k * 1.8, k * 0.56)), red)
		"maxhp":  # a heart with a gold plus
			var hp := []
			for i in 36:
				var t := TAU * i / 36.0
				hp.append([16.0 * pow(sin(t), 3) / 17.0, -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)) / 17.0 + 0.05])
			_epoly(ci, c, k * 1.05, hp, Color(0.86, 0.18, 0.20, a))
			ci.draw_rect(Rect2(c + Vector2(k * 0.5, -k * 1.05), Vector2(k * 0.22, k * 0.7)), Color(GOLD_HI, a))
			ci.draw_rect(Rect2(c + Vector2(k * 0.26, -k * 0.81), Vector2(k * 0.7, k * 0.22)), Color(GOLD_HI, a))
		"grog":   # a goblet
			var am := Color(0.80, 0.48, 0.92, a)
			_epoly(ci, c, k, [[-0.75, -0.85], [0.75, -0.85], [0.55, -0.1], [0.2, 0.2], [-0.2, 0.2], [-0.55, -0.1]], am)
			ci.draw_rect(Rect2(c + Vector2(-k * 0.1, k * 0.15), Vector2(k * 0.2, k * 0.5)), am)
			_epoly(ci, c, k, [[-0.5, 0.95], [0.5, 0.95], [0.3, 0.62], [-0.3, 0.62]], am)
			ci.draw_line(c + Vector2(-k * 0.55, -k * 0.62), c + Vector2(k * 0.55, -k * 0.62), Color(GOLD_HI, a), 3.0, true)
		"shards": # three crystals
			var cy := Color(0.45, 0.85, 1.0, a)
			_epoly(ci, c, k, [[0.0, -1.0], [0.32, -0.2], [0.0, 0.9], [-0.32, -0.2]], cy)
			_epoly(ci, c, k, [[-0.55, -0.45], [-0.3, 0.1], [-0.5, 0.85], [-0.8, 0.1]], cy.darkened(0.2))
			_epoly(ci, c, k, [[0.55, -0.45], [0.8, 0.1], [0.5, 0.85], [0.3, 0.1]], cy.darkened(0.2))
		"embers": # a flame with a darker heart
			_epoly(ci, c, k, [[0.05, -0.98], [0.3, -0.55], [0.55, -0.15], [0.6, 0.25], [0.45, 0.62], [0.15, 0.85], [-0.15, 0.85],
				[-0.45, 0.62], [-0.6, 0.25], [-0.5, -0.1], [-0.3, 0.1], [-0.25, -0.35], [-0.05, -0.55]], Color(1.0, 0.55, 0.16, a))
			_epoly(ci, c, k, [[0.0, -0.15], [0.22, 0.22], [0.28, 0.5], [0.1, 0.7], [-0.1, 0.7], [-0.28, 0.5], [-0.2, 0.2]], Color(0.62, 0.18, 0.06, a))
		_:        # "continue" (Onward): two chevrons pointing up
			for j in 2:
				var y := -0.55 + j * 0.6
				_epoly(ci, c, k, [[0.0, y - 0.38], [0.8, y + 0.3], [0.5, y + 0.3], [0.0, y - 0.06], [-0.5, y + 0.3], [-0.8, y + 0.3]], Color(GOLD_HI, a))

func _build_dialogue(root: Control) -> void:
	# Hades-style conversation: the scene dims from the bottom, the speaker's full-height
	# portrait stands on the left, a coloured nameplate sits on a framed text box.
	dlg_box = Control.new()
	dlg_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	dlg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_box.visible = false
	root.add_child(dlg_box)
	var veil := ColorRect.new()   # Hades dims the whole scene while someone speaks
	veil.color = Color(0.02, 0.01, 0.03, 0.55)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_box.add_child(veil)
	var dim := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0)); g.set_color(1, Color(0.02, 0.01, 0.02, 0.82))
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 4; gt.height = 256
	dim.texture = gt
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.position = Vector2(0, 420); dim.size = Vector2(1920, 660)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_box.add_child(dim)
	dlg_portrait = TextureRect.new()
	dlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dlg_portrait.position = Vector2(10, 50); dlg_portrait.size = Vector2(840, 1030)
	dlg_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_box.add_child(dlg_portrait)
	var box := PanelContainer.new()
	# Hades sets the spoken line as dark ink on a light parchment card (readable over any scene)
	# Round 3 (sean msg 37883 "shift it down a little so it's aligned"): the text block is centred in the
	# space between the nameplate's lower edge and the card's lower edge (_fit_card sets the top margin
	# from the plate's real height), 44 px left inset, room on the right for the continue mark.
	var bs := _slate(0.97, GOLD, 3, 30)
	bs.bg_color = Color(0.93, 0.89, 0.80, 0.97)
	bs.content_margin_left = 44; bs.content_margin_right = 66
	bs.content_margin_top = 58; bs.content_margin_bottom = 20
	_framed(box, bs)
	box.position = Vector2(830, 800)
	box.custom_minimum_size = Vector2(1040, 200)
	dlg_box.add_child(box)
	dlg_card = box
	dlg_txt = _lbl("", FONT_BOLD, 32, Color(0.13, 0.09, 0.08), 0)
	dlg_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dlg_txt.custom_minimum_size = Vector2(930, 116)
	dlg_txt.add_theme_constant_override("line_spacing", 4)
	box.add_child(dlg_txt)
	# continue mark: a small gold-brown arrow, bottom-right inside the card, gently pulsing
	dlg_next = Polygon2D.new()
	dlg_next.polygon = PackedVector2Array([Vector2(0, 0), Vector2(20, 12), Vector2(0, 24)])
	dlg_next.color = Color(0.55, 0.30, 0.12)
	dlg_box.add_child(dlg_next)
	# round 4 M2.4: the arrow belongs to the card: hidden whenever the card is hidden (fate / surface / shop)
	box.visibility_changed.connect(func(): dlg_next.visible = box.visible)
	var nt := dlg_next.create_tween().set_loops()
	nt.tween_property(dlg_next, "modulate:a", 0.35, 0.6)
	nt.tween_property(dlg_next, "modulate:a", 1.0, 0.6)
	dlg_plate = PanelContainer.new()
	var ps := _slate(0.98, GOLD_HI, 2, 12)
	ps.bg_color = Color(0.42, 0.08, 0.07, 0.98)
	ps.content_margin_left = 26; ps.content_margin_right = 26
	_framed(dlg_plate, ps)
	dlg_plate.position = Vector2(870, 724)
	dlg_box.add_child(dlg_plate)
	var pv := VBoxContainer.new(); pv.add_theme_constant_override("separation", -4)
	dlg_plate.add_child(pv)
	dlg_who = _lbl("", FONT_HEAD, 36, Color(1.0, 0.95, 0.85), 6)
	pv.add_child(dlg_who)
	dlg_title = _lbl("", FONT_SC, 34, GOLD_HI, 4)   # round 3: small caps >= 34 px (textcheck >= 20 px glyphs)
	pv.add_child(dlg_title)
	_fit_card.call_deferred()

## Centre the text between the nameplate's lower edge and the card's lower edge: top margin = how far
## the plate overlaps the card + 20 px; bottom margin 20 px. Also places the continue mark.
func _fit_card() -> void:
	if dlg_card == null or dlg_plate == null: return
	var st := dlg_card.get_theme_stylebox("panel") as StyleBoxFlat
	if st == null: return
	var pb := dlg_plate.position.y + dlg_plate.get_combined_minimum_size().y
	var mt := clampf(pb - dlg_card.position.y + 20.0, 30.0, 96.0)
	# round 4: a wrapped label does not grow by itself, so a 3-line text spilled 6 px out of its box (eval 3: 15/19 px
	# margins). Size the text box by its real line count (+8 px) before sizing the card.
	var th := 116.0
	if dlg_txt and dlg_txt.text != "":
		var n := dlg_txt.get_line_count()
		var lh := float(dlg_txt.get_line_height())
		th = maxf(116.0, n * lh + (n - 1) * float(dlg_txt.get_theme_constant("line_spacing")) + 8.0)
		if n >= 3: mt += 6.0   # 3+ lines fill the box: keep >= 20 px under the nameplate (measured 24 / 27 px)
	if absf(dlg_txt.custom_minimum_size.y - th) > 0.5:
		dlg_txt.custom_minimum_size.y = th
	if absf(st.content_margin_top - mt) > 0.5 or absf(dlg_card.custom_minimum_size.y - maxf(200.0, mt + th + st.content_margin_bottom)) > 0.5:
		st.content_margin_top = mt
		var o := dlg_card.get_node_or_null("Ornament")
		if o: o.set("my", mt); o.queue_redraw()
		var need := mt + th + st.content_margin_bottom
		dlg_card.custom_minimum_size.y = maxf(200.0, need)
		dlg_card.reset_size()
	if dlg_next:
		var r := Rect2(dlg_card.position, dlg_card.get_combined_minimum_size().max(dlg_card.size))
		dlg_next.position = Vector2(r.end.x - 48.0, r.end.y - 46.0)

## Round 3 (sean msg 37934): each speaker has a portrait per context (talk / offer / upgrade / trade / reach),
## like Hades swaps a character's pose by situation. Falls back to the talk portrait.
## Round 3: portraits are rendered on a wide canvas (1500x1400) so held-out hands, the hammer and the oar are never cut
## by the canvas. Place one by its HEIGHT and the body's centre x, so every portrait shows the figure at the same size
## and spot whatever its width (a reaching arm may run under the text card, as in Hades).
## Round 5 (spec 5 SHOULD 3): move a placed portrait left until its rightmost opaque pixel is at or left of `limit`
## (keeping its leftmost opaque pixel >= 8 px in frame); if that is not enough, scale it down (at most 8 %, feet
## kept where they were). Stores the result as meta "opaque_right" for the test.
var boon_portrait: TextureRect
func _keep_left_of(tr: TextureRect, tex: Texture2D, limit: float) -> void:
	var img := tex.get_image()
	if img == null: return
	if img.is_compressed(): img.decompress()
	var u := img.get_used_rect()
	var sc := tr.size.y / float(maxi(1, img.get_height()))
	var right := tr.position.x + u.end.x * sc
	var left := tr.position.x + u.position.x * sc
	if right > limit:
		var need := right - limit
		var room := maxf(0.0, left - 8.0)
		if need > room:
			var f := clampf((limit - 8.0) / maxf(1.0, (u.size.x * sc)), 0.92, 1.0)
			var bottom := tr.position.y + tr.size.y
			tr.size *= f
			tr.position.y = bottom - tr.size.y
			sc *= f
			right = tr.position.x + u.end.x * sc
			left = tr.position.x + u.position.x * sc
			need = maxf(0.0, right - limit)
		tr.position.x -= need
		right -= need
	tr.set_meta("opaque_right", right)

func _place_portrait(tr: TextureRect, tex: Texture2D, cx: float, top: float, h: float) -> void:
	if tr == null or tex == null: return
	var sc := h / float(maxi(1, tex.get_height()))
	tr.size = Vector2(tex.get_width() * sc, h)
	tr.position = Vector2(cx - tr.size.x * 0.5, top)

func _portrait(who: String, ctx := "talk") -> Texture2D:
	var key: String = SPEAKERS.get(who, {}).get("key", who.to_lower())
	if ctx != "" and ctx != "talk":
		var pc := "res://art/portraits/%s_%s.png" % [key, ctx]
		if ResourceLoader.exists(pc): return load(pc)
	var p := "res://art/portraits/%s.png" % key
	if ResourceLoader.exists(p): return load(p)
	return null

func _on_hp(hp: float, maxhp: float) -> void:
	if hp_bar: hp_bar.max_value = maxhp; hp_bar.value = hp
	if hp_lbl: hp_lbl.text = "%d / %d" % [int(ceil(hp)), int(maxhp)]
func _on_plea(v: float, mx: float) -> void:
	if plea_bar: plea_bar.max_value = mx; plea_bar.value = v
func _on_curr() -> void:
	if curr_lbl: curr_lbl.text = "◆ %d Shards     ✦ %d Embers     ● %d Obols" % [Game.run_shards, Game.run_embers, Game.obols]
func _on_boons() -> void:
	if not boon_col: return
	for c in boon_col.get_children(): c.queue_free()
	var parts := []
	for slot in Data.SLOTS:
		if not Game.boons.has(slot): continue
		var b = Game.boons[slot]
		var bd: Dictionary = Data.boon_by_id(String(b.id))
		var god: String = String(bd.get("god", ""))
		var col: Color = Data.GODS[god].tint if Data.GODS.has(god) else GOLD
		var nm: String = String(bd.get("name", String(b.id).capitalize()))
		parts.append("%s: %s" % [slot.capitalize(), nm])
		_boon_row(col, String(slot), nm)
	for p in Game.passives:   # show the boon's real name + god colour (iter-01 eval: rows read "D7" / "B8")
		var pd: Dictionary = Data.boon_by_id(String(p.id))
		var pg: String = String(pd.get("god", ""))
		var pcol: Color = Data.GODS[pg].tint if Data.GODS.has(pg) else GOLD
		var pn: String = String(pd.get("name", String(p.id).capitalize()))
		parts.append(pn)
		_boon_row(pcol, "passive", pn)
	boon_lbl.text = "   ·   ".join(parts)

## Round 4 M2.2: the same drawn symbol as the boon cards (about 44 px), no letters; a passive gets the star.
func _boon_row(col: Color, slot: String, nm: String) -> void:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d := Diamond.new(); d.col = col; d.slot = slot; d.sym_s = 23.0
	d.custom_minimum_size = Vector2(58, 58)
	row.add_child(d)
	var l := _lbl(nm, FONT_BOLD, 24, Color(col.lightened(0.35)), 6)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	boon_col.add_child(row)

func flash_plea() -> void:
	if plea_bar: plea_bar.modulate = Color(1.4,1.2,0.6); create_tween().tween_property(plea_bar,"modulate",Color.WHITE,0.4)

func set_room_label(t: String) -> void:
	if not room_lbl: return
	room_lbl.text = t
	room_lbl.modulate = Color.WHITE
	if _room_tw and _room_tw.is_valid(): _room_tw.kill()
	if not is_inside_tree(): return
	_room_tw = create_tween()
	_room_tw.tween_interval(3.0)
	_room_tw.tween_property(room_lbl, "modulate", Color(1, 1, 1, 0), 0.8)
func set_prompt(t: String) -> void:
	if prompt_lbl: prompt_lbl.text = t
func set_boss_hp(h: float, m: float) -> void:
	if not boss_box: return
	boss_box.visible = h > 0.0
	boss_bar.max_value = m; boss_bar.value = h
	if room_lbl: room_lbl.visible = not boss_box.visible   # round 5 (M2.2): no room label above the boss bar
func hub_banner(sh:int, em:int, cl:int, de:int) -> void:
	if curr_lbl: curr_lbl.text = "◆ %d Shards     ✦ %d Embers     Clears %d     Deaths %d" % [sh, em, cl, de]

# ---------------- dialogue ----------------
func say(who: String, text: String, ctx := "talk") -> void:
	if not dlg_box: return
	_last_line = {"who": who, "text": text, "ctx": ctx}
	var sp: Dictionary = SPEAKERS.get(who, {"title": "", "col": GOLD})
	dlg_box.visible = true
	_hud_chrome(false)
	if boss_box: boss_box.position.x = 900.0   # right of the full-height portrait (x 10-850); 900 + 760 = 1660 <= 1900
	dlg_who.text = who.to_upper() if who.length() <= 10 else who
	dlg_title.text = sp.title
	dlg_title.visible = sp.title != ""
	var ps := dlg_plate.get_theme_stylebox("panel") as StyleBoxFlat
	if ps: ps.bg_color = Color(sp.col.darkened(0.62), 0.98)
	dlg_txt.text = text
	_fit_card.call_deferred()
	var tex := _portrait(who, ctx)
	dlg_portrait.texture = tex
	_place_portrait(dlg_portrait, tex, 430.0, 50.0, 1030.0)
	dlg_portrait.visible = tex != null
	var dur: float = clamp(2.5 + text.length() * 0.05, 4.0, 9.0)
	if not is_inside_tree(): return
	var t := get_tree().create_timer(dur)
	t.timeout.connect(func(): if dlg_txt.text == text and not _modal_talk: hide_dialogue())

## Calls cb once the current conversation line is closed (or at once if none is up), at most max_s seconds later.
func when_line_done(cb: Callable, max_s := 3.0) -> void:
	if not (dlg_box and dlg_box.visible) or max_s <= 0.0 or not is_inside_tree():
		if cb.is_valid(): cb.call()
		return
	get_tree().create_timer(0.1).timeout.connect(func(): when_line_done(cb, max_s - 0.1))

## Round 4: a line spoken while the fight goes on: no portrait, no talk card, the HUD stays up. Fades out on its own.
## Round 5 (spec 5 M2.3, QA 4 bug 5): a SUBTITLE at the bottom centre (box <= 800 px wide inside x 560-1360, top at
## y >= 900, text 26 px, at most 2 lines, the speaker's name in the speaker's colour), clear of HP / PLEA (x <= 520)
## and the currency row (x >= 1400). Round 4 put a 60 %-wide box top-centre over the arena.
var _bark_box: Control
const BARK_W := 800.0
const BARK_HP_GAP := 16.0
func bark_min_x() -> float:
	if hp_lbl and is_instance_valid(hp_lbl) and hp_lbl.is_visible_in_tree(): return hp_lbl.get_global_rect().end.x + BARK_HP_GAP
	return 0.0
func bark(who: String, text: String) -> void:
	if not hud_root: return
	if _bark_box and is_instance_valid(_bark_box): _bark_box.queue_free()
	var sp: Dictionary = SPEAKERS.get(who, {"title": "", "col": GOLD})
	var pc := PanelContainer.new(); pc.name = "Bark"
	var st := _slate(0.86, Color(sp.col, 0.85), 2, 10)
	st.content_margin_left = 20; st.content_margin_right = 20
	st.content_margin_top = 6; st.content_margin_bottom = 8
	st.shadow_size = 6
	_framed(pc, st)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.custom_minimum_size = Vector2(BARK_W, 0)
	hud_root.add_child(pc)
	_bark_box = pc
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", -2)
	pc.add_child(v)
	var nm := _lbl(who.to_upper(), FONT_SC, 32, Color(sp.col).lightened(0.35), 5)   # round 6 A4.2: 32 px (round 5: 30)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var l := _lbl(text, FONT_BOLD, 30, BONE, 5)   # round 5: the boss shouts in caps; 26 px caps measure 18 px (< textcheck 20), 30 px = 23
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(BARK_W - 40.0, 0)
	v.add_child(l)
	# round 6 A4.1: the box starts >= 16 px right of the HP number
	var x0 := maxf(560.0, bark_min_x())
	if x0 > 560.0:   # keep the right edge at x 1360: the box narrows instead of reaching the currency row
		pc.custom_minimum_size.x = minf(BARK_W, 1360.0 - x0)
		l.custom_minimum_size.x = pc.custom_minimum_size.x - 40.0
		pc.size.x = pc.custom_minimum_size.x   # a Control keeps its old width when its minimum shrinks
	var place := func(): pc.position = Vector2(maxf((1920.0 - pc.size.x) * 0.5, x0), maxf(900.0, 1062.0 - pc.size.y))
	pc.resized.connect(place)
	pc.position = Vector2(x0, 930)
	var dur: float = clampf(2.0 + text.length() * 0.045, 3.0, 6.0)
	pc.modulate.a = 0.0
	var tw := pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.15)
	tw.tween_interval(dur)
	tw.tween_property(pc, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pc.queue_free)

func hide_dialogue() -> void:
	if dlg_box: dlg_box.visible = false
	if boss_box: boss_box.position.x = BOSS_X
	_hud_chrome(true)

## Everything on the HUD layer except the conversation itself (HP, plea, boons, currencies).
func _hud_chrome(v: bool) -> void:
	if not hud_root: return
	for c in hud_root.get_children():
		if c == dlg_box or c == room_lbl or c == boss_box or c == prompt_lbl or c == boon_lbl: continue
		(c as CanvasItem).visible = v

func _unhandled_input(e: InputEvent) -> void:
	# round 3 P2a: the pause key is handled HERE (this layer runs while paused; main does not).
	if e.is_action_pressed("pause"):
		if _handle_pause_key(): get_viewport().set_input_as_handled()
		return
	# round 6 A1.4: in a menu the pad's A presses the focused button and B steps back (ui_accept / ui_cancel have no
	# pad button by default); only while a modal is open, so A stays "interact" in the world
	if e is InputEventJoypadButton and e.pressed and modal != null and is_instance_valid(modal):
		if e.button_index == JOY_BUTTON_A:
			var f := get_viewport().gui_get_focus_owner()
			if f is BaseButton and f.is_visible_in_tree() and not (f as BaseButton).disabled:
				(f as BaseButton).pressed.emit()
				get_viewport().set_input_as_handled()
				return
		elif e.button_index == JOY_BUTTON_B and _modal_name in ["options", "controls", "status"]:
			_close_modal_to_prev()
			get_viewport().set_input_as_handled()
			return
	# round 5 (spec 5 M2.1): Space / E skips the boon-received moment (not while paused)
	if receive_skip.is_valid() and _receive_box and is_instance_valid(_receive_box) and modal == null and not get_tree().paused:
		if e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or e.is_action_pressed("dash"):
			var cb := receive_skip
			receive_skip = Callable()
			cb.call()
			get_viewport().set_input_as_handled()
			return
	# Interact / attack skips the current line (like advancing a Hades conversation)
	if dlg_box and dlg_box.visible and modal == null:
		# round 4 M2.7: Space (the dash key) advances a line too
		if e.is_action_pressed("interact") or e.is_action_pressed("attack") or e.is_action_pressed("ui_accept") or e.is_action_pressed("dash"):
			hide_dialogue()
			get_viewport().set_input_as_handled()

# ---------------- modal helper ----------------
func _open_modal(title: String, name_id: String, width := 1100.0) -> VBoxContainer:
	_reopening = true
	_close_modal()
	_reopening = false
	_modal_name = name_id
	# A choice someone is asking you (Fate, surface, Charon's shop) sits beside their conversation
	# (reference layout): light dim, portrait + spoken line stay readable.
	var talking := dlg_box != null and dlg_box.visible and name_id in ["fate", "surface", "shop"]
	_modal_talk = talking
	# round 4 (QA 3 late S2): a door choice never sits on a stale talk card
	if not talking and name_id == "doors": hide_dialogue()
	if name_id in ["ending", "runover"]:
		hide_dialogue()
	# round 3 P2c: no damage numbers left floating behind a menu
	for d in get_tree().get_nodes_in_group("damage_number"): d.queue_free()
	# round 3 P2d: a choice someone asks you sits RIGHT of their portrait (x >= 860) and carries their line
	# itself, so the talk card is hidden while it is open (one layer, nothing overlaps the portrait)
	# round 4 M2.5: >= 24 px between the portrait's rightmost opaque pixel and the panel frame
	var px := 880.0
	if talking:
		width = 980.0
		if dlg_card: dlg_card.visible = false
		if dlg_plate: dlg_plate.visible = false
		var edge := _opaque_right(dlg_portrait)
		if edge + 28.0 > px:
			px = minf(edge + 28.0, 1920.0 - 36.0 - 860.0)
			width = minf(width, 1920.0 - 36.0 - px)
			if edge + 28.0 > px and dlg_portrait: dlg_portrait.position.x -= edge + 28.0 - px
	_btn_w = width - 70.0
	# iter-01 eval MUST 1: one layer at a time — no HUD chrome or room title under any modal
	_hud_chrome(false)
	if room_lbl: room_lbl.visible = false
	_dim = ColorRect.new()
	(_dim as ColorRect).color = Color(0.01, 0.005, 0.01, 0.22 if talking else 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	var pc := PanelContainer.new()
	_framed(pc, _slate(0.97, GOLD, 2, 34))
	pc.custom_minimum_size = Vector2(width, 0)
	modal = pc
	add_child(modal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	modal.add_child(v)
	var h := _lbl(title, FONT_HEAD, 42, GOLD_HI, 7)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	var rule := ColorRect.new(); rule.color = Color(GOLD, 0.6); rule.custom_minimum_size = Vector2(0, 2)
	v.add_child(rule)
	if talking and String(_last_line.get("text", "")) != "":
		var sp: Dictionary = SPEAKERS.get(String(_last_line.who), {"col": GOLD})
		var who_l := _lbl(String(_last_line.who).to_upper(), FONT_HEAD, 30, Color(sp.col).lightened(0.35), 5)
		v.add_child(who_l)
		_para(v, String(_last_line.text), BONE, 27)
	# centre on the 1920x1080 canvas once the content has a size
	if talking:
		pc.resized.connect(func(): pc.position = Vector2(px, clampf((1080.0 - pc.size.y) * 0.5, 60.0, 600.0)))
		pc.position = Vector2(px, 300)
	else:
		pc.resized.connect(func(): pc.position = (Vector2(1920, 1080) - pc.size) * 0.5)
		pc.position = Vector2((1920 - width) * 0.5, 250)
	return v

## x of the rightmost (nearly) opaque pixel of a shown portrait, in screen space.
func _opaque_right(tr: TextureRect) -> float:
	if tr == null or tr.texture == null or not tr.visible: return 0.0
	var tex := tr.texture
	var f: float
	if _edge_cache.has(tex):
		f = _edge_cache[tex]
	else:
		var img := tex.get_image()
		if img == null: return tr.position.x + tr.size.x
		if img.is_compressed(): img.decompress()
		var u := img.get_used_rect()   # any alpha > 0: errs on the safe (wider) side
		f = float(u.end.x) / float(maxi(1, img.get_width())) if u.size.x > 0 else 0.0
		_edge_cache[tex] = f
	return tr.position.x + f * tr.size.x

func _close_modal() -> void:
	var was_talk := _modal_talk
	_modal_talk = false
	if modal and is_instance_valid(modal): modal.queue_free()
	if _dim and is_instance_valid(_dim): _dim.queue_free()
	modal = null
	_dim = null
	_modal_name = ""
	if dlg_card: dlg_card.visible = true
	if dlg_plate: dlg_plate.visible = true
	if hud_root: hud_root.visible = true
	if room_lbl: room_lbl.visible = true
	if was_talk and not _reopening:
		hide_dialogue()   # the speaker's line belonged to the choice; a reply (if any) is said afresh
		if dlg_portrait and dlg_portrait.texture: _place_portrait(dlg_portrait, dlg_portrait.texture, 430.0, 50.0, 1030.0)
	if not (dlg_box and dlg_box.visible): _hud_chrome(true)

func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new(); b.text = text
	b.add_theme_font_size_override("font_size", 26)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(_btn_w, 60)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# ---------------- doors ----------------
func show_doors(choices: Array) -> void:
	var v := _open_modal("Choose a Door", "doors")
	for i in choices.size():
		var idx := i
		_btn(v, choices[i].label, func():
			if get_tree().get_first_node_in_group("run"):
				var r = get_tree().get_first_node_in_group("run")
				if choices[idx].get("type","") == "continue": r.take_continue()
				else: r.choose_door(idx))
	_focus_first(v)
func hide_doors() -> void:
	if _modal_name == "doors": _close_modal()

# ---------------- boons ----------------
## Hades-style boon screen: the god's full portrait on the left, a title banner with
## their epithet and offer line, then three cards (diamond icon, rarity-coloured name,
## rarity tag, slot, description). Keyboard/gamepad focus starts on the first card.
func show_boons(choices: Array, god: String) -> void:
	_close_modal()
	for d in get_tree().get_nodes_in_group("damage_number"): d.queue_free()   # round 6 A2 (QA 5 bug 8)
	if room_lbl: room_lbl.visible = false   # the banner replaces the room title (as in Hades)
	_modal_name = "boons"
	var gkey := ""
	for k in Data.GODS:
		if String(Data.GODS[k].name) == god: gkey = k
	var sp: Dictionary = SPEAKERS.get(god, {"title": "", "col": GOLD})
	var gcol: Color = Data.GODS[gkey].tint if gkey != "" else sp.col
	var quote := ""
	if String(_last_line.who) == god: quote = String(_last_line.text)
	hide_dialogue()
	_hud_chrome(false)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	modal = root
	add_child(root)
	var dim := ColorRect.new(); dim.color = Color(0.01, 0.005, 0.015, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	# soft god-coloured glow behind the portrait
	var glow := TextureRect.new()
	var gt := GradientTexture2D.new(); var g := Gradient.new()
	g.set_color(0, Color(gcol, 0.38)); g.set_color(1, Color(gcol, 0.0))
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 256; gt.height = 256
	glow.texture = gt; glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.position = Vector2(-120, 120); glow.size = Vector2(900, 900); glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(glow)
	var tex := _portrait(god, "offer")   # the giving pose: hand held out toward the player
	if tex:
		var p := TextureRect.new(); p.texture = tex
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place_portrait(p, tex, 330.0, 140.0, 940.0)
		_keep_left_of(p, tex, 640.0 - 24.0)   # round 5 (SHOULD 3): the god's rightmost opaque pixel >= 24 px left of the cards
		root.add_child(p)
		boon_portrait = p
	# round 3 P2c: banner across the full width (1920x150), the giver's name large, epithet under it
	var ban := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(gcol.darkened(0.72), 0.97)
	bs.border_color = GOLD_HI; bs.border_width_bottom = 3; bs.border_width_top = 0
	bs.shadow_color = Color(0, 0, 0, 0.6); bs.shadow_size = 14
	bs.content_margin_top = 6; bs.content_margin_bottom = 8
	ban.add_theme_stylebox_override("panel", bs)
	ban.position = Vector2.ZERO; ban.size = Vector2(1920, 150); ban.custom_minimum_size = Vector2(1920, 150)
	ban.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ban)
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", -10)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	ban.add_child(bv)
	var t := _lbl("BOONS OF %s" % god.to_upper(), FONT_HEAD, 70, Color(1, 0.95, 0.85), 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(t)
	var ep := _lbl(String(sp.title), FONT_SC, 34, gcol.lightened(0.4), 5)
	ep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ep.visible = String(sp.title) != ""
	bv.add_child(ep)
	var col := VBoxContainer.new()
	col.position = Vector2(640, 168); col.custom_minimum_size = Vector2(1220, 0)
	col.add_theme_constant_override("separation", 12)
	root.add_child(col)
	if quote != "" and choices.size() <= 3:   # 4 cards (Generous Wheel) need the room
		var q := _lbl("“%s”" % quote, FONT_BODY, 27, BONE, 5)
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q.custom_minimum_size = Vector2(1180, 0)
		col.add_child(q)
	var ch := _lbl("Choose one:", FONT_SC, 34, GOLD, 5)
	col.add_child(ch)
	var first: Button = null
	_kw_cards = []
	_kw_card = -1
	for i in choices.size():
		var idx := i
		var c = choices[i]
		var card := _boon_card(c, gcol)
		card.pressed.connect(func():
			var r = get_tree().get_first_node_in_group("run")
			if r: r.choose_boon(idx))
		card.focus_entered.connect(func(): _kw_follow(idx))
		card.mouse_entered.connect(func(): _kw_follow(idx))
		col.add_child(card)
		_kw_cards.append(card)
		if first == null: first = card
	for i in _kw_cards.size():   # round 6 A1.3: Right / Left also step through the cards (as Down / Up)
		var cd: Button = _kw_cards[i]
		cd.focus_neighbor_right = cd.get_path_to(_kw_cards[(i + 1) % _kw_cards.size()])
		cd.focus_neighbor_left = cd.get_path_to(_kw_cards[(i - 1 + _kw_cards.size()) % _kw_cards.size()])
	# round 4: key hint row under the cards (round-3 eval: "no key hint row")
	var hint := _lbl("Up / Down  choose     ·     Enter  take     ·     or click a card", FONT_BOLD, 27, Color(BONE, 0.9), 6)
	hint.name = "KeyHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.custom_minimum_size = Vector2(1180, 0)
	col.add_child(hint)
	_kw_col = col
	_kw_hint = hint
	_kw_strip = HBoxContainer.new()
	_kw_strip.name = "KeywordStrip"
	_kw_strip.add_theme_constant_override("separation", int(KW_GAP))
	_kw_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kw_strip.position = Vector2(KW_LEFT, KW_TOP)
	_kw_strip.visible = false
	root.add_child(_kw_strip)
	if first and is_inside_tree(): first.call_deferred("grab_focus")

func _boon_card(c, gcol: Color) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(1180, 192)   # round 3 P2c: + value row (children do not size a Button)
	var rar: String = String(c.rarity)
	var rcol: Color = Data.RARITY.get(rar, {}).get("tint", BONE) if rar != "common" else Color(1, 0.96, 0.88)
	# opaque dark slate cards (iter-01 eval: the room showed through); Rare/Epic framed in their colour
	b.ready.connect(func(): _tint_card(b, rcol if rar != "common" else Color(0,0,0,0)))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 22)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 18; h.offset_right = -24; h.offset_top = 10; h.offset_bottom = -10
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var slot: String = String(c.boon.get("slot", ""))
	var d := Diamond.new(); d.col = gcol; d.glyph = SLOT_GLYPH.get(slot, "✦"); d.font = FONT_HEAD; d.fsize = 40
	d.slot = slot if slot != "" else ("duo" if c.boon.has("req") else "")
	d.custom_minimum_size = Vector2(118, 118); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(d)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	# round 4 M2.7: the card is as tall as its text (+ 2 x 8 px), so no empty band (was 50 px under the value row)
	b.ready.connect(func(): b.custom_minimum_size.y = maxf(146.0, v.get_combined_minimum_size().y + 20.0 + 16.0))
	var top := HBoxContainer.new(); top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var nm := _lbl(String(c.boon.name), FONT_HEAD, 36, rcol, 6)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	# round 3 P2c: slot name moved into the top row (room for the value row)
	var sl := _lbl(SLOT_NAME.get(slot, "Duo" if c.boon.has("req") else slot.capitalize()), FONT_SC, 34, GOLD, 4)
	top.add_child(sl)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(26, 0); gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	var tag := _lbl(rar.to_upper(), FONT_SC, 34, rcol, 5)
	top.add_child(tag)
	# round 6 A1.3: status keywords in bold god colour (RichTextLabel bbcode, same font / size as the old Label)
	var desc_txt := _boon_desc(c.boon, rar)
	var ds := _rich_desc(Status.bbcode(desc_txt), 28, BONE)
	ds.name = "Desc"
	ds.custom_minimum_size = Vector2(980, 0)
	v.add_child(ds)
	b.set_meta("kw", Status.ids_in_text(desc_txt))
	b.set_meta("desc", desc_txt)
	ds.resized.connect(func(): b.custom_minimum_size.y = maxf(146.0, v.get_combined_minimum_size().y + 20.0 + 16.0))
	var st := _boon_stat(c.boon, rar)
	if st.size() == 2:
		var rule := ColorRect.new(); rule.color = Color(GOLD, 0.35); rule.custom_minimum_size = Vector2(0, 2)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(rule)
		var row := HBoxContainer.new(); row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.name = "ValueRow"
		v.add_child(row)
		var la := _lbl(String(st[0]), FONT_BODY, 30, Color(BONE, 0.82), 4)
		la.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(la)
		var va := _lbl(String(st[1]), FONT_BOLD, 34, rcol, 5)
		va.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(va)
	return b

# ---------------- Round 6 A1.3: status keywords on the boon cards ----------------
const KW_TOP := 930.0          # the strip sits under the key hint row, never over a card
const KW_LEFT := 640.0
const KW_W := 584.0            # two boxes side by side across the card column (>= 380 each)
const KW_GAP := 12.0
const KW_TITLE_PX := 30
const KW_TEXT_PX := 26
const KW_ICON := 30
const KW_PLATE := Color(0.035, 0.025, 0.04, 0.9)
const KW_MIN_CONTRAST := 7.0
var _kw_strip: HBoxContainer
var _kw_cards: Array = []
var _kw_card := -1
var _kw_col: VBoxContainer
var _kw_hint: Control
var kw_log := []               # [process frame, card index] each time the strip follows the focus (side checks)

func _rich_desc(txt: String, px: int, col: Color) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", FONT_BODY)
	r.add_theme_font_override("bold_font", FONT_BOLD)
	r.add_theme_font_size_override("normal_font_size", px)
	r.add_theme_font_size_override("bold_font_size", px)
	r.add_theme_color_override("default_color", col)
	r.add_theme_constant_override("outline_size", 5)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	r.ready.connect(func(): r.add_theme_constant_override("line_separation", r.get_theme_constant("line_spacing", "Label")))   # same height as a Label
	r.text = txt
	return r

static func _lum(c: Color) -> float:
	var f := func(x: float) -> float: return x / 12.92 if x <= 0.03928 else pow((x + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

static func contrast(a: Color, b: Color) -> float:
	var la := _lum(a); var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

## the plate as seen over the boon screen's dim (what the eye compares the text with)
func kw_plate_seen() -> Color:
	return Color(0.02, 0.012, 0.02).lerp(Color(KW_PLATE.r, KW_PLATE.g, KW_PLATE.b), KW_PLATE.a)

## the status colour, lightened just enough to reach contrast 7 on the plate (Nyx's violet needs a little)
func kw_title_col(id: String) -> Color:
	var c := Status.color(id)
	var k := 0.0
	while contrast(c.lightened(k), kw_plate_seen()) < KW_MIN_CONTRAST and k < 0.9: k += 0.05
	return c.lightened(k)

func _kw_follow(i: int) -> void:
	if _kw_strip == null or not is_instance_valid(_kw_strip) or i == _kw_card: return
	_kw_card = i
	kw_log.append([Engine.get_process_frames(), i])
	for c in _kw_strip.get_children():
		_kw_strip.remove_child(c); c.queue_free()
	var ids: Array = []
	if i >= 0 and i < _kw_cards.size() and is_instance_valid(_kw_cards[i]): ids = Array(_kw_cards[i].get_meta("kw", [])).slice(0, 2)
	for id in ids: _kw_strip.add_child(_kw_box(String(id)))
	_kw_strip.visible = not ids.is_empty()
	_kw_place()
	call_deferred("_kw_place")   # again once the containers have sorted

## y: under the key hint row (>= 930); when the list runs too low, its row gap shrinks first (never the text)
func _kw_place() -> void:
	if _kw_strip == null or not is_instance_valid(_kw_strip): return
	_kw_strip.reset_size()
	var h := _kw_strip.get_combined_minimum_size().y
	var vh := get_viewport().get_visible_rect().size.y if is_inside_tree() else 1080.0
	var bottom_room := maxf(1080.0, vh) - 8.0
	var hint_b := 0.0
	if _kw_hint and is_instance_valid(_kw_hint): hint_b = _kw_hint.get_global_rect().end.y
	if _kw_col and is_instance_valid(_kw_col):
		var gap := _kw_col.get_theme_constant("separation")
		while hint_b + 10.0 + h > bottom_room and gap > 2:
			gap -= 2
			hint_b -= 2.0 * maxf(0.0, float(_kw_col.get_child_count() - 1))
			_kw_col.add_theme_constant_override("separation", gap)
	_kw_strip.position = Vector2(KW_LEFT, maxf(KW_TOP, hint_b + 10.0))

func _kw_box(id: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.name = "KwBox_" + id
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = KW_PLATE
	sb.border_color = Color(Status.color(id), 0.85); sb.set_border_width_all(2); sb.set_corner_radius_all(6)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 6; sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(KW_W, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(KW_ICON, KW_ICON)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func(): draw_status_icon(ic, id, ic.size * 0.5, KW_ICON))
	top.add_child(ic)
	var nm := _lbl(Status.status_name(id), FONT_BOLD, KW_TITLE_PX, kw_title_col(id), 4)
	nm.name = "KwTitle"
	top.add_child(nm)
	var tx := _lbl(Status.short_line(id), FONT_BODY, KW_TEXT_PX, BONE, 4)
	tx.name = "KwText"
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size = Vector2(KW_W - 28.0, 0)
	v.add_child(tx)
	return pc

## the keyword boxes now up: [{id, box, title, text, title_px, text_px, title_col, text_col}] in canvas px (tests)
func keyword_boxes() -> Array:
	var out := []
	if _kw_strip == null or not is_instance_valid(_kw_strip) or not _kw_strip.is_visible_in_tree(): return out
	for pc in _kw_strip.get_children():
		if pc.is_queued_for_deletion(): continue
		var nm: Label = pc.find_child("KwTitle", true, false)
		var tx: Label = pc.find_child("KwText", true, false)
		out.append({"id": String(pc.name).trim_prefix("KwBox_"), "box": (pc as Control).get_global_rect(),
			"title": nm.get_global_rect(), "text": tx.get_global_rect(),
			"title_px": nm.get_theme_font_size("font_size"), "text_px": tx.get_theme_font_size("font_size"),
			"title_col": nm.get_theme_color("font_color"), "text_col": tx.get_theme_color("font_color")})
	return out

func keyword_card() -> int:
	return _kw_card

## [label, value] for a card's value row (BOON_STAT; a duo shows its two gods).
func _boon_stat(b: Dictionary, rarity: String) -> Array:
	if b.has("req"):
		var names := []
		for g in b.req: names.append(String(Data.GODS[g].name) if Data.GODS.has(g) else String(g).capitalize())
		return ["Duo of", " + ".join(names)]
	var e: Array = BOON_STAT.get(String(b.get("id", "")), [])
	if e.size() != 2: return []
	var fmt := String(e[1])
	var v: float = float(b.get("val", 0)) * float(Data.RARITY.get(rarity, {"mult": 1.0}).mult)
	var probe := fmt.replace("%%", "")
	if probe.find("%.1f") >= 0: return [e[0], fmt % v]
	if probe.find("%d") >= 0: return [e[0], fmt % int(round(v))]
	return [e[0], fmt]

func _tint_card(b: Button, rcol: Color) -> void:
	for st in ["normal", "hover", "focus"]:
		var sb0 := b.get_theme_stylebox(st)
		if sb0 is StyleBoxFlat:
			var sb := (sb0 as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.bg_color = Color(sb.bg_color.lerp(Color(0.07, 0.05, 0.07), 0.5), 0.96)
			sb.draw_center = true   # theme focus style is outline-only; cards must stay opaque
			if rcol.a > 0.0:
				sb.border_color = rcol if st == "normal" else rcol.lightened(0.3)
				sb.set_border_width_all(max(2, sb.border_width_left))
			b.add_theme_stylebox_override(st, sb)

## Fill the boon's number into its description (v1 showed the raw "%d").
func _boon_desc(b: Dictionary, rarity: String) -> String:
	var d: String = String(b.get("desc", ""))
	var v: float = float(b.get("val", 0)) * float(Data.RARITY.get(rarity, {"mult": 1.0}).mult)
	var probe := d.replace("%%", "")
	var n := probe.count("%d") + probe.count("%.1f")
	if n != 1: return d.replace("%%", "%")
	if probe.find("%d") >= 0: return d % int(round(v))
	return d % v
func hide_boons() -> void:
	if _modal_name == "boons": _close_modal()

## Round 3 (sean msg 37934, "boon receival"): after a pick, the clay child raises the god's orb for a
## moment (portrait left, god-coloured glow, boon name banner), as in the reference layout.
## Round 4 M2.1: while any enemy is alive this is only a small text toast top-right (no portrait).
## Not a modal: it never takes input and fades out on its own.
var _receive_box: Control
## Round 5 (spec 5 M2.1): set by the run while the receive card is up; Space / E calls it (skips the moment).
var receive_skip: Callable
func clear_receive() -> void:
	if _receive_box and is_instance_valid(_receive_box): _receive_box.queue_free()
	_receive_box = null
	receive_skip = Callable()

func show_receive(boon_name: String, god: String, rarity := "common") -> void:
	if not hud_root: return
	for d in get_tree().get_nodes_in_group("damage_number"): d.queue_free()   # round 6 A2: the room is clear
	if _receive_box and is_instance_valid(_receive_box): _receive_box.queue_free()
	var gkey := ""
	for k in Data.GODS:
		if String(Data.GODS[k].name) == god: gkey = k
	var gcol: Color = Data.GODS[gkey].tint if gkey != "" else GOLD
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_receive_box = root
	hud_root.add_child(root)
	var alive := 0
	if is_inside_tree():
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and e.get("alive"): alive += 1
	if alive > 0:
		_receive_toast(root, boon_name, god, gcol, rarity)
		return
	var glow := TextureRect.new()
	var gt := GradientTexture2D.new(); var g := Gradient.new()
	g.set_color(0, Color(gcol, 0.45)); g.set_color(1, Color(gcol, 0.0))
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 256; gt.height = 256
	glow.texture = gt; glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.position = Vector2(-160, 60); glow.size = Vector2(900, 900); glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(glow)
	var tex := _portrait("player", "receive_" + gkey)
	if tex == null: tex = _portrait("player", "receive")
	if tex:
		var p := TextureRect.new(); p.texture = tex
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# round 4 M2.1: stands higher and fades out over its lower 200 px, so no opaque pixel reaches the
		# HP / PLEA bars (y >= 960)
		_place_portrait(p, tex, 330.0, 16.0, 940.0)
		p.material = _fade_mat(200.0 / 940.0)
		root.add_child(p)
	var ban := PanelContainer.new()
	var bs := _slate(0.95, GOLD_HI, 2, 16)
	bs.bg_color = Color(gcol.darkened(0.72), 0.95)
	bs.content_margin_left = 34; bs.content_margin_right = 34
	_framed(ban, bs)
	ban.position = Vector2(640, 760)
	root.add_child(ban)
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", 0)
	ban.add_child(bv)
	bv.add_child(_lbl("BOON OF %s" % god.to_upper(), FONT_SC, 34, gcol.lightened(0.4), 5))
	var rcol: Color = Data.RARITY.get(rarity, {}).get("tint", BONE)
	bv.add_child(_lbl(boon_name, FONT_HEAD, 48, Color(1, 0.95, 0.85), 8))
	bv.add_child(_lbl(String(Data.RARITY.get(rarity, {}).get("name", "")), FONT_SC, 34, rcol, 5))
	root.modulate.a = 0.0
	# round 5: the run closes it after RECEIVE_S (1.6 s) with clear_receive(); the tween is only the fade-in and a
	# fall-back fade-out if nobody closes it
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.6)
	tw.tween_property(root, "modulate:a", 0.0, 0.3)
	tw.tween_callback(root.queue_free)

## Round 4 M2.1: a small text toast (480 x ~100 px, top-right, under nothing) for a boon taken mid-fight.
func _receive_toast(root: Control, boon_name: String, god: String, gcol: Color, rarity: String) -> void:
	var ban := PanelContainer.new()
	var bs := _slate(0.94, GOLD_HI, 2, 12)
	bs.bg_color = Color(gcol.darkened(0.74), 0.94)
	bs.content_margin_left = 22; bs.content_margin_right = 22
	bs.shadow_size = 6
	_framed(ban, bs)
	ban.position = Vector2(1420, 162)
	ban.custom_minimum_size = Vector2(480, 0)
	ban.name = "ReceiveToast"
	root.add_child(ban)
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", -2)
	ban.add_child(bv)
	var rname := String(Data.RARITY.get(rarity, {}).get("name", ""))
	var gl := _lbl(("BOON OF %s" % god.to_upper()) + (("  ·  " + rname.to_upper()) if rname != "" else ""), FONT_SC, 24, gcol.lightened(0.4), 4)
	gl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gl.custom_minimum_size = Vector2(436, 0)
	bv.add_child(gl)
	var nl := _lbl(boon_name, FONT_HEAD, 36, Color(1, 0.95, 0.85), 6)
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.custom_minimum_size = Vector2(436, 0)
	bv.add_child(nl)
	root.modulate.a = 0.0
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.6)
	tw.tween_property(root, "modulate:a", 0.0, 0.25)
	tw.tween_callback(root.queue_free)

static var _fade_sh: Shader
func _fade_mat(band: float) -> ShaderMaterial:
	if _fade_sh == null:
		_fade_sh = Shader.new()
		_fade_sh.code = "shader_type canvas_item;\nuniform float band = 0.2;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); c.a *= 1.0 - smoothstep(1.0 - band, 1.0, UV.y); COLOR = c; }\n"
	var m := ShaderMaterial.new(); m.shader = _fade_sh
	m.set_shader_parameter("band", band)
	return m

func _focus_first(v: Node) -> void:
	for c in v.get_children():
		if c is Button:
			if is_inside_tree(): c.call_deferred("grab_focus")
			return

func _para(v: Node, text: String, col := BONE, size := 27) -> Label:
	var d := _lbl(text, FONT_BODY, size, col, 4)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(_btn_w, 0)
	v.add_child(d)
	return d

# ---------------- shop ----------------
func show_shop(items: Array, obols: int) -> void:
	var v := _open_modal("Charon's Wares", "shop")
	_para(v, "Obols: %d" % obols, GOLD_HI)
	for i in items.size():
		var idx := i
		_btn(v, "%s — %d obols" % [items[i].label, items[i].cost], func():
			var r = get_tree().get_first_node_in_group("run")
			if r: r.shop_buy(idx))
	_btn(v, "Leave", func():
		var r = get_tree().get_first_node_in_group("run")
		if r: r.shop_leave())
	_focus_first(v)
func hide_shop() -> void:
	if _modal_name == "shop": _close_modal()

# ---------------- fate gate ----------------
func show_fate(run) -> void:
	var v := _open_modal("The Fate Gate", "fate")
	_para(v, "Pay 20% HP. The next 3 rooms are cursed (enemies hit harder).\nIn return: a guaranteed Epic boon.")
	_btn(v, "Accept the bargain", func(): _close_modal(); run.decide_fate(true))
	_btn(v, "Refuse", func(): _close_modal(); run.decide_fate(false))
	_focus_first(v)

# ---------------- surface / ending ----------------
func show_surface(run) -> void:
	var v := _open_modal("The surface is near", "surface")
	_para(v, "What will you do?", GOLD)
	_btn(v, "Let Hades die — walk out", func(): _close_modal(); run.surface_choice("let"))
	_btn(v, "Take his place at the wheel", func(): _close_modal(); run.surface_choice("take"))
	var brk := _btn(v, "Break the bargain", func(): _close_modal(); run.surface_choice("break"))
	# round 3 P2d (QA S2): below 3 gods "break" fell through to ending A; now it is greyed out with the reason
	var n := Game.gods_count()
	if n < 3:
		brk.disabled = true
		brk.focus_mode = Control.FOCUS_NONE
		var hint := _lbl("needs the favour of 3 gods (you have %d)" % n, FONT_BODY, 28, Color(BONE, 0.85), 4)
		v.add_child(hint)
	_focus_first(v)

func show_ending(e: Dictionary, stats: Dictionary) -> void:
	var v := _open_modal("Ending — %s" % e.name, "ending")
	_para(v, e.desc)
	v.add_child(_stats_label(stats))
	_btn(v, "Back to the workshop", func(): _close_modal(); _goto_hub())
	_focus_first(v)

func show_run_over(cause: String, stats: Dictionary, run) -> void:
	var v := _open_modal("You are unfired.", "runover")
	v.add_child(_stats_label(stats))
	_btn(v, "Back to the workshop", func(): _close_modal(); _goto_hub())
	_focus_first(v)

func _stats_label(s: Dictionary) -> Label:
	var mins := int(s.time) / 60; var secs := int(s.time) % 60
	var l := _lbl("Rooms cleared: %d     Time: %d:%02d\nShards earned: %d (kept)     Embers: %d\nFavoured god: %s\nNext unlock: %s" % [
		s.rooms, mins, secs, s.shards, s.embers, (String(s.fav).capitalize() if String(s.fav) != "" else "none yet"), s.next_unlock], FONT_BODY, 27, BONE, 4)
	l.add_theme_constant_override("line_spacing", 6)
	return l

func _goto_hub() -> void:
	var m := get_tree().get_first_node_in_group("main")
	if m: m.show_hub()

# ---------------- wheel ----------------
func _small_btn(parent: Node, text: String, cb: Callable, w := 200) -> Button:
	var b := _btn(parent, text, cb)
	b.custom_minimum_size = Vector2(w, 52)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 23)
	return b

func show_wheel(hub) -> void:
	var v := _open_modal("The Potter's Wheel", "wheel", 1240.0)
	_para(v, "Shards: %d" % Save.data.shards, GOLD_HI)
	for node in Data.WHEEL:
		var n = node.n
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14)
		var unlocked := Save.wheel_unlocked(n)
		var side := Save.wheel_side(n)
		var lbl := _lbl("%d.  A: %s   |   B: %s   %s" % [n, node.a, node.b, ("✔" if unlocked else "· locked")], FONT_BODY, 24, (BONE if unlocked else Color(0.55, 0.5, 0.45)), 4)
		lbl.custom_minimum_size = Vector2(900, 0)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)
		if not unlocked:
			_small_btn(row, "Unlock (%d)" % (40+n*20), func():
				if hub.wheel_unlock(n): show_wheel(hub))
		else:
			_small_btn(row, ("Use B" if side=="a" else "Use A"), func():
				hub.wheel_swap(n, ("b" if Save.wheel_side(n)=="a" else "a")); show_wheel(hub))
		v.add_child(row)
	_btn(v, "Close", func(): _close_modal())
	_focus_first(v)

# ---------------- ledger + oaths ----------------
func show_ledger(hub) -> void:
	var v := _open_modal("Fate's Ledger & Oaths", "ledger", 1240.0)
	var done := 0
	for b in Data.LEDGER:
		if Save.data.ledger_done.get(b.id, false): done += 1
	_para(v, "Bounties complete: %d / %d" % [done, Data.LEDGER.size()], GOLD_HI)
	if Save.data.clears > 0:
		for o in Data.OATHS:
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12)
			var r := Save.oath_rank(o.id)
			var lbl := _lbl("%s  (rank %d) — %s" % [o.name, r, o.desc], FONT_BODY, 24, BONE, 4)
			lbl.custom_minimum_size = Vector2(900, 0); lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(lbl)
			_small_btn(row, "−", func(): hub.oath_set(o.id, Save.oath_rank(o.id)-1); show_ledger(hub), 70)
			_small_btn(row, "+", func(): hub.oath_set(o.id, Save.oath_rank(o.id)+1); show_ledger(hub), 70)
			v.add_child(row)
		_para(v, "Total Heat: %d" % Save.total_weight(), WARM)
	else:
		_para(v, "Oaths unlock after your first clear.", Color(0.65, 0.6, 0.55))
	_btn(v, "Close", func(): _close_modal())
	_focus_first(v)

# ---------------- title ----------------
## Title: no box. Big gold logotype over the darkened workshop (main builds the backdrop),
## a one-line tagline, a vertical menu bottom-left like a Hades main menu.
func show_title(main) -> void:
	_close_modal()
	_modal_name = "title"
	if hud_root: hud_root.visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal = root
	add_child(root)
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new(); var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.015, 0.02, 0.96)); g.add_point(0.55, Color(0.03, 0.015, 0.02, 0.7)); g.set_color(g.get_point_count() - 1, Color(0.03, 0.015, 0.02, 0.0))
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(1, 0); gt.width = 256; gt.height = 4
	shade.texture = gt; shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2.ZERO; shade.size = Vector2(1450, 1080); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var logo := _lbl("UNFIRED", FONT_HEAD, 150, GOLD_HI, 18)
	logo.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.02))
	logo.position = Vector2(110, 150)
	root.add_child(logo)
	var tag := _lbl("A clay child of a dying god descends the Kiln-Under.", FONT_SC, 32, BONE, 6)
	tag.position = Vector2(118, 340)
	root.add_child(tag)
	# round 4 M2.7: hero key art on the right (a render we own), about 900 px tall in x 1150-1850, fully opaque
	# round 5 (spec 5 M1.6): the whole clay child (player_title.png: tunic closed, blade inside the canvas), feet in the
	# frame at y ~1048; the receive render (cut at the waist, sword leaving the figure) is only the fall-back
	var whole := ResourceLoader.exists("res://art/portraits/player_title.png")
	var art: Texture2D = load("res://art/portraits/player_title.png") if whole else _portrait("player", "receive_hephaestus")
	if art:
		var img := art.get_image()
		if img and img.is_compressed(): img.decompress()
		var u: Rect2i = img.get_used_rect() if img else Rect2i(0, 0, art.get_width(), art.get_height())
		var sc := minf(960.0 / float(maxi(1, u.size.y)), 700.0 / float(maxi(1, u.size.x)))
		if whole: sc = minf(950.0 / float(maxi(1, u.size.y)), 860.0 / float(maxi(1, u.size.x)))   # r5: the low sword makes the figure 0.92x as wide as tall; 860 keeps it >= 900 px tall (blade tip may reach x ~990, body inside 1100-1850)
		var ka := TextureRect.new(); ka.name = "KeyArt"; ka.texture = art
		ka.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ka.stretch_mode = TextureRect.STRETCH_SCALE
		ka.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ka.size = Vector2(art.get_width(), art.get_height()) * sc
		var left := 1150.0 + (700.0 - u.size.x * sc) * 0.5
		if whole: left = 1850.0 - u.size.x * sc   # r5: right edge of the opaque figure at x 1850
		var top := (1050.0 if whole else 1100.0) - u.size.y * sc   # whole figure: feet inside; receive render: feet just leave the frame
		ka.position = Vector2(left - u.position.x * sc, top - u.position.y * sc)
		root.add_child(ka)
	# menu entries as plain text (no boxes) with a gold marker on the selected one
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6)
	v.position = Vector2(150, 560)
	root.add_child(v)
	var mark := Diamond.new(); mark.name = "MenuMark"; mark.col = GOLD_HI; mark.slot = "passive"; mark.sym_s = 11.0
	mark.size = Vector2(30, 30); mark.visible = false
	root.add_child(mark)
	var flat := StyleBoxEmpty.new(); flat.content_margin_left = 4; flat.content_margin_top = 4; flat.content_margin_bottom = 4
	for e in [["Enter the Workshop", func(): _close_modal(); main.show_hub()], ["Options", func(): show_options()], ["Controls", func(): show_controls()]]:
		var b := _btn(v, e[0], e[1])
		b.custom_minimum_size = Vector2(560, 58)
		b.add_theme_font_override("font", FONT_HEAD)
		b.add_theme_font_size_override("font_size", 38)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]: b.add_theme_stylebox_override(st, flat)
		b.add_theme_color_override("font_color", Color(BONE, 0.82))
		b.add_theme_color_override("font_hover_color", GOLD_HI)
		b.add_theme_color_override("font_focus_color", GOLD_HI)
		b.add_theme_color_override("font_pressed_color", GOLD_HI)
		b.add_theme_constant_override("outline_size", 6)
		b.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func():
			mark.visible = true
			mark.position = Vector2(v.position.x - 42.0, v.position.y + b.position.y + (b.size.y - 30.0) * 0.5))
	var keys := _lbl("Strike J / LMB  ·  Special K  ·  Cast L / RMB  ·  Dash Space  ·  Plea U  ·  Interact E  ·  Pause Esc", FONT_BOLD, 27, Color(0.92, 0.87, 0.78), 6)
	keys.position = Vector2(112, 1010)
	root.add_child(keys)
	_focus_first(v)

# ---------------- pause ----------------
## Esc: closes Options/Controls back to where they were opened (title or pause), closes the pause
## menu, or opens it in the hub / a run. Does nothing on title, ending, run-over. Returns true if used.
func _handle_pause_key() -> bool:
	if _modal_name in ["options", "controls", "status"]:
		_close_modal_to_prev()
		return true
	if paused:
		resume()
		return true
	if _modal_name in ["title", "ending", "runover"]: return false
	var m := get_tree().get_first_node_in_group("main")
	if m and not (String(m.get("screen")) in ["hub", "run"]): return false
	toggle_pause()
	return true

func toggle_pause() -> void:
	if _modal_name in ["title","ending","runover"]: return
	if paused:
		resume()
	else:
		paused = true
		get_tree().paused = true
		_pause_menu()

func _pause_menu() -> void:
	var v := _open_modal("Paused", "pause", 700.0)
	for e in [["Resume", func(): resume()], ["Options", func(): show_options()], ["Controls", func(): show_controls()], ["Status effects", func(): show_status_page()], ["Abandon run → Workshop", func(): resume(); _goto_hub()]]:
		var b := _btn(v, e[0], e[1]); b.custom_minimum_size = Vector2(630, 60); b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_focus_first(v)

func resume() -> void:
	paused = false
	get_tree().paused = false
	if _modal_name == "pause": _close_modal()

# ---------------- options (Video/Audio) ----------------
func _opt_label(text: String) -> Label:
	var l := _lbl(text, FONT_BODY, 26, BONE, 4); l.custom_minimum_size = Vector2(300, 0)
	return l

func show_options() -> void:
	var v := _open_modal("Options", "options", 900.0)
	# 3D render scale 0.5–1.0
	var rs_row := HBoxContainer.new()
	rs_row.add_child(_opt_label("3D Render Scale"))
	var rs := HSlider.new(); rs.min_value = 0.5; rs.max_value = 1.0; rs.step = 0.05
	rs.value = get_viewport().scaling_3d_scale
	rs.custom_minimum_size = Vector2(380, 28)
	var rs_val := _lbl("%d%%" % int(rs.value*100), FONT_BOLD, 26, GOLD_HI, 4)
	rs.value_changed.connect(func(x):
		get_viewport().scaling_3d_scale = x
		rs_val.text = "%d%%" % int(x*100))
	rs_row.add_child(rs); rs_row.add_child(rs_val); v.add_child(rs_row)
	var sk := CheckBox.new(); sk.text = "Screen shake"; sk.button_pressed = not Juice.disabled
	sk.toggled.connect(func(on): Juice.disabled = not on)
	v.add_child(sk)
	var vs := CheckBox.new(); vs.text = "VSync"
	vs.button_pressed = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	vs.toggled.connect(func(on):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED))
	v.add_child(vs)
	var fs := CheckBox.new(); fs.text = "Fullscreen"
	fs.button_pressed = DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(on):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	v.add_child(fs)
	# round 6 (spec A1.2): the first-time status strip can be switched off (saved)
	var sh := CheckBox.new(); sh.text = "Status hints"; sh.name = "StatusHints"
	sh.button_pressed = status_hints_on()
	sh.toggled.connect(func(on):
		Save.data["status_hints"] = on
		Save.save_game())
	v.add_child(sh)
	for cb in [sk, vs, fs, sh]:
		cb.add_theme_font_size_override("font_size", 26)
		cb.add_theme_color_override("font_color", BONE)
	for bus in [["Master",0],["Music",1],["SFX",2]]:
		var row := HBoxContainer.new()
		row.add_child(_opt_label(bus[0]))
		var sl := HSlider.new(); sl.min_value = 0; sl.max_value = 1; sl.step = 0.05
		sl.custom_minimum_size = Vector2(380, 28)
		var bi:int = bus[1]
		sl.value = db_to_linear(AudioServer.get_bus_volume_db(bi)) if AudioServer.bus_count > bi else 0.8
		sl.value_changed.connect(func(x):
			if AudioServer.bus_count > bi: AudioServer.set_bus_volume_db(bi, linear_to_db(max(x,0.0001))))
		row.add_child(sl); v.add_child(row)
	var b := _btn(v, "Back", func(): _close_modal_to_prev()); b.custom_minimum_size = Vector2(830, 60)
	_focus_first(v)

func show_controls() -> void:
	var v := _open_modal("Controls", "controls", 1000.0)
	_para(v, "Move: WASD / Left stick\nAttack: J / Left-click / Gamepad X\nSpecial: K / Gamepad Y\nCast (clay shard): L / Right-click / Gamepad B\nDash (2 charges, i-frames): Space / Shift / Gamepad RB\nPlea (super): U / Gamepad LB\nInteract / skip line: E / Enter / Gamepad A\nPause: Esc / Start\n\nShards lodge in enemies — walk over them to reclaim.", BONE, 26)
	# round 3 (SIDE A, A1 credits): the two credit lines the licences ask for; CREDITS.md has the full list
	_para(v, "Characters: Quaternius (CC0)     Fonts: Fira Sans, Alegreya SC (OFL)\nMusic: Stable Audio Open Small, powered by Stability AI", GOLD, 24)
	var b := _btn(v, "Back", func(): _close_modal_to_prev()); b.custom_minimum_size = Vector2(930, 60)
	_focus_first(v)

# ---------------- Round 6 A1.4: pause -> Status effects ----------------
const SP_NAME_PX := 30
const SP_TEXT_PX := 26
const SP_ICON := 40
## every status (Blind once a blinding boon is owned): icon, name in its god colour, its full lines from status.gd
func show_status_page() -> void:
	var v := _open_modal("Status effects", "status", 1180.0)
	var ids: Array = ["rime", "scorch", "bloom", "umbra"]
	if Status.blind_owned(): ids.append("blind")
	var plate := Color(0.07, 0.05, 0.07)
	for id in ids:
		var row := HBoxContainer.new()
		row.name = "Status_" + id
		row.add_theme_constant_override("separation", 16)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(SP_ICON, SP_ICON)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.draw.connect(func(): draw_status_icon(ic, id, ic.size * 0.5, SP_ICON))
		row.add_child(ic)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)
		var c := Status.color(id)
		var k := 0.0
		while contrast(c.lightened(k), plate) < KW_MIN_CONTRAST and k < 0.9: k += 0.05
		var nm := _lbl(Status.status_name(id), FONT_BOLD, SP_NAME_PX, c.lightened(k), 4)
		nm.name = "SpName"
		col.add_child(nm)
		var tx := _lbl("\n".join(Status.full_lines(id)), FONT_BODY, SP_TEXT_PX, BONE, 4)
		tx.name = "SpText"
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.custom_minimum_size = Vector2(_btn_w - SP_ICON - 16.0, 0)
		col.add_child(tx)
	var boss := _lbl(Status.BOSS_LINE, FONT_BOLD, SP_TEXT_PX, GOLD, 4)
	boss.name = "SpBoss"
	v.add_child(boss)
	var b := _btn(v, "Back", func(): _close_modal_to_prev())
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if is_inside_tree(): b.call_deferred("grab_focus")

## the status page's rows (tests): [{id, name, text, name_px, text_px, name_col}] + the boss line, canvas px
func status_page_rows() -> Dictionary:
	if _modal_name != "status" or modal == null or not is_instance_valid(modal): return {}
	var rows := []
	for n in modal.find_children("Status_*", "HBoxContainer", true, false):
		var nm: Label = n.find_child("SpName", true, false)
		var tx: Label = n.find_child("SpText", true, false)
		rows.append({"id": String(n.name).trim_prefix("Status_"), "name": nm.text, "text": tx.text, "name_px": nm.get_theme_font_size("font_size"),
			"text_px": tx.get_theme_font_size("font_size"), "name_col": nm.get_theme_color("font_color"), "rect": (n as Control).get_global_rect()})
	var bl: Label = modal.find_child("SpBoss", true, false)
	return {"rows": rows, "boss": bl.text if bl else "", "boss_px": bl.get_theme_font_size("font_size") if bl else 0,
		"panel": (modal as Control).get_global_rect()}

func _close_modal_to_prev() -> void:
	# close the options/controls overlay; reopen whatever it was opened from
	_close_modal()
	if paused:
		_pause_menu()
	else:
		var m := get_tree().get_first_node_in_group("main")
		if m and String(m.get("screen")) == "title": m.show_title()
