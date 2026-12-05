extends CanvasLayer
## UI — HUD + every overlay, built in code (no .tscn). In group "hud".
## Run/Hub/Main call the show_*/hide_*/set_* methods. Overlays are also driveable
## headlessly because Run/Hub keep the authoritative logic and just notify the UI.

const WARM := Color(0.86, 0.47, 0.22)
const BONE := Color(0.93, 0.88, 0.78)
const INK := Color(0.08, 0.05, 0.05)

var hp_bar: ProgressBar
var plea_bar: ProgressBar
var curr_lbl: Label
var room_lbl: Label
var boon_lbl: Label
var prompt_lbl: Label
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var dlg_box: PanelContainer
var dlg_who: Label
var dlg_txt: Label
var hp_lbl: Label
var modal: PanelContainer      # the one active overlay
var paused := false
var _modal_name := ""

const GOLD := Color(0.88, 0.66, 0.32)
const FONT_BODY := preload("res://art/fonts/Marcellus-Regular.ttf")
const FONT_HEAD := preload("res://art/fonts/Cinzel.ttf")
static var FONT_NUM: FontVariation

## v2 look: inked gold-trimmed panels, Marcellus body text, Cinzel headings, outlined labels.
func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = FONT_BODY
	th.default_font_size = 22
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.085, 0.045, 0.055, 0.93)
	panel.border_color = GOLD; panel.set_border_width_all(2)
	panel.set_corner_radius_all(3)
	panel.shadow_color = Color(0, 0, 0, 0.55); panel.shadow_size = 10
	panel.set_content_margin_all(20)
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_stylebox("panel", "Panel", panel)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var b := StyleBoxFlat.new()
		b.bg_color = {"normal": Color(0.17, 0.08, 0.08), "hover": Color(0.42, 0.17, 0.08), "pressed": Color(0.6, 0.28, 0.1), "focus": Color(0.3, 0.12, 0.08), "disabled": Color(0.1, 0.08, 0.08)}[st]
		b.border_color = GOLD if st != "disabled" else Color(0.35, 0.3, 0.25)
		b.set_border_width_all(1); b.border_width_bottom = 3
		b.set_corner_radius_all(2)
		b.content_margin_left = 16; b.content_margin_right = 16; b.content_margin_top = 7; b.content_margin_bottom = 7
		if st == "focus": b.draw_center = false; b.border_color = Color(1.0, 0.85, 0.5)
		th.set_stylebox(st, "Button", b)
	th.set_color("font_color", "Button", BONE)
	th.set_color("font_hover_color", "Button", Color(1.0, 0.9, 0.7))
	th.set_color("font_outline_color", "Button", INK)
	th.set_constant("outline_size", "Button", 4)
	th.set_color("font_outline_color", "Label", INK)
	th.set_constant("outline_size", "Label", 5)
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.06, 0.03, 0.03, 0.9)
	bg.border_color = Color(0.05, 0.02, 0.02); bg.set_border_width_all(2); bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.82, 0.2, 0.12)
	fill.border_color = Color(1.0, 0.55, 0.3); fill.border_width_top = 2; fill.set_corner_radius_all(2)
	th.set_stylebox("background", "ProgressBar", bg)
	th.set_stylebox("fill", "ProgressBar", fill)
	th.set_color("font_outline_color", "ProgressBar", INK)
	th.set_constant("outline_size", "ProgressBar", 4)
	return th

func _ready() -> void:
	if FONT_NUM == null:
		FONT_NUM = FontVariation.new(); FONT_NUM.base_font = FONT_HEAD
		FONT_NUM.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	add_to_group("hud")
	layer = 10
	if get_tree() and get_tree().root: get_tree().root.theme = _make_theme()
	_build_hud()
	Game.hp_changed.connect(_on_hp)
	Game.plea_changed.connect(_on_plea)
	Game.currency_changed.connect(_on_curr)
	Game.boons_changed.connect(_on_boons)

