extends RefCounted
## Round 5 side checks (SIDE A, spec A3). Called once by tests/test.gd right after the 02c_hit shot:
##   if ResourceLoader.exists("res://tests/side_checks.gd"): await load("res://tests/side_checks.gd").run(self)
## `t` is the test node (its _ok, _wait, _shot, _key, _hero, _joint_rect, _cap_ok, main). Every A1 / A2 acceptance
## line lives here. The hero, the enemies' hp and the music cue are put back at the end so MAIN's route goes on as
## before. Lines that depend on MAIN's run.gd calls (spec M2.5) print "SKIP" (never FAIL) while those calls are missing.

const PRIORITY := ["tell", "bossphase"]

static func run(t) -> void:
	var main = t.main
	if main == null or main.run == null or not is_instance_valid(main.run) or main.run.player == null:
		print("  SKIP side checks: no run / player at the call site"); return
	var run = main.run
	var p = run.player
	var p0: Vector3 = p.global_position
	var face0: Vector3 = p.face
	var tm0: bool = p.test_mode
	# enemies: hp up so nothing dies during the checks, cool-downs left alone
	var saved := {}
	for e in t.get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("hp") != null and e.get("maxhp") != null and not e.is_in_group("boss"):
			saved[e.get_instance_id()] = [float(e.hp), float(e.maxhp)]
			e.maxhp = 99999.0; e.hp = 99000.0
	await _audio_checks(t, run)
	await _reward_checks(t, run)
	await _swing_check(t, run)
	await _numbers_check(t, run)
	await _status_checks(t, run)
	await _keyword_checks(t, run)
	await _status_page_checks(t, run)
	await _a4_checks(t, run)
	await _steps_check(t, run)
	await _run_end_checks(t, run)
	await _tint_checks(t, run)
	# put things back
	if is_instance_valid(p):
		p.global_position = p0; p.face = face0; p.test_mode = tm0; p.invuln = 0.0
		p.velocity = Vector3.ZERO; p.move_dir = Vector3.ZERO
	for e in t.get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and saved.has(e.get_instance_id()):
			var sv: Array = saved[e.get_instance_id()]
			e.maxhp = sv[1]; e.hp = minf(float(sv[0]), float(e.maxhp))
	for d in t.get_tree().get_nodes_in_group("damage_number"): d.queue_free()
	await t._wait(2)

# ---------------- helpers ----------------
static func _k(t) -> float:
	return 1080.0 / maxf(1.0, t.get_viewport().get_visible_rect().size.y)

static func _cam_target(cam: Camera3D) -> Vector3:
	var xf := cam.global_transform
	var fwd := -xf.basis.z
	if absf(fwd.y) < 0.01: return xf.origin
	return xf.origin + fwd * (-xf.origin.y / fwd.y)

static func _cam_right(cam: Camera3D) -> Vector3:
	var r := cam.global_transform.basis.x; r.y = 0.0
	return r.normalized()

static func _nearest(t, from: Vector3):
	var best = null; var bd := 1e9
	for e in t.get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.is_in_group("boss") or not bool(e.get("alive")): continue
		var d: float = from.distance_to(e.global_position)
		if d < bd: bd = d; best = e
	return best

