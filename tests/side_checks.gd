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
	await _swing_check(t, run)
	await _numbers_check(t, run)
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
	var samples := 0; var pairs := 0; var on_bar := 0; var max_live := 0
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
		var boxes := []
		for d in t.get_tree().get_nodes_in_group("damage_number"):
			if is_instance_valid(d) and not d.is_queued_for_deletion() and d.label and d.label.modulate.a > 0.05:
				boxes.append(_num_box(t, cam, d))
		if boxes.is_empty(): continue
		samples += 1
		max_live = maxi(max_live, boxes.size())
		for i in boxes.size():
			for j in range(i + 1, boxes.size()):
				var ci: Vector2 = boxes[i].get_center(); var cj: Vector2 = boxes[j].get_center()
				if absf(ci.x - cj.x) < 40.0 and absf(ci.y - cj.y) < 30.0: pairs += 1   # QA 4's overlap rule
		for e in t.get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or e.is_in_group("boss") or not bool(e.get("alive")): continue
			if float(e.hp) >= float(e.maxhp): continue
			var top: Vector3 = e.global_position + Vector3(0, float(bar_h.get(String(e.kind), 1.9)), 0)
			var bp: Vector2 = cam.unproject_position(top) * k
			var br := Rect2(bp.x - 33.0, bp.y - 5.0, 66.0, 10.0)
			for b in boxes:
				if b.intersects(br): on_bar += 1
	var per10 := 10.0 * float(pairs) / maxf(1.0, float(samples))
	t._ok(hits >= 10 and per10 <= 1.0 and on_bar == 0,
		"A1.1 numbers: %d overlapping pairs in %d samples (%.2f per 10, <= 1), %d number-on-bar frames (0), %d hits, up to %d numbers alive" % [pairs, samples, per10, on_bar, hits, max_live])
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