# ---------------- HUD ----------------
func _build_hud() -> void:
	var root := Control.new()
	root.name = "HUD"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- v2 HUD (Hades-like layout): health bottom-left with Plea gauge above it, boons stacked
	# above that, currencies top-right, room nameplate top-centre. Big outlined text for readability.
	var hp_frame := PanelContainer.new()
	var hfs := StyleBoxFlat.new(); hfs.bg_color = Color(0.05, 0.02, 0.03, 0.85)
	hfs.border_color = GOLD; hfs.set_border_width_all(2); hfs.set_corner_radius_all(3)
	hfs.set_content_margin_all(8); hfs.shadow_color = Color(0, 0, 0, 0.6); hfs.shadow_size = 6
	hp_frame.add_theme_stylebox_override("panel", hfs)
	hp_frame.position = Vector2(36, 1080 - 128)
	root.add_child(hp_frame)
	var hv := VBoxContainer.new(); hv.add_theme_constant_override("separation", 6)
	hp_frame.add_child(hv)
	var hrow := HBoxContainer.new(); hrow.add_theme_constant_override("separation", 12)
	hv.add_child(hrow)
	hp_lbl = Label.new(); hp_lbl.text = "80 / 80"
	hp_lbl.add_theme_font_override("font", FONT_NUM)
	hp_lbl.add_theme_font_size_override("font_size", 34)
	hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.85))
	hp_lbl.add_theme_constant_override("outline_size", 8)
	hp_lbl.custom_minimum_size = Vector2(150, 0)
	hrow.add_child(hp_lbl)
	hp_bar = ProgressBar.new()
	hp_bar.min_value = 0; hp_bar.max_value = 80; hp_bar.value = 80
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(380, 30)
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hpf := StyleBoxFlat.new(); hpf.bg_color = Color(0.82, 0.16, 0.10); hpf.set_corner_radius_all(2)
	hpf.border_color = Color(1.0, 0.55, 0.35); hpf.border_width_top = 2
	hp_bar.add_theme_stylebox_override("fill", hpf)
	var hpb := StyleBoxFlat.new(); hpb.bg_color = Color(0.12, 0.04, 0.04, 0.95); hpb.set_corner_radius_all(2)
	hpb.border_color = Color(0, 0, 0); hpb.set_border_width_all(2)
	hp_bar.add_theme_stylebox_override("background", hpb)
	hrow.add_child(hp_bar)
	var prow := HBoxContainer.new(); prow.add_theme_constant_override("separation", 12)
	hv.add_child(prow)
	var pl := Label.new(); pl.text = "PLEA"
	pl.add_theme_font_override("font", FONT_NUM); pl.add_theme_font_size_override("font_size", 20)
	pl.add_theme_color_override("font_color", GOLD); pl.custom_minimum_size = Vector2(150, 0)
	prow.add_child(pl)
	plea_bar = ProgressBar.new()
	plea_bar.min_value = 0; plea_bar.max_value = 100; plea_bar.value = 0
	plea_bar.show_percentage = false
	plea_bar.custom_minimum_size = Vector2(380, 14)
	plea_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pf := StyleBoxFlat.new(); pf.bg_color = GOLD; pf.set_corner_radius_all(2)
	plea_bar.add_theme_stylebox_override("fill", pf)
	prow.add_child(plea_bar)

	curr_lbl = _mklabel(root, Vector2(1920 - 1110, 1080 - 64), "")
	curr_lbl.custom_minimum_size = Vector2(1074, 0)
	curr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	curr_lbl.add_theme_font_override("font", FONT_NUM)
	curr_lbl.add_theme_font_size_override("font_size", 28)
	curr_lbl.add_theme_constant_override("outline_size", 8)
	boon_lbl = _mklabel(root, Vector2(36, 1080 - 172), "")
	boon_lbl.custom_minimum_size = Vector2(700, 30)
	boon_lbl.add_theme_font_size_override("font_size", 22)
	boon_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.62))
	boon_lbl.add_theme_constant_override("outline_size", 7)

	room_lbl = _mklabel(root, Vector2(0, 26), "")
	room_lbl.custom_minimum_size = Vector2(1920, 0)
	room_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_lbl.add_theme_font_override("font", FONT_NUM)
	room_lbl.add_theme_font_size_override("font_size", 32)
	room_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.6))
	room_lbl.add_theme_constant_override("outline_size", 9)

	prompt_lbl = _mklabel(root, Vector2(0, 0), "")
	prompt_lbl.position = Vector2(660, 760)
	prompt_lbl.add_theme_font_size_override("font_size", 24)
	prompt_lbl.add_theme_color_override("font_color", WARM)

	boss_box = VBoxContainer.new()
	boss_box.position = Vector2(560, 940)
	boss_box.custom_minimum_size = Vector2(800, 40)
	boss_box.visible = false
	root.add_child(boss_box)
	var bn := Label.new(); bn.text = "THE KILNWARDEN"; bn.add_theme_color_override("font_color", GOLD)
	bn.add_theme_font_override("font", FONT_NUM); bn.add_theme_font_size_override("font_size", 30)
	bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(bn)
	boss_bar = ProgressBar.new(); boss_bar.custom_minimum_size = Vector2(800, 26)
	boss_bar.show_percentage = false
	boss_box.add_child(boss_bar)

	# dialogue box (bottom)
	dlg_box = PanelContainer.new()
	dlg_box.position = Vector2(360, 820)
	dlg_box.custom_minimum_size = Vector2(1200, 150)
	dlg_box.visible = false
	root.add_child(dlg_box)
	var dv := VBoxContainer.new(); dlg_box.add_child(dv)
	dlg_who = Label.new(); dlg_who.add_theme_color_override("font_color", WARM)
	dlg_who.add_theme_font_override("font", FONT_HEAD)
	dlg_who.add_theme_font_override("font", FONT_NUM)
	dlg_who.add_theme_font_size_override("font_size", 30)
	dlg_who.add_theme_color_override("font_color", GOLD)
	dv.add_child(dlg_who)
	dlg_txt = Label.new(); dlg_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_txt.custom_minimum_size = Vector2(1160, 80)
	dlg_txt.add_theme_font_size_override("font_size", 25)
	dlg_txt.add_theme_color_override("font_color", Color(0.97, 0.93, 0.86))
	dv.add_child(dlg_txt)