static func _tri_has(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	return not (((d1 < 0) or (d2 < 0) or (d3 < 0)) and ((d1 > 0) or (d2 > 0) or (d3 > 0)))

# ---------------- A2.1 positional sound + priority, A2 names ----------------
static func _audio_checks(t, run) -> void:
	var cam: Camera3D = t.get_viewport().get_camera_3d()
	# every Audio.play_at("x") / play("x") name in scripts/ has a sound (MAIN's check only reads play)
	var missing := []
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd"): continue
		var src := FileAccess.get_file_as_string("res://scripts/" + f)
		var re := RegEx.new(); re.compile('Audio\\.play_at\\("([a-z_0-9]+)"')
		for m in re.search_all(src):
			var n := m.get_string(1)
			if not Audio.sfx.has(n) and not (n in missing): missing.append(n)
	for n in ["step1", "step2"]:
		if not Audio.sfx.has(n) and not (n in missing): missing.append(n)
	t._ok(missing.is_empty(), "A2: every Audio.play_at name + step1/step2 has a sound (missing %s)" % [missing])
	var e = _nearest(t, run.player.global_position)
	if cam == null or e == null:
		t._ok(false, "A2.1: no camera / enemy for the positional check"); return
	# (1) an enemy left of the screen (x < 25 %) winds up: its tell plays on a 3D voice, panned left
	var e0: Vector3 = e.global_position
	var st0 := String(e.state)
	for q in Audio._players3d: q.stop()
	var pos := _cam_target(cam) - _cam_right(cam) * 8.0
	pos.y = e0.y
	e.global_position = pos
	var sx: float = cam.unproject_position(pos).x / maxf(1.0, t.get_viewport().get_visible_rect().size.x)
	Audio._t += 0.1
	e._begin_wind()
	await t._wait(1)
	var on3d := "tell" in Audio.playing_3d()
	var tell_v = null
	for q in Audio._players3d:
		if String(Audio._voice_name.get(q, "")) == "tell" and q.playing: tell_v = q
	var loc: Vector3 = Audio.listener_local(tell_v.global_position if tell_v else pos)
	var pan_left: float = -loc.x / maxf(0.01, loc.length())
	t._ok(on3d and sx < 0.25 and pan_left >= 0.8,
		"A2.1: enemy at screen x %d %% (< 25) plays tell on a 3D voice = %s; listener sees it %.0f %% to the left (>= 80)" % [int(sx * 100.0), on3d, pan_left * 100.0])
	# (2) a 13-voice flood of other positional sounds leaves the tell playing (8 voices, tell never stolen)
	var names := ["ehurt", "explode", "cast", "shatter", "death", "ehurt", "explode", "cast", "shatter", "death", "ehurt", "explode", "cast"]
	var d0: int = Audio.dropped
	for n in names:
		Audio._t += 0.05
		Audio.play_at(n, pos + Vector3(randf_range(-2, 2), 0, 0))
	var tell_alive: bool = tell_v != null and tell_v.playing and String(Audio._voice_name.get(tell_v, "")) == "tell"
	t._ok(tell_alive and Audio.busy_voices_3d() == Audio._players3d.size(),
		"A2.1: 13-voice flood: tell still playing = %s, 3D voices busy %d/%d, %d dropped" % [tell_alive, Audio.busy_voices_3d(), Audio._players3d.size(), Audio.dropped - d0])
	# a flood on the 2D pool does not touch the 3D tell either
	for i in 13:
		Audio._t += 0.05
		Audio.play(["hit", "whiff", "dash", "ui"][i % 4], 1.0, -30.0)
	tell_alive = tell_v != null and tell_v.playing
	t._ok(tell_alive, "A2.1: 13 sounds on the 2D voices leave the 3D tell playing = %s" % tell_alive)
	for q in Audio._players3d: q.stop()
	for q in Audio._players: q.stop()
	e.global_position = e0
	e.state = "idle" if st0 != "wind" else st0
	e._tele.visible = false
	await t._wait(2)

# ---------------- Round 6 A1.3: status keywords on the boon cards ----------------
static func _kw_ids(hud) -> Array:
	return hud.keyword_boxes().map(func(k): return String(k.id))

static func _keyword_checks(t, run) -> void:
	var hud = t.main.ui
	if hud == null or not hud.has_method("keyword_boxes"):
		t._ok(false, "A1.3: no HUD / keyword_boxes"); return
	# (1) every boon text: each status word is coloured
	var rx := RegEx.new(); rx.compile("(?i)\\b(rim|scorch|bloom|umbra|froz|freez|root|blind)[a-z']*")
	var n_kw := 0; var n_col := 0; var left := []
	for b in Data.BOONS + Data.DUOS:
		var txt: String = hud._boon_desc(b, "common")
		for m in rx.search_all(txt):
			n_kw += 1
			if Status.keyword_id(m.get_string()) == "": left.append(m.get_string())
		n_col += Status.bbcode(txt).count("[color=")
	t._ok(n_kw > 0 and left.is_empty() and n_col == n_kw,
		"A1.3: %d boon + %d duo descriptions: %d status keywords, %d coloured, %d left uncoloured %s" % [Data.BOONS.size(), Data.DUOS.size(), n_kw, n_col, left.size(), left])
	# (2) the boon screen: Northgale Strike (Rime), Glassfrost (Rime + Scorch), Thornstrike (Bloom)
	var duo := {}
	for d in Data.DUOS:
		if String(d.id) == "glassfrost": duo = d
	var offers := [{"boon": Data.boon_by_id("B1"), "rarity": "common"}, {"boon": duo, "rarity": "rare"},
		{"boon": Data.boon_by_id("D1"), "rarity": "common"}]
	hud.show_boons(offers, "Boreas")
	await t._wait(4)
	var cards: Array = hud._kw_cards
	var bold_ok := true; var h_ok := true; var hs := []
	for c in cards:
		var ds = c.find_child("Desc", true, false)
		if not (ds is RichTextLabel) or (Array(c.get_meta("kw", [])).size() > 0 and String(ds.text).find("[b][color=") < 0): bold_ok = false
		# the card keeps its size: the rich text is as tall as a Label of the same text (+-3 px)
		if ds is RichTextLabel:
			var box := VBoxContainer.new(); box.size = Vector2(980, 10); box.position = Vector2(-3000, 0)
			var lb: Label = hud._lbl(String(c.get_meta("desc", "")), hud.FONT_BODY, 28, Color.WHITE, 5)
			lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lb.custom_minimum_size = Vector2(980, 0)
			box.add_child(lb); hud.add_child(box)
			await t._wait(2)
			hs.append("%d/%d" % [int(ds.size.y), int(lb.size.y)])
			if absf(ds.size.y - lb.size.y) > 3.0: h_ok = false
			box.queue_free()
	t._ok(cards.size() == 3 and bold_ok and h_ok,
		"A1.3: boon cards show status words in bold god colour (bbcode) and keep their size: desc height rich/label %s px" % [hs])
	var c0: int = hud.keyword_card(); var ids0 := _kw_ids(hud)
	# Right key -> card 1, Right -> card 2 (real key events); the strip follows within 2 frames
	var follow := []
	var lay1 := []
	for step in [1, 2]:
		var f0 := Engine.get_process_frames()
		t._key(KEY_RIGHT, true)
		var fr := -1
		for f in 4:
			await t._wait(1)
			if fr < 0 and hud.keyword_card() == step: fr = Engine.get_process_frames() - f0
		t._key(KEY_RIGHT, false)
		await t._wait(2)
		follow.append([step, fr, _kw_ids(hud)])
		if step == 1:
			lay1 = hud.keyword_boxes()
			await t._shot("03k_keywords")
	# one real mouse motion onto card 0
	var mp: Vector2 = t.get_viewport().get_final_transform() * (cards[0] as Control).get_global_rect().get_center()
	var mm := InputEventMouseMotion.new(); mm.position = mp; mm.global_position = mp
	var fm := Engine.get_process_frames()
	Input.parse_input_event(mm)
	var frm := -1
	for f in 4:
		await t._wait(1)
		if frm < 0 and hud.keyword_card() == 0: frm = Engine.get_process_frames() - fm
	var ids_m := _kw_ids(hud)
	var seq_ok: bool = c0 == 0 and ids0 == ["rime"] and follow.size() == 2 \
		and follow[0][1] >= 0 and follow[0][1] <= 2 and follow[0][2] == ["rime", "scorch"] \
		and follow[1][1] >= 0 and follow[1][1] <= 2 and follow[1][2] == ["bloom"] and frm >= 0 and frm <= 2 and ids_m == ["rime"]
	t._ok(seq_ok, "A1.3: keyword boxes follow the focus 0 -> 1 -> 2 (Right keys) -> 0 (mouse): card 0 %s; %s; mouse in %d frames %s" % [ids0, follow, frm, ids_m])
	# layout of card 1's two boxes (in the shot): under the hint row, x >= 640, >= 380 wide, sizes, contrast, covers nothing
	var plate: Color = hud.kw_plate_seen()
	var geo_ok := lay1.size() == 2
	var notes := []
	var hint_r: Rect2 = hud._kw_hint.get_global_rect()
	var vh: float = t.get_viewport().get_visible_rect().size.y
	for k in lay1:
		var r: Rect2 = k.box
		var ct: float = hud.contrast(k.text_col, plate); var cn: float = hud.contrast(k.title_col, plate)
		var hits := 0
		for c in cards:
			if r.intersects((c as Control).get_global_rect()): hits += 1
		if r.intersects(hint_r): hits += 1
		var ok: bool = r.position.y >= 930.0 and r.position.x >= 640.0 and r.size.x >= 380.0 and r.end.y <= vh \
			and int(k.title_px) >= 26 and int(k.text_px) >= 22 and ct >= 7.0 and cn >= 7.0 and hits == 0
		geo_ok = geo_ok and ok
		notes.append("%s box (%d,%d %dx%d) title %d px text %d px contrast %.1f/%.1f overlaps %d" % [k.id, r.position.x, r.position.y, r.size.x, r.size.y, k.title_px, k.text_px, cn, ct, hits])
	var port_ok := true
	if hud.boon_portrait and is_instance_valid(hud.boon_portrait) and lay1.size() > 0:
		port_ok = (lay1[0].box as Rect2).position.x >= 640.0   # the god's opaque right edge is kept <= 616 (round 5)
	t._ok(geo_ok and port_ok, "A1.3: keyword boxes under the hint row (y >= 930, hint ends %d): %s" % [int(hint_r.end.y), "; ".join(notes)])
	var away := InputEventMouseMotion.new(); away.position = Vector2(4, 4); away.global_position = Vector2(4, 4)
	Input.parse_input_event(away)
	hud.hide_boons()
	await t._wait(3)

# ---------------- Round 6 A1.4: pause -> Status effects ----------------
static func _pad(t, btn: int) -> void:
	var e := InputEventJoypadButton.new(); e.button_index = btn; e.pressed = true; e.device = 0
	Input.parse_input_event(e); await t._wait(3)
	var e2 := InputEventJoypadButton.new(); e2.button_index = btn; e2.pressed = false; e2.device = 0
	Input.parse_input_event(e2); await t._wait(3)

static func _focus_to(t, sub: String, key: int) -> String:
	for i in 6:
		if sub in t._focus_text().to_lower(): break
		if key >= 0: await t._tap(key)
		else: await _pad(t, JOY_BUTTON_DPAD_DOWN)
	return t._focus_text()

static func _status_page_checks(t, run) -> void:
	var ui = t.main.ui
	if ui == null or not ui.has_method("show_status_page"):
		t._ok(false, "A1.4: no status page"); return
	ui.hide_dialogue(); await t._wait(2)
	# (s1) keys: Esc -> pause, Down to "Status effects", Enter opens the page
	await t._tap(KEY_ESCAPE); await t._wait(2)
	var f1: String = await _focus_to(t, "status", KEY_DOWN)
	await t._tap(KEY_ENTER); await t._wait(3)
	var open1: bool = ui._modal_name == "status"
	var pg: Dictionary = ui.status_page_rows()
	var rows: Array = pg.get("rows", [])
	var ids := rows.map(func(r): return String(r.id))
	var want := ["rime", "scorch", "bloom", "umbra"]
	if Status.blind_owned(): want.append("blind")
	var txt_ok := true; var notes := []
	for r in rows:
		var lines: Array = Status.full_lines(String(r.id))
		var col_ok: bool = String(r.name) == Status.status_name(String(r.id)) and Color(r.name_col).s > 0.1 or String(r.id) == "blind"
		var ok: bool = col_ok and String(r.text) == "\n".join(lines) and lines.size() >= 1 and lines.size() <= 2 and int(r.text_px) >= 24 and int(r.name_px) >= 24
		txt_ok = txt_ok and ok
		notes.append("%s %d line(s) %d px" % [r.id, lines.size(), r.text_px])
	var boss_ok: bool = String(pg.get("boss", "")) == "The Kilnwarden shrugs off all of these." and int(pg.get("boss_px", 0)) >= 24
	var pr: Rect2 = pg.get("panel", Rect2())
	var vr: Rect2 = t.get_viewport().get_visible_rect()
	t._ok(open1 and ids == want and txt_ok and boss_ok and vr.encloses(pr),
		"A1.4 (s1) Esc, Down to '%s', Enter opens Status effects (%s): %s; last line '%s'; panel %s on screen" % [f1, open1, ", ".join(notes), pg.get("boss", ""), pr])
	await t._shot("06s_status_page")
	# (s2) Esc returns to the pause panel (not to the game)
	await t._tap(KEY_ESCAPE); await t._wait(3)
	t._ok(ui._modal_name == "pause" and t.get_tree().paused, "A1.4 (s2) Esc on the status page returns to the pause panel (modal=%s paused=%s)" % [ui._modal_name, t.get_tree().paused])
	# (s3) mouse: click "Status effects", then click Back
	var sb: Button = t._find_button("Status effects")
	var open3 := false; var back3 := false
	if sb != null:
		await t._click(sb); await t._wait(2)
		open3 = ui._modal_name == "status"
		var bb: Button = t._find_button("Back")
		if bb != null:
			await t._click(bb); await t._wait(3)
			back3 = ui._modal_name == "pause"
	t._ok(open3 and back3, "A1.4 (s3) mouse: click opens the status page (%s), click on Back returns to pause (%s)" % [open3, back3])
	# (s4) pad: D-pad down to "Status effects", A opens, Start closes back to pause
	await t._wait(2)
	var f4: String = await _focus_to(t, "status", -1)
	await _pad(t, JOY_BUTTON_A); await t._wait(2)
	var open4: bool = ui._modal_name == "status"
	await _pad(t, JOY_BUTTON_B); await t._wait(3)
	var back4: bool = ui._modal_name == "pause" and t.get_tree().paused
	await t._wait(2)
	await _focus_to(t, "status", -1)
	await _pad(t, JOY_BUTTON_A); await t._wait(2)
	var open4b: bool = ui._modal_name == "status"
	await _pad(t, JOY_BUTTON_START); await t._wait(3)
	var back4b: bool = ui._modal_name == "pause" and t.get_tree().paused
	t._ok(open4 and back4 and open4b and back4b, "A1.4 (s4) pad: D-pad to '%s', A opens the status page (%s), B returns to pause (%s); again A (%s), Start returns to pause (%s)" % [f4, open4, back4, open4b, back4b])
	# leave the pause the way a player does
	if ui._modal_name == "pause": await t._tap(KEY_ESCAPE)
	await t._wait_unpaused(30)
	if t.get_tree().paused: ui.resume()
	await t._wait(3)

# ---------------- Round 6 A4.1 / A4.2 ----------------
static func _a4_checks(t, run) -> void:
	var ui = t.main.ui
	if ui == null or not ui.has_method("bark_min_x"):
		t._ok(false, "A4: no bark_min_x"); return
	ui.bark("Kilnwarden", "YOU ARE STILL SOFT CLAY.")
	await t._wait(3)
	var bx: Control = ui._bark_box
	var hp_r: Rect2 = ui.hp_lbl.get_global_rect()
	var br: Rect2 = bx.get_global_rect() if bx else Rect2()
	var nm_px := 0
	if bx:
		for l in bx.find_children("*", "Label", true, false):
			if String(l.text) == "KILNWARDEN": nm_px = l.get_theme_font_size("font_size")
	var bn_px := 0
	if ui.boss_box and ui.boss_box.get_child_count() > 0 and ui.boss_box.get_child(0) is Label:
		bn_px = ui.boss_box.get_child(0).get_theme_font_size("font_size")
	t._ok(bx != null and br.position.x >= hp_r.end.x + 16.0, "A4.1: bark box starts at x %d, HP number ends at x %d (gap %d >= 16)" % [br.position.x, hp_r.end.x, br.position.x - hp_r.end.x])
	t._ok(nm_px >= 32 and bn_px >= 32, "A4.2: boss name %d px, bark name %d px (>= 32)" % [bn_px, nm_px])
	if bx: bx.queue_free()
	ui._bark_box = null
	await t._wait(2)
	# A4.3: a stand-in boss (group "boss", a 4 m box) next to the north edge of the frame: the boss bar fades to 40 %
	if not ui.has_method("boss_head_box"): return
	var cam: Camera3D = t.get_viewport().get_camera_3d()
	var fake := Node3D.new(); fake.name = "FakeBossA43"
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(2, 4, 2); mi.mesh = bm; mi.position = Vector3(0, 2, 0)
	fake.add_child(mi)
	run.add_child(fake)
	fake.add_to_group("boss")
	var bb_vis: bool = ui.boss_box.visible
	ui.boss_box.visible = true
	await t._wait(1)
	var br2: Rect2 = ui.boss_box.get_global_rect()
	# walk the stand-in north along the camera's floor direction until its head box meets the bar (or 60 m)
	var fwd: Vector3 = -cam.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	var base: Vector3 = _cam_target(cam); base.y = 0
	var under := false
	var right: Vector3 = _cam_right(cam)
	var sx: float = (cam.unproject_position(base + right) - cam.unproject_position(base)).x
	var off_x: float = (br2.get_center().x - cam.unproject_position(base).x) / maxf(1.0, sx)
	for i in 120:
		fake.global_position = base + right * off_x + fwd * (0.5 * i)
		var hb: Rect2 = ui.boss_head_box(cam)
		if hb.size != Vector2.ZERO and hb.intersects(br2): under = true; break
	await t._wait(8)
	var a_under: float = ui.boss_bar_alpha
	fake.global_position = base
	await t._wait(8)
	var a_clear: float = ui.boss_bar_alpha
	t._ok(under and a_under <= 0.41 and a_clear >= 0.99, "A4.3: boss head box under the boss bar -> bar alpha %.2f (<= 0.40); head clear of it -> %.2f" % [a_under, a_clear])
	fake.remove_from_group("boss"); fake.queue_free()
	ui.boss_box.visible = bb_vis
	ui.boss_box.modulate.a = 1.0
	await t._wait(2)

# ---------------- Round 6 A3 part 1: reward voices ----------------
## The Audio API is always checked (spy: Audio.played_count / Audio._last_names). The run.gd hook-up is MAIN's
## (spec M3): each "run.gd calls ..." line prints SKIP (never FAIL) while that call is missing on this branch.
static func _fn_body(src: String, fn: String) -> String:
	var i := src.find("func " + fn + "(")
	if i < 0: return ""
	var j := src.find("\nfunc ", i + 5)
	return src.substr(i, (j - i) if j > i else 4000)

static func _reward_checks(t, run) -> void:
	for n in ["door", "choose", "boon", "buy"]:
		t._ok(Audio.sfx.has(n), "A3: reward voice %s.ogg loaded" % n)
	for q in Audio._players3d: q.stop()
	for q in Audio._players: q.stop()
	# the foes stand still meanwhile (no AI frames, no random rolls, nobody walks into the hero)
	var frozen := []
	for e in t.get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.process_mode != Node.PROCESS_MODE_DISABLED:
			frozen.append([e, e.process_mode]); e.process_mode = Node.PROCESS_MODE_DISABLED
	var cam: Camera3D = t.get_viewport().get_camera_3d()
	var at: Vector3 = _cam_target(cam) if cam else Vector3.ZERO
	# lit doors: one chime each, 90 ms apart, pitch 1.0 / 1.12 / 1.26
	var c0 := int(Audio.played_count.get("door", 0))
	Audio._t += 0.1
	var pitches := []
	for i in 3: Audio.reward_door(i, at + Vector3(-3.0 + 3.0 * i, 0, -4))
	for f in 14:
		await t._wait(1)
		for q in Audio._players3d:
			if q.playing and String(Audio._voice_name.get(q, "")) == "door":
				var pr := snappedf(q.pitch_scale, 0.001)
				if not (pr in pitches): pitches.append(pr)
	pitches.sort()
	var n_door := int(Audio.played_count.get("door", 0)) - c0
	var rise: bool = pitches.size() == 3 and pitches[1] / pitches[0] > 1.05 and pitches[2] / pitches[1] > 1.05
	t._ok(n_door == 3 and rise, "A3: lit doors play `door` once each: %d chimes for 3 doors, pitches %s rising" % [n_door, pitches])
	var src := FileAccess.get_file_as_string("res://scripts/run.gd")
	if _fn_body(src, "_light_doors").find("Audio.reward_door(") >= 0: t._ok(true, "A3: run.gd _light_doors calls Audio.reward_door")
	else: print("  SKIP A3 run.gd _light_doors -> Audio.reward_door: MAIN's call (spec M3) not on this branch")
	# choose
	c0 = int(Audio.played_count.get("choose", 0))
	Audio._t += 0.1
	Audio.reward_choose()
	t._ok(int(Audio.played_count.get("choose", 0)) - c0 == 1 and Audio._last_names.back() == "choose", "A3: choose_door plays `choose` (API: played %d)" % (int(Audio.played_count.get("choose", 0)) - c0))
	if _fn_body(src, "choose_door").find("Audio.reward_choose(") >= 0: t._ok(true, "A3: run.gd choose_door calls Audio.reward_choose")
	else: print("  SKIP A3 run.gd choose_door -> Audio.reward_choose: MAIN's call (spec M3) not on this branch")
	# boon: epic is pitched x1.12 and the music dips 4 dB for 0.9 s
	c0 = int(Audio.played_count.get("boon", 0))
	Audio._t += 0.1
	Audio.reward_boon("epic")
	var bp := 0.0
	for q in Audio._players:
		if q.playing and String(Audio._voice_name.get(q, "")) == "boon": bp = q.pitch_scale
	await t._wait(18)
	var dk_mid: float = Audio.duck_db()
	await t._wait(48)
	var dk_end: float = Audio.duck_db()
	var n_boon := int(Audio.played_count.get("boon", 0)) - c0
	t._ok(n_boon == 1 and bp >= 1.12 * 0.95 and dk_mid <= -3.5 and dk_end > -0.5,
		"A3: _receive plays `boon` and ducks music: played %d at pitch %.2f (epic x1.12), music %.1f dB at 0.3 s, %.1f dB at 1.1 s" % [n_boon, bp, dk_mid, dk_end])
	if _fn_body(src, "_receive").find("Audio.reward_boon(") >= 0: t._ok(true, "A3: run.gd _receive calls Audio.reward_boon")
	else: print("  SKIP A3 run.gd _receive -> Audio.reward_boon: MAIN's call (spec M3) not on this branch")
	# buy
	c0 = int(Audio.played_count.get("buy", 0))
	Audio._t += 0.1
	Audio.reward_buy()
	t._ok(int(Audio.played_count.get("buy", 0)) - c0 == 1, "A3: purchase plays `buy` (API: played %d)" % (int(Audio.played_count.get("buy", 0)) - c0))
	if _fn_body(src, "shop_buy").find("Audio.reward_buy(") >= 0: t._ok(true, "A3: run.gd shop_buy calls Audio.reward_buy")
	else: print("  SKIP A3 run.gd shop_buy -> Audio.reward_buy: MAIN's call (spec M3) not on this branch")
	for q in Audio._players3d: q.stop()
	for q in Audio._players: q.stop()
	for fe in frozen:
		if is_instance_valid(fe[0]): fe[0].process_mode = fe[1]

# ---------------- A1.2 swing crescent ----------------
static func _swing_check(t, run) -> void:
	var p = run.player
	var cam: Camera3D = t.get_viewport().get_camera_3d()
	if cam == null or not p.has_method("swing_tris"):
		t._ok(false, "A1.2: no camera / swing_tris()"); return
	var k := _k(t)
	var worst := 1.0; var worst_dir := "0 deg"; var band_px := 0.0
	var face0: Vector3 = p.face
	for i in 8:
		var a := deg_to_rad(45.0 * i)
		p.face = Vector3(sin(a), 0, cos(a))
		p._swing_fx(1.9, 120.0)
		var box: Rect2 = t._joint_rect(cam, p)
		var tris := []
		for tr in p.swing_tris():
			tris.append([cam.unproject_position(tr[0]), cam.unproject_position(tr[1]), cam.unproject_position(tr[2])])
		var cover := 0; var tot := 0
		for gy in 24:
			for gx in 12:
				var pt := box.position + Vector2((gx + 0.5) / 12.0 * box.size.x, (gy + 0.5) / 24.0 * box.size.y)
				tot += 1
				for tr in tris:
					if _tri_has(pt, tr[0], tr[1], tr[2]): cover += 1; break
		var vis := 1.0 - float(cover) / maxf(1.0, float(tot))
		if vis < worst: worst = vis; worst_dir = "%d deg" % int(45 * i)
		# widest band on screen: middle of the crescent, outer vs inner vertex
		var a2: Array = p._swing.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var mid := (a2.size() / 2) & ~1
		var xf: Transform3D = p._swing.global_transform
		band_px = maxf(band_px, cam.unproject_position(xf * a2[mid]).distance_to(cam.unproject_position(xf * a2[mid + 1])) * k)
	p.face = face0
	t._ok(worst >= 0.80 and band_px <= 20.0, "A1.2 swing: hero box >= 80 %% visible in all 8 facings (worst %d %% at %s), crescent band %.1f px (<= 20), %.2f s" % [int(worst * 100.0), worst_dir, band_px, Player.SWING_HOLD + Player.SWING_FADE])
	# pixel check where frames can be read (xvfb shot runs): bright pixels the crescent adds inside the hero box
	if t._cap_ok:
		p.face = Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(-45.0))   # facing up the screen: the crescent passes the head
		p._swing.visible = false
		await t._wait(2); t._draw_now()
		var img0: Image = t.get_viewport().get_texture().get_image()
		p._swing_fx(1.9, 120.0)
		await t._wait(1); t._draw_now()
		var img1: Image = t.get_viewport().get_texture().get_image()
		var box: Rect2 = t._joint_rect(cam, p)
		var added := 0; var area := 0
		for y in range(int(box.position.y), int(box.end.y)):
			for x in range(int(box.position.x), int(box.end.x)):
				if x < 0 or y < 0 or x >= img1.get_width() or y >= img1.get_height(): continue
				area += 1
				var c1 := img1.get_pixel(x, y); var c0 := img0.get_pixel(x, y)
				if c1.get_luminance() > 200.0 / 255.0 and c0.get_luminance() <= 200.0 / 255.0: added += 1
		var vis := 1.0 - float(added) / maxf(1.0, float(area))
		t._ok(vis >= 0.80, "A1.2 swing (pixels): %d %% of the hero box not covered by bright crescent pixels (>= 80)" % int(vis * 100.0))
		await t._shot("02d_swing")
		p.face = face0
	await t._wait(10)