func _mklabel(parent: Node, pos: Vector2, text: String) -> Label:
	var l := Label.new(); l.text = text; l.position = pos
	l.add_theme_color_override("font_color", BONE)
	parent.add_child(l)
	return l

func _on_hp(hp: float, maxhp: float) -> void:
	if hp_bar: hp_bar.max_value = maxhp; hp_bar.value = hp
	if hp_lbl: hp_lbl.text = "%d / %d" % [int(ceil(hp)), int(maxhp)]
func _on_plea(v: float, mx: float) -> void:
	if plea_bar: plea_bar.max_value = mx; plea_bar.value = v
func _on_curr() -> void:
	if curr_lbl: curr_lbl.text = "◆ %d Shards    ✦ %d Embers    ● %d Obols" % [Game.run_shards, Game.run_embers, Game.obols]
func _on_boons() -> void:
	if not boon_lbl: return
	var parts := []
	for slot in Data.SLOTS:
		if Game.boons.has(slot):
			var b = Game.boons[slot]
			var bd: Dictionary = Data.boon_by_id(String(b.id))
			parts.append("%s: %s" % [slot.capitalize(), bd.get("name", String(b.id).capitalize())])
	for p in Game.passives:
		parts.append(String(p.id).capitalize())
	boon_lbl.text = "   ·   ".join(parts)

func flash_plea() -> void:
	if plea_bar: plea_bar.modulate = Color(1.4,1.2,0.6); create_tween().tween_property(plea_bar,"modulate",Color.WHITE,0.4)

func set_room_label(t: String) -> void:
	if room_lbl: room_lbl.text = t
func set_prompt(t: String) -> void:
	if prompt_lbl: prompt_lbl.text = t
func set_boss_hp(h: float, m: float) -> void:
	if not boss_box: return
	boss_box.visible = h > 0.0
	boss_bar.max_value = m; boss_bar.value = h
func hub_banner(sh:int, em:int, cl:int, de:int) -> void:
	if curr_lbl: curr_lbl.text = "◆ %d Shards    ✦ %d Embers    Clears %d    Deaths %d" % [sh, em, cl, de]

# ---------------- dialogue ----------------
func say(who: String, text: String) -> void:
	if not dlg_box: return
	dlg_box.visible = true
	dlg_who.text = who
	dlg_txt.text = text
	var t := get_tree().create_timer(4.0)
	t.timeout.connect(func(): if dlg_who.text == who and dlg_txt.text == text: dlg_box.visible = false)

# ---------------- modal helper ----------------
func _open_modal(title: String, name_id: String) -> VBoxContainer:
	_close_modal()
	_modal_name = name_id
	modal = PanelContainer.new()
	# centred on the 1920x1080 canvas (the old CENTER anchor + offset pushed it off-screen)
	modal.position = Vector2(410, 250)
	modal.custom_minimum_size = Vector2(1100, 0)
	add_child(modal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	modal.add_child(v)
	var h := Label.new(); h.text = title
	h.add_theme_font_override("font", FONT_HEAD)
	h.add_theme_font_size_override("font_size", 34)
	h.add_theme_color_override("font_color", GOLD)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	return v

func _close_modal() -> void:
	if modal and is_instance_valid(modal): modal.queue_free()
	modal = null
	_modal_name = ""

func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new(); b.text = text
	b.add_theme_font_size_override("font_size", 24)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(1060, 64)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# ---------------- doors ----------------
func show_doors(choices: Array) -> void:
	var v := _open_modal("Choose a door", "doors")
	for i in choices.size():
		var idx := i
		_btn(v, choices[i].label, func():
			if get_tree().get_first_node_in_group("run"):
				var r = get_tree().get_first_node_in_group("run")
				if choices[idx].get("type","") == "continue": r.take_continue()
				else: r.choose_door(idx))
func hide_doors() -> void:
	if _modal_name == "doors": _close_modal()

# ---------------- boons ----------------
func show_boons(choices: Array, god: String) -> void:
	var v := _open_modal("%s offers" % god, "boons")
	for i in choices.size():
		var idx := i
		var c = choices[i]
		var txt := "[%s] %s — %s" % [c.rarity.capitalize(), c.boon.name, _boon_desc(c.boon, c.rarity)]
		_btn(v, txt, func():
			var r = get_tree().get_first_node_in_group("run")
			if r: r.choose_boon(idx))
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

# ---------------- shop ----------------
func show_shop(items: Array, obols: int) -> void:
	var v := _open_modal("Charon's Wares (Obols: %d)" % obols, "shop")
	for i in items.size():
		var idx := i
		_btn(v, "%s — %d obols" % [items[i].label, items[i].cost], func():
			var r = get_tree().get_first_node_in_group("run")
			if r: r.shop_buy(idx))
	_btn(v, "Leave", func():
		var r = get_tree().get_first_node_in_group("run")
		if r: r.shop_leave())
func hide_shop() -> void:
	if _modal_name == "shop": _close_modal()

# ---------------- fate gate ----------------
func show_fate(run) -> void:
	var v := _open_modal("The Fate Gate", "fate")
	var d := Label.new()
	d.text = "Pay 20% HP. The next 3 rooms are cursed (enemies hit harder).\nIn return: a guaranteed Epic boon."
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(1060, 0)
	d.add_theme_font_size_override("font_size", 24)
	v.add_child(d)
	_btn(v, "Accept the bargain", func(): _close_modal(); run.decide_fate(true))
	_btn(v, "Refuse", func(): _close_modal(); run.decide_fate(false))

# ---------------- surface / ending ----------------
func show_surface(run) -> void:
	var v := _open_modal("The surface is near. What will you do?", "surface")
	_btn(v, "Let Hades die — walk out", func(): _close_modal(); run.surface_choice("let"))
	_btn(v, "Take his place at the wheel", func(): _close_modal(); run.surface_choice("take"))
	_btn(v, "Break the bargain", func(): _close_modal(); run.surface_choice("break"))

func show_ending(e: Dictionary, stats: Dictionary) -> void:
	var v := _open_modal("Ending — %s" % e.name, "ending")
	var d := Label.new(); d.text = e.desc
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(760,0)
	v.add_child(d)
	v.add_child(_stats_label(stats))
	_btn(v, "Back to the workshop", func(): _close_modal(); _goto_hub())

func show_run_over(cause: String, stats: Dictionary, run) -> void:
	var v := _open_modal("You are unfired.", "runover")
	v.add_child(_stats_label(stats))
	_btn(v, "Back to the workshop", func(): _close_modal(); _goto_hub())

func _stats_label(s: Dictionary) -> Label:
	var l := Label.new()
	var mins := int(s.time) / 60; var secs := int(s.time) % 60
	l.text = "Rooms cleared: %d   Time: %d:%02d\nShards earned: %d (kept)   Embers: %d\nFavoured god: %s\nNext unlock: %s" % [
		s.rooms, mins, secs, s.shards, s.embers, String(s.fav).capitalize(), s.next_unlock]
	l.add_theme_color_override("font_color", BONE)
	return l

func _goto_hub() -> void:
	var m := get_tree().get_first_node_in_group("main")
	if m: m.show_hub()

# ---------------- wheel ----------------
func show_wheel(hub) -> void:
	var v := _open_modal("Potter's Wheel — Shards: %d" % Save.data.shards, "wheel")
	for node in Data.WHEEL:
		var n = node.n
		var row := HBoxContainer.new()
		var unlocked := Save.wheel_unlocked(n)
		var lbl := Label.new()
		var side := Save.wheel_side(n)
		lbl.text = "#%d  [A: %s | B: %s]  %s" % [n, node.a, node.b, ("✔" if unlocked else "locked")]
		lbl.custom_minimum_size = Vector2(560,0)
		lbl.add_theme_color_override("font_color", (BONE if unlocked else Color(0.5,0.45,0.4)))
		row.add_child(lbl)
		if not unlocked:
			_btn(row, "Unlock (%d)" % (40+n*20), func():
				if hub.wheel_unlock(n): show_wheel(hub))
		else:
			_btn(row, ("→B" if side=="a" else "→A"), func():
				hub.wheel_swap(n, ("b" if Save.wheel_side(n)=="a" else "a")); show_wheel(hub))
		v.add_child(row)
	_btn(v, "Close", func(): _close_modal())

# ---------------- ledger + oaths ----------------
func show_ledger(hub) -> void:
	var v := _open_modal("Fate's Ledger & Oaths", "ledger")
	var done := 0
	for b in Data.LEDGER:
		if Save.data.ledger_done.get(b.id, false): done += 1
	var ll := Label.new(); ll.text = "Bounties complete: %d/%d" % [done, Data.LEDGER.size()]
	ll.add_theme_color_override("font_color", BONE); v.add_child(ll)
	if Save.data.clears > 0:
		for o in Data.OATHS:
			var row := HBoxContainer.new()
			var r := Save.oath_rank(o.id)
			var lbl := Label.new(); lbl.text = "%s  (rank %d)  — %s" % [o.name, r, o.desc]
			lbl.custom_minimum_size = Vector2(560,0); lbl.add_theme_color_override("font_color", BONE)
			row.add_child(lbl)
			_btn(row, "-", func(): hub.oath_set(o.id, Save.oath_rank(o.id)-1); show_ledger(hub))
			_btn(row, "+", func(): hub.oath_set(o.id, Save.oath_rank(o.id)+1); show_ledger(hub))
			v.add_child(row)
		var tw := Label.new(); tw.text = "Total Heat: %d" % Save.total_weight()
		tw.add_theme_color_override("font_color", WARM); v.add_child(tw)
	else:
		var hint := Label.new(); hint.text = "Oaths unlock after your first clear."
		hint.add_theme_color_override("font_color", Color(0.6,0.55,0.5)); v.add_child(hint)
	_btn(v, "Close", func(): _close_modal())

# ---------------- title ----------------
func show_title(main) -> void:
	var v := _open_modal("UNFIRED", "title")
	v.get_child(0).add_theme_font_size_override("font_size", 72)
	var sub := Label.new()
	sub.text = "A clay child of a dying god descends the Kiln-Under.\nStrike (J/LMB) · Special (K) · Cast (L/RMB) · Dash (Space)\nPlea (U) · Interact (E) · Pause (Esc)"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sub.custom_minimum_size = Vector2(760,0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	_btn(v, "Enter the workshop", func(): _close_modal(); main.show_hub())
	_btn(v, "Options", func(): show_options())
	_btn(v, "Controls", func(): show_controls())

# ---------------- pause ----------------
func toggle_pause() -> void:
	if _modal_name in ["title","ending","runover"]: return
	if paused:
		resume()
	else:
		paused = true
		get_tree().paused = true
		var v := _open_modal("Paused", "pause")
		_btn(v, "Resume", func(): resume())
		_btn(v, "Options", func(): show_options())
		_btn(v, "Controls", func(): show_controls())
		_btn(v, "Abandon run → Workshop", func(): resume(); _goto_hub())

func resume() -> void:
	paused = false
	get_tree().paused = false
	if _modal_name == "pause": _close_modal()

# ---------------- options (Video/Audio) ----------------
func show_options() -> void:
	var v := _open_modal("Options", "options")
	# 3D render scale 0.5–1.0
	var rs_row := HBoxContainer.new()
	var rs_lbl := Label.new(); rs_lbl.text = "3D Render Scale"; rs_lbl.custom_minimum_size = Vector2(240,0)
	rs_lbl.add_theme_color_override("font_color", BONE); rs_row.add_child(rs_lbl)
	var rs := HSlider.new(); rs.min_value = 0.5; rs.max_value = 1.0; rs.step = 0.05
	rs.value = get_viewport().scaling_3d_scale
	rs.custom_minimum_size = Vector2(300, 20)
	var rs_val := Label.new(); rs_val.text = "%d%%" % int(rs.value*100); rs_val.add_theme_color_override("font_color", WARM)
	rs.value_changed.connect(func(x):
		get_viewport().scaling_3d_scale = x
		rs_val.text = "%d%%" % int(x*100))
	rs_row.add_child(rs); rs_row.add_child(rs_val); v.add_child(rs_row)
	# screen shake toggle
	var sk := CheckBox.new(); sk.text = "Screen shake"; sk.button_pressed = not Juice.disabled
	sk.toggled.connect(func(on): Juice.disabled = not on)
	v.add_child(sk)
	# vsync
	var vs := CheckBox.new(); vs.text = "VSync"
	vs.button_pressed = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	vs.toggled.connect(func(on):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED))
	v.add_child(vs)
	# fullscreen / window
	var fs := CheckBox.new(); fs.text = "Fullscreen"
	fs.button_pressed = DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(on):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	v.add_child(fs)
	# volumes
	for bus in [["Master",0],["Music",1],["SFX",2]]:
		var row := HBoxContainer.new()
		var bl := Label.new(); bl.text = bus[0]; bl.custom_minimum_size = Vector2(240,0)
		bl.add_theme_color_override("font_color", BONE); row.add_child(bl)
		var sl := HSlider.new(); sl.min_value = 0; sl.max_value = 1; sl.step = 0.05
		sl.custom_minimum_size = Vector2(300,20)
		var bi:int = bus[1]
		sl.value = db_to_linear(AudioServer.get_bus_volume_db(bi)) if AudioServer.bus_count > bi else 0.8
		sl.value_changed.connect(func(x):
			if AudioServer.bus_count > bi: AudioServer.set_bus_volume_db(bi, linear_to_db(max(x,0.0001))))
		row.add_child(sl); v.add_child(row)
	_btn(v, "Back", func(): _close_modal_to_prev())

func show_controls() -> void:
	var v := _open_modal("Controls", "controls")
	var t := Label.new()
	t.text = "Move: WASD / Left stick\nAttack: J / Left-click / Gamepad X\nSpecial: K / Gamepad Y\nCast (clay shard): L / Right-click / Gamepad B\nDash (2 charges, i-frames): Space / Shift / Gamepad RB\nPlea (super): U / Gamepad LB\nInteract: E / Gamepad A\nPause: Esc / Start\n\nShards lodge in enemies — walk over them to reclaim."
	t.add_theme_color_override("font_color", BONE)
	v.add_child(t)
	_btn(v, "Back", func(): _close_modal_to_prev())

func _close_modal_to_prev() -> void:
	# simplistic: close the options/controls overlay; if paused, reopen pause
	_close_modal()
	if paused:
		var v := _open_modal("Paused", "pause")
		_btn(v, "Resume", func(): resume())
		_btn(v, "Options", func(): show_options())
		_btn(v, "Controls", func(): show_controls())
		_btn(v, "Abandon run → Workshop", func(): resume(); _goto_hub())