# ---------------- A1.1 damage numbers ----------------
static func _num_box(t, cam: Camera3D, d) -> Rect2:
	var k := _k(t)
	var c: Vector2 = cam.unproject_position(d.global_position) * k
	var h: float = float(d.glyph_px)
	var w: float = h * 0.62 * maxf(1.0, float(String(d.label.text).length()))
	return Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)

## a damage number made by hand (no show_num, so no global randf): label + target, at world position pos
static func _test_number(target, pos: Vector3, txt: String):
	var dn = load("res://scripts/damage_number.gd").new()
	target.get_parent().add_child(dn)
	var l := Label3D.new()
	l.text = txt; l.font_size = 60; l.pixel_size = 0.012
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	dn.add_child(l)
	dn.label = l
	dn.target = target
	dn.glyph_px = 35.0
	dn.anchor = pos
	dn.global_position = pos
	return dn

static func _numbers_check(t, run) -> void:
	var p = run.player
	var cam: Camera3D = t.get_viewport().get_camera_3d()
	var a = _nearest(t, p.global_position)
	if cam == null or a == null:
		t._ok(false, "A1.1: no camera / enemy"); return
	for d in t.get_tree().get_nodes_in_group("damage_number"): d.queue_free()
	await t._wait(2)
	var bar_h: Dictionary = t.main.ui._BAR_H if t.main.ui.get("_BAR_H") != null else {}
	p.test_mode = true
	var k := _k(t)
	var hits := 0
	var samples := 0; var pairs := 0; var own_bar := 0; var other_bar := 0; var bar_over := 0; var max_live := 0
	var hud = t.main.ui
	var last_hp := float(a.hp)
	var f := 0
	while f < 900 and (hits < 10 or t.get_tree().get_nodes_in_group("damage_number").size() > 0):
		f += 1
		if not is_instance_valid(p) or not is_instance_valid(a): break
		p.invuln = 1.0
		if hits < 10:
			var to: Vector3 = a.global_position - p.global_position; to.y = 0
			p.move_dir = Vector3.ZERO
			p.face = to.normalized() if to.length() > 0.05 else p.face
			if to.length() > 1.5:
				p.velocity = p.face * 6.0; p.move_and_slide()
			elif f % 22 == 0:
				p.press("attack")       # a swing every 0.37 s: the spacing QA saw in real play (0.3-0.5 s)
		await t.get_tree().process_frame
		if float(a.hp) < last_hp - 0.01: hits += 1
		last_hp = float(a.hp)
		# sample: every live number's glyph box (1080p) vs the others and vs every enemy bar on screen
		var boxes := []; var dns := []
		for d in t.get_tree().get_nodes_in_group("damage_number"):
			if is_instance_valid(d) and not d.is_queued_for_deletion() and d.visible and d.label and d.label.modulate.a > 0.05:
				boxes.append(_num_box(t, cam, d)); dns.append(d)
		if boxes.is_empty(): continue
		samples += 1
		max_live = maxi(max_live, boxes.size())
		for i in boxes.size():
			for j in range(i + 1, boxes.size()):
				var ci: Vector2 = boxes[i].get_center(); var cj: Vector2 = boxes[j].get_center()
				if absf(ci.x - cj.x) < 40.0 and absf(ci.y - cj.y) < 30.0: pairs += 1   # QA 4's overlap rule
		# round 6 (spec A2): a number over ITS OWN target's bar is a fail; over another enemy's bar it is allowed,
		# but then that bar must be faded to <= 40 % so the number reads on top (ui.gd enemy_bar_rects)
		for e in t.get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or e.is_in_group("boss") or not bool(e.get("alive")): continue
			if float(e.hp) >= float(e.maxhp) and Status.active_on(e).is_empty(): continue
			var top: Vector3 = e.global_position + Vector3(0, float(bar_h.get(String(e.kind), 1.9)), 0)
			var bp: Vector2 = cam.unproject_position(top) * k
			var br := Rect2(bp.x - 33.0, bp.y - 5.0, 66.0, 10.0)
			for bi in boxes.size():
				if boxes[bi].intersects(br):
					if dns[bi].get("target") == e: own_bar += 1
					else: other_bar += 1
		if hud and hud.has_method("enemy_bar_rects"):
			for b in hud.enemy_bar_rects(cam):
				for d in dns:
					if d.screen_box(cam).intersects((b.rect as Rect2).grow(1.0)) and float(b.alpha) > 0.401: bar_over += 1
	var per10 := 10.0 * float(pairs) / maxf(1.0, float(samples))
	t._ok(hits >= 10 and per10 <= 1.0 and own_bar == 0 and bar_over == 0,
		"A1.1 numbers: %d overlapping pairs in %d samples (%.2f per 10, <= 1), %d frames on its own bar (0), %d on another enemy's bar (allowed), %d with a bar > 40 %% alpha over a number (0), %d hits, up to %d numbers alive" % [pairs, samples, per10, own_bar, other_bar, bar_over, hits, max_live])
	# round 6 (spec A2): the fade itself, forced: a number placed on a damaged enemy's bar -> that bar draws at <= 40 %.
	# The test numbers are built by hand (no show_num): show_num draws one global randf, and an extra draw here would
	# shift every later random roll of the fixed-seed run (rewards, door layout) away from MAIN's baseline.
	if hud and hud.has_method("enemy_bar_rects"):
		for d in t.get_tree().get_nodes_in_group("damage_number"): d.queue_free()
		await t._wait(2)
		a.hp = minf(float(a.hp), float(a.maxhp) - 1.0)
		var top_a: Vector3 = a.global_position + Vector3(0, float(bar_h.get(String(a.kind), 1.9)), 0)
		var dn2 = _test_number(a, top_a, "12")
		dn2.set_process(false)
		await t._wait(1)
		var faded := -1.0; var unfaded := -1.0
		for b in hud.enemy_bar_rects(cam):
			if b.e == a: faded = float(b.alpha)
		dn2.queue_free()
		await t._wait(2)
		for b in hud.enemy_bar_rects(cam):
			if b.e == a: unfaded = float(b.alpha)
		t._ok(faded >= 0.0 and faded <= 0.4 and unfaded >= 0.99,
			"A2: a bar under a live number draws at %.2f alpha (<= 0.40), %.2f once the number is gone (1.0)" % [faded, unfaded])
		# numbers never show over a menu (QA 5 bug 8): open the boon screen, add a number, count visible numbers
		var offers := []
		for b in Data.boons_of("boreas").slice(0, 3): offers.append({"boon": b, "rarity": "common"})
		hud.show_boons(offers, "Boreas")
		await t._wait(2)
		_test_number(a, top_a, "160")
		await t._wait(3)
		var vis_n := 0; var all_n := 0
		for d in t.get_tree().get_nodes_in_group("damage_number"):
			if not is_instance_valid(d) or d.is_queued_for_deletion(): continue
			all_n += 1
			if d.is_visible_in_tree() and d.label and d.label.modulate.a > 0.05: vis_n += 1
		hud.hide_boons()
		await t._wait(2)
		t._ok(all_n >= 1 and vis_n == 0, "A2: 0 numbers visible with the boon screen open (%d visible of %d made under it)" % [vis_n, all_n])
		for d in t.get_tree().get_nodes_in_group("damage_number"): d.queue_free()
		await t._wait(2)
	a.hp = maxf(float(a.hp), float(a.maxhp) * 0.9)
	# spawn clear of the bar: a fresh number's bottom edge vs the bar top
	for d in t.get_tree().get_nodes_in_group("damage_number"): d.queue_free()
	await t._wait(2)
	a.take_hit(10.0, Vector3.ZERO, false, false, null)
	var dn = a._dn_burst[a._dn_burst.size() - 1] if a._dn_burst.size() > 1 else null
	if dn != null and is_instance_valid(dn):
		var nb := _num_box(t, cam, dn)
		var bp2: Vector2 = cam.unproject_position(a.global_position + Vector3(0, float(bar_h.get(String(a.kind), 1.9)), 0)) * k
		var gap := (bp2.y - 5.0) - nb.end.y
		t._ok(gap >= 8.0, "A1.1 numbers: a new number starts %d px above the enemy bar (>= 8)" % int(round(gap)))
	await t._wait(50)

# ---------------- round 6 A1.1 / A1.2: status icons + first-time strip (sean msg 38302) ----------------
static func _clear_status(e) -> void:
	e.rime = 0; e.frozen = false; e.scorch_t = 0.0; e.rooted_t = 0.0; e.umbra = false; e.blind_t = 0.0
	e.slow_t = 0.0

static func _bar_of(hud, cam, e):
	for b in hud.enemy_bar_rects(cam):
		if b.e == e: return b
	return null

static func _status_checks(t, run) -> void:
	var hud = t.main.ui
	var cam: Camera3D = t.get_viewport().get_camera_3d()
	var p = run.player
	if hud == null or cam == null or not hud.has_method("status_icon_layout"):
		t._ok(false, "A1.1 status: no HUD / camera / status_icon_layout"); return
	var foes := []
	for e in t.get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not e.is_in_group("boss") and bool(e.get("alive")) and e.get("rime") != null: foes.append(e)
	if foes.size() < 1:
		t._ok(false, "A1.1 status: no enemy"); return
	foes.sort_custom(func(x, y): return x.global_position.distance_to(p.global_position) < y.global_position.distance_to(p.global_position))
	var saved := []
	for e in foes: saved.append([e, e.global_position, float(e.hp), e.process_mode])
	var seen0 = run.get_meta("status_seen", {}).duplicate() if run.has_meta("status_seen") else {}
	for d in t.get_tree().get_nodes_in_group("damage_number"): d.queue_free()
	# hold the foes still in a row in front of the hero (their AI would walk them out of frame)
	var fwd := Vector3(0, 0, -1)
	var right := Vector3(1, 0, 0)
	var slots := [p.global_position + fwd * 2.6 - right * 3.4, p.global_position + fwd * 3.2, p.global_position + fwd * 2.6 + right * 3.4]
	for i in foes.size():
		_clear_status(foes[i])
		if i < 3:
			foes[i].global_position = slots[i]
			foes[i].process_mode = Node.PROCESS_MODE_DISABLED
		foes[i].hp = float(foes[i].maxhp)
	run.set_meta("status_seen", {})
	hud._hint_queue.clear()
	if hud._hint_box and is_instance_valid(hud._hint_box): hud._hint_box.queue_free()
	hud._hint_box = null
	var n_log0: int = hud.hint_log.size()
	await t._wait(2)
	var a = foes[0]
	# (1) Rime 3 on a full-HP lunger: bar + Rime icon with "3" within 2 frames
	a.process_mode = Node.PROCESS_MODE_INHERIT
	a.apply_status("boreas", 3)
	await t._wait(2)
	var b = _bar_of(hud, cam, a)
	var rime_ic = null
	if b != null:
		for ic in b.icons:
			if ic.id == "rime": rime_ic = ic
	t._ok(b != null and rime_ic != null and String(rime_ic.count) == "3",
		"A1.1 status: Rime 3 on a full-HP %s -> bar %s, Rime icon with '%s' within 2 frames" % [a.kind, "drawn" if b != null else "MISSING", rime_ic.count if rime_ic != null else "-"])
	# (2) first-time strip: once per run, inside the screen, clear of the HUD roles
	await t._wait(2)
	var hl: Dictionary = hud.hint_layout()
	var vr: Rect2 = t.get_viewport().get_visible_rect()
	var role_hit := []
	if not hl.is_empty():
		for pair in [["room label", hud.room_lbl], ["hp bar", hud.hp_bar], ["hp number", hud.hp_lbl], ["plea bar", hud.plea_bar],
				["currency", hud.curr_lbl], ["boon column", hud.boon_col], ["prompt", hud.prompt_lbl], ["boss box", hud.boss_box]]:
			var c = pair[1]
			if c != null and is_instance_valid(c) and c.is_visible_in_tree() and (c as Control).get_global_rect().intersects(hl.box):
				role_hit.append(pair[0])
	var caps: float = float(hud.HINT_PX) * 0.69
	t._ok(not hl.is_empty() and String(hl.id) == "rime" and vr.encloses(hl.box) and role_hit.is_empty() and caps >= 20.0,
		"A1.2 strip: first Rime hit shows the Rime strip (%s) at %s, inside the screen, text caps %.1f px (>= 20), overlaps HUD roles %s" % [
			String(hl.get("id", "none")), str((hl.get("box", Rect2()) as Rect2).position.round()) + " " + str((hl.get("box", Rect2()) as Rect2).size.round()), caps, role_hit])
	var n_rime := 0
	for h in hud.hint_log.slice(n_log0): if h.id == "rime": n_rime += 1
	if foes.size() >= 2:
		foes[1].process_mode = Node.PROCESS_MODE_INHERIT
		foes[1].apply_status("boreas", 1)
		await t._wait(3)
		var n_rime2 := 0
		for h in hud.hint_log.slice(n_log0): if h.id == "rime": n_rime2 += 1
		t._ok(n_rime == 1 and n_rime2 == 1 and hud._hint_queue.count("rime") == 0,
			"A1.2 strip: second Rime hit shows nothing (Rime strips this run: %d, then %d)" % [n_rime, n_rime2])
		_clear_status(foes[1])
	# (3) four statuses on one foe: 4 icons in one row, none overlapping, none on the bar, disc >= 24 px;
	#     a live damage number of that foe sits above the row
	var big = foes[1] if foes.size() >= 2 else a
	for e in foes: if String(e.kind) in ["brute", "elite"]: big = e
	_clear_status(big)
	big.process_mode = Node.PROCESS_MODE_INHERIT
	big.apply_status("boreas", 2)
	big.apply_status("hephaestus", 1)
	big.rooted_t = 0.6; big.rooted_max = 0.6          # Bloom without its randf roll (keeps the fixed-seed run aligned)
	big.apply_status("nyx", 1)
	big.process_mode = Node.PROCESS_MODE_DISABLED     # hold the timers still for the measurement
	var bar_top: Vector3 = big.global_position + Vector3(0, float(big.NUM_BAR_H.get(String(big.kind), 1.9)), 0)
	var dn = _test_number(big, bar_top + Vector3(0, (16.0 + 17.5) / 60.0, 0), "24")
	await t._wait(3)
	var bb = _bar_of(hud, cam, big)
	var ok4: bool = bb != null and bb.icons.size() == 4
	var worst_gap := 1e9; var on_bar := 0; var on_num := 0; var min_d := 1e9
	var ids := []
	if bb != null:
		var nb: Rect2 = dn.screen_box(cam) if is_instance_valid(dn) else Rect2()
		for i in bb.icons.size():
			var ri: Rect2 = bb.icons[i].disc
			ids.append(bb.icons[i].id)
			min_d = minf(min_d, ri.size.x)
			if ri.intersects((bb.rect as Rect2).grow(1.0)): on_bar += 1
			if nb.size.x > 0.0 and ri.intersects(nb): on_num += 1
			if bb.icons[i].count_rect.size.x > 0.0 and nb.size.x > 0.0 and (bb.icons[i].count_rect as Rect2).intersects(nb): on_num += 1
			for j in range(i + 1, bb.icons.size()):
				var rj: Rect2 = bb.icons[j].disc
				worst_gap = minf(worst_gap, rj.position.x - (ri.end.x + (bb.icons[i].count_rect.size.x + 3.0 if bb.icons[i].count_rect.size.x > 0.0 else 0.0)))
	t._ok(ok4 and worst_gap >= 0.0 and on_bar == 0 and on_num == 0 and min_d >= 24.0 and ids == ["rime", "scorch", "bloom", "umbra"],
		"A1.1 status: 4 statuses on one %s -> icons %s in one row, smallest gap %d px (>= 0), %d on the bar (0), %d on its live number (0), disc %d px (>= 24)" % [
			big.kind, ids, int(worst_gap) if worst_gap < 1e8 else -1, on_bar, on_num, int(min_d) if min_d < 1e8 else 0])
	# digits: Fira Sans Bold 30 px -> caps 0.69 em
	var dcaps: float = float(hud.ICON_COUNT_PX) * 0.69
	t._ok(dcaps >= 20.0, "A1.1 status: Rime stack digits %d px Fira Sans Bold -> caps %.1f px (>= 20), white with a %d px black outline" % [hud.ICON_COUNT_PX, dcaps, int(hud.ICON_COUNT_OUTLINE / 2)])
	# (4) the 02f_status picture: lunger Rime 3 + Scorch, the big one Bloom + Umbra, one frozen lunger, strip up
	if is_instance_valid(dn): dn.queue_free()
	_clear_status(big)
	big.rooted_t = 0.6; big.rooted_max = 0.6
	big.apply_status("nyx", 1)
	a.apply_status("hephaestus", 1)
	a.process_mode = Node.PROCESS_MODE_DISABLED
	var fz = null
	for e in foes:
		if e != a and e != big: fz = e; break
	if fz != null:
		fz.process_mode = Node.PROCESS_MODE_INHERIT
		fz.apply_status("boreas", int(fz.rime_cap))
		fz.process_mode = Node.PROCESS_MODE_DISABLED
	if not hud.hint_layout().is_empty() or not hud._hint_queue.is_empty():
		pass
	else:
		run.set_meta("status_seen", {}); hud.status_landed("rime")
	await t._wait(4)
	var bf = _bar_of(hud, cam, fz) if fz != null else null
	var fz_ok: bool = bf != null and bf.icons.size() >= 1 and bool(bf.icons[0].frozen)
	t._ok(fz == null or fz_ok, "A1.1 status: frozen %s -> filled pulsing Rime disc (%s)" % [fz.kind if fz != null else "-", fz_ok])
	await t._shot("02f_status")
	# (5) icons go within 0.2 s of a status ending
	big.process_mode = Node.PROCESS_MODE_INHERIT
	big.rooted_t = 0.05
	await t._wait(3 + 12)
	var bg = _bar_of(hud, cam, big)
	var bloom_left := false
	if bg != null:
		for ic in bg.icons: if ic.id == "bloom": bloom_left = true
	t._ok(not bloom_left, "A1.1 status: the Bloom icon is gone 0.2 s after the root ends (%s)" % ("still there" if bloom_left else "gone"))
	# put everything back for MAIN's route
	for sv in saved:
		var e = sv[0]
		if not is_instance_valid(e): continue
		_clear_status(e)
		e.global_position = sv[1]; e.hp = sv[2]; e.process_mode = sv[3]
	run.set_meta("status_seen", seen0)
	hud._hint_queue.clear()
	if hud._hint_box and is_instance_valid(hud._hint_box): hud._hint_box.queue_free()
	hud._hint_box = null
	for d in t.get_tree().get_nodes_in_group("damage_number"): d.queue_free()
	await t._wait(2)

# ---------------- A2.2 footsteps ----------------
static func _steps_check(t, run) -> void:
	var p = run.player
	if not ("steps_played" in p):
		t._ok(false, "A2.2: player has no footsteps"); return
	p.test_mode = true
	# walk with real keys (W / A / S / D held as key events) until 8 m of path are covered; pick the freest direction
	var best_key := KEY_W; var best_d := -1.0
	var start: Vector3 = p.global_position
	for kc in [KEY_W, KEY_S, KEY_A, KEY_D]:
		p.global_position = start
		var s0: Vector3 = p.global_position
		t._key(kc, true); await t._wait(12); t._key(kc, false); await t._wait(2)
		var dd: Vector3 = p.global_position - s0; dd.y = 0
		if dd.length() > best_d: best_d = dd.length(); best_key = kc
	p.global_position = start
	await t._wait(3)
	var n0: int = p.steps_played
	var path := 0.0
	var last: Vector3 = p.global_position
	t._key(best_key, true)
	for f in 240:
		await t.get_tree().physics_frame
		var dv: Vector3 = p.global_position - last; dv.y = 0
		path += dv.length(); last = p.global_position
		if path >= 8.0: break
	t._key(best_key, false)
	await t._wait(3)
	var walk_steps: int = p.steps_played - n0
	# dash: count steps on the frames where the hero is dashing
	t._key(best_key, true)
	await t._wait(6)
	var dash_steps := 0
	var dash_frames := 0
	p.press("dash")
	for f in 20:
		var s_before: int = p.steps_played
		await t.get_tree().physics_frame
		if p.dashing:
			dash_frames += 1
			dash_steps += p.steps_played - s_before
	t._key(best_key, false)
	await t._wait(3)
	t._ok(path >= 7.9 and walk_steps >= 7 and walk_steps <= 10 and dash_frames > 0 and dash_steps == 0,
		"A2.2 footsteps: %.1f m walk -> %d steps (7-10), %d during a %d-frame dash (0)" % [path, walk_steps, dash_steps, dash_frames])

# ---------------- A2.3 run-over / ending cues (calls are MAIN's, spec M2.5) ----------------
static func _run_end_checks(t, run) -> void:
	var src := FileAccess.get_file_as_string("res://scripts/run.gd")
	var death_i := src.find("func on_player_death")
	var death_body := src.substr(death_i, 900) if death_i >= 0 else ""
	var has_stop := death_body.find('Audio.music("")') >= 0
	var end_i := src.find("ui.show_ending")
	var has_hub := end_i > 0 and src.substr(maxi(0, end_i - 600), 600).find('Audio.music("hub")') >= 0
	# audio.gd side, always checked: music("") fades the playing cue out (0.6 s) and leaves nothing playing
	var cue0: String = Audio.cur_music
	if cue0 == "": Audio.music("run"); await t._wait(40)
	Audio.music("")
	await t._wait(45)
	var silent: bool = not Audio._music.playing and not Audio._music_old.playing
	t._ok(silent, "A2.3: Audio.music(\"\") fades the cue out within 0.75 s (music playing after: %s)" % (not silent))
	Audio.music(cue0 if cue0 != "" else "run")
	await t._wait(10)
	if has_stop: t._ok(true, "A2.3: run over -> music stops (run.gd on_player_death calls Audio.music(\"\"))")
	else: print("  SKIP A2.3 run over -> music stops: MAIN's call (spec M2.5) not in run.gd on this branch")
	if has_hub: t._ok(true, "A2.3: ending -> hub cue (run.gd calls Audio.music(\"hub\") before ui.show_ending)")
	else: print("  SKIP A2.3 ending -> hub cue: MAIN's call (spec M2.5) not in run.gd on this branch")
	# limiter ceiling (true peak target <= -1.0 dBTP comes from the capture, see side_a.md)
	var ceil := 0.0
	for i in AudioServer.get_bus_effect_count(0):
		var fx = AudioServer.get_bus_effect(0, i)
		if fx is AudioEffectHardLimiter: ceil = fx.ceiling_db
	t._ok(ceil <= -1.5, "A2.3: Master limiter ceiling %.1f dB (<= -1.5)" % ceil)


## A1.3 lobber glow survives a hit flash; A1.4 the boss slam fill alpha (pixel dE / share lines come from figcheck on
## the rendered shots, see side_a.md).
static func _tint_checks(t, run) -> void:
	var lob = null
	for e in t.get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("kind") == "lobber" and e.get("model") != null:
			lob = e; break
	if lob == null:
		print("  SKIP A1.3 lobber glow: no lobber in this room")
	else:
		var before := _glow_share(lob)
		lob._flash(Color(1, 1, 1), 0.1)
		await t._wait(12)
		var after := _glow_share(lob)
		t._ok(before >= 0.99 and after >= 0.99, "A1.3 lobber: shaded parts with the warm self-glow %d %% before / %d %% after a hit flash (100)" % [int(before * 100.0), int(after * 100.0)])
	var ks = load("res://scripts/kilnwarden.gd").get_script_constant_map()
	var fa := float(ks.get("TELE_FILL_A", 1.0))
	var m: ShaderMaterial = FX.tele_mat(Color(0.85, 0.10, 0.22), 2, Vector2(3, 3), 0.14, fa)
	t._ok(fa <= 0.35 and float(m.get_shader_parameter("fill_a")) <= 0.35 and float(m.get_shader_parameter("rim_w")) >= 0.14 and m.shader.code.find("a = 1.0; }") >= 0,
		"A1.4 boss slam: fill alpha %.2f (<= 0.35), rim %.2f m at alpha 1.0 (>= 0.14)" % [fa, float(m.get_shader_parameter("rim_w"))])

static func _glow_share(e) -> float:
	var n := 0; var g := 0
	for mi in Clay.meshes(e.model):
		var m = mi.material_override
		if m is StandardMaterial3D and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			n += 1
			if m.emission_enabled and m.emission_energy_multiplier > 0.3 and m.emission.r > m.emission.b: g += 1
	return float(g) / float(maxi(n, 1))
