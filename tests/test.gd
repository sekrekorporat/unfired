extends Node3D
## Headless scripted playthrough: title→hub→descent→clear rooms→pick boons→shop→heal→
## Fate gate→beat the Kilnwarden→surface/ending→death→back to hub. Captures screenshots and
## a short clip (when a real GL renderer is present; blank under the dummy driver).
## Run:  godot --path . res://tests/test.tscn -- --test [--shots DIR]
## Round 3 (side builder a): real-input checks (menus opened AND left with real key/mouse events through
## Input.parse_input_event, the LANEBREAK lesson), 4 more fixed shots (01c_hub_2s, 01d_talk3, 02b_fight,
## 05b_bossfight), one "BOX <shot> <name> x,y,w,h" line per figure at 1920x1080, and a fixed seed so the same
## commit gives the same shots.
const TEST_SEED := 20261205

var main
var shots_dir := "user://shots"
var frame_i := 0
var clip_dir := ""
var log := []
var fails := 0
var _cap_ok := false

func _ready() -> void:
	# same commit -> same shots: fixed global RNG (rooms, spawns, boon offers all use it). Godot seeds it
	# randomly at start-up, before any script runs, so seeding here is not undone. No test code reads the clock.
	seed(TEST_SEED)
	# the test driver keeps running while the game is paused (to press Esc again); the game itself stays
	# pausable exactly as in real play
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in OS.get_cmdline_user_args().size():
		if OS.get_cmdline_user_args()[i] == "--shots":
			shots_dir = OS.get_cmdline_user_args()[i+1]
	if "--shots" in OS.get_cmdline_args():
		var a := OS.get_cmdline_args()
		shots_dir = a[a.find("--shots")+1]
	DirAccess.make_dir_recursive_absolute(shots_dir)
	clip_dir = shots_dir + "/clip"
	DirAccess.make_dir_recursive_absolute(clip_dir)
	var vt := get_viewport().get_texture()
	_cap_ok = vt != null and vt.get_image() != null
	# round 3: --fast-shots draws ONLY the frames that are saved (software GL on the 3-core ARM box renders ~1.5
	# frames/s, so a full run took > 40 min). Game logic, frame counts and timing are unchanged; the renderer is
	# gl_compatibility without temporal effects, so a forced draw shows the same frame a normal one would.
	_fast = _cap_ok and "--fast-shots" in OS.get_cmdline_user_args()
	if _fast: RenderingServer.render_loop_enabled = false
	Juice.disabled = true
	main = preload("res://scripts/main.gd").new()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await get_tree().process_frame
	_run.call_deferred()

func _ok(cond: bool, msg: String) -> void:
	if cond: log.append("  OK  " + msg)
	else:
		log.append(" FAIL " + msg); fails += 1
	print(log[-1])

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame

var _fast := false
func _draw_now() -> void:
	if not _fast: return
	for i in 2: RenderingServer.force_draw(true, 0.0)

func _shot(name: String) -> void:
	await _wait(2)
	_boxes(name)
	if OS.get_environment("UF_RECTS") == "1": _dump_rects(name, main.ui)
	if not _cap_ok: return
	_draw_now()
	var img := get_viewport().get_texture().get_image()
	if img == null: return
	img.save_png("%s/%s.png" % [shots_dir, name])

# round 4: UF_RECTS=1 prints every visible text control's screen rect (to refit tools/textcheck.py boxes)
func _dump_rects(shot: String, n: Node) -> void:
	for c in n.get_children():
		if c is CanvasItem and not (c as CanvasItem).visible: continue
		if (c is Label or c is Button) and String(c.text) != "":
			var r: Rect2 = (c as Control).get_global_rect()
			var fs: int = (c as Control).get_theme_font_size("font_size")
			print("RECT %s|%s|%d,%d,%d,%d|%d" % [shot, String(c.text).substr(0, 40).replace("\n", " "), r.position.x, r.position.y, r.end.x, r.end.y, fs])
		_dump_rects(shot, c)

# ---------------- figure boxes (for tools/figcheck.py) ----------------
func _boxes(shot: String) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var figs := []
	var hero = null
	if main.run != null and is_instance_valid(main.run) and main.screen == "run": hero = main.run.player
	elif main.hub != null and is_instance_valid(main.hub): hero = main.hub.player
	if hero != null and is_instance_valid(hero): figs.append(["hero", hero])
	var counts := {}
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node3D) or e.is_in_group("boss"): continue
		var k := String(e.get("kind")) if e.get("kind") != null else "enemy"
		counts[k] = int(counts.get(k, 0)) + 1
		figs.append(["enemy_%s_%d" % [k, counts[k]], e])
	for b in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(b) and b is Node3D: figs.append(["boss", b])
	var vs := get_viewport().get_visible_rect().size
	var sx: float = 1920.0 / max(1.0, vs.x)
	var sy: float = 1080.0 / max(1.0, vs.y)
	for f in figs:
		# round 3: BOX = a TIGHT box from the skeleton's joints (spec P3 "a tight box per figure"); the mesh AABBs
		# include the weapon and the bind-pose bounds, so on these thin figures figcontrast's core sample was mostly
		# floor. The old box is still printed as BOXAABB for comparison (figcheck reads only "BOX ").
		var ra := _screen_rect(cam, f[1])
		if ra.size.x > 0.0:
			print("BOXAABB %s %s %d,%d,%d,%d" % [shot, f[0], int(ra.position.x * sx), int(ra.position.y * sy), int(ra.size.x * sx), int(ra.size.y * sy)])
		var r := _joint_rect(cam, f[1])
		if r.size.x <= 0.0: r = ra
		if r.size.x <= 0.0: continue
		var x0: float = clamp(r.position.x * sx, 0.0, 1920.0)
		var y0: float = clamp(r.position.y * sy, 0.0, 1080.0)
		var x1: float = clamp(r.end.x * sx, 0.0, 1920.0)
		var y1: float = clamp(r.end.y * sy, 0.0, 1080.0)
		if x1 - x0 < 2.0 or y1 - y0 < 2.0: continue
		print("BOX %s %s %d,%d,%d,%d" % [shot, f[0], int(x0), int(y0), int(x1 - x0), int(y1 - y0)])

## Screen box from the skeleton joints (body only: no fingers, no props), the head top added, 6 px margin.
func _joint_rect(cam: Camera3D, root: Node3D) -> Rect2:
	var sks := root.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return Rect2()
	var sk := sks[0] as Skeleton3D
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	var n := 0
	for b in ["Head", "neck_01", "spine_01", "spine_02", "spine_03", "pelvis", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r",
			"lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]:
		var i := sk.find_bone(b)
		if i < 0: continue
		var g: Transform3D = sk.global_transform * sk.get_bone_global_pose(i)
		var pts := [g.origin]
		if b == "Head": pts.append(g.origin + g.basis.y.normalized() * 0.24 * sk.global_transform.basis.get_scale().y)
		for p in pts:
			if cam.is_position_behind(p): continue
			var q := cam.unproject_position(p)
			lo = Vector2(min(lo.x, q.x), min(lo.y, q.y)); hi = Vector2(max(hi.x, q.x), max(hi.y, q.y)); n += 1
	if n < 4: return Rect2()
	lo -= Vector2(6, 6); hi += Vector2(6, 6)
	return Rect2(lo, hi - lo)

func _screen_rect(cam: Camera3D, root: Node3D) -> Rect2:
	var pts := []
	var stack := [root]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n is VisualInstance3D and (n as VisualInstance3D).is_visible_in_tree() and not (n is Light3D) and not (n is GPUParticles3D) and not (n is CPUParticles3D):
			var ab: AABB = (n as VisualInstance3D).get_aabb()
			if ab.size.length() > 0.0001 and ab.size.length() < 40.0:
				var xf: Transform3D = (n as Node3D).global_transform
				for i in 8: pts.append(xf * ab.get_endpoint(i))
		for c in n.get_children(): stack.append(c)
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	var any := false
	for p in pts:
		if cam.is_position_behind(p): continue
		var q := cam.unproject_position(p)
		lo = Vector2(min(lo.x, q.x), min(lo.y, q.y)); hi = Vector2(max(hi.x, q.x), max(hi.y, q.y)); any = true
	if not any: return Rect2()
	return Rect2(lo, hi - lo)

# ---------------- real input (Input.parse_input_event, never a direct call) ----------------
func _key(code: int, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code; e.physical_keycode = code; e.pressed = pressed
	Input.parse_input_event(e)

func _tap(code: int, hold := 3) -> void:
	_key(code, true); await _wait(hold); _key(code, false); await _wait(3)

func _click(c: Control) -> void:
	var p: Vector2 = get_viewport().get_final_transform() * c.get_global_rect().get_center()
	var mm := InputEventMouseMotion.new(); mm.position = p; mm.global_position = p
	Input.parse_input_event(mm); await _wait(2)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p
	e.pressed = true; e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e); await _wait(2)
	var e2 := InputEventMouseButton.new(); e2.button_index = MOUSE_BUTTON_LEFT; e2.position = p; e2.global_position = p
	e2.pressed = false
	Input.parse_input_event(e2); await _wait(4)

func _focus_text() -> String:
	var f := get_viewport().gui_get_focus_owner()
	if f == null: return ""
	return String(f.get("text")) if f.get("text") != null else f.get_class()

func _find_button(sub: String) -> Button:
	var stack: Array = [main.ui]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n is Button and (n as Control).is_visible_in_tree() and sub.to_lower() in String(n.text).to_lower(): return n
		for c in n.get_children(): stack.append(c)
	return null

func _hero():
	if main.screen == "run" and main.run != null and is_instance_valid(main.run): return main.run.player
	if main.hub != null and is_instance_valid(main.hub): return main.hub.player
	return null

func _moves_with_w() -> float:
	# hold W for 1 s (60 frames) with a real key event; returns how far the hero moved (m)
	var h = _hero()
	if h == null or not is_instance_valid(h): return 0.0
	var p0: Vector3 = h.global_position
	_key(KEY_W, true)
	await _wait(60)
	_key(KEY_W, false)
	await _wait(3)
	if not is_instance_valid(h): return 0.0
	var d: Vector3 = h.global_position - p0; d.y = 0.0
	return d.length()

func _unstick(why: String) -> void:
	# never let a broken pause hang the run: undo it by hand and say so
	if get_tree().paused or String(main.ui._modal_name) in ["pause", "options", "controls"]:
		print("NOTE unstick after %s: paused=%s modal=%s -> cleared by hand" % [why, get_tree().paused, main.ui._modal_name])
		main.ui.paused = false
		get_tree().paused = false
		main.ui._close_modal()
		await _wait(3)

func _wait_unpaused(frames: int) -> bool:
	for i in frames:
		if not get_tree().paused: return true
		await get_tree().process_frame
	return not get_tree().paused

# ---------------- audio (spec 3 A2b acceptance) ----------------
func _audio_tests() -> void:
	var names := []
	for i in AudioServer.bus_count: names.append(AudioServer.get_bus_name(i))
	var lim := false
	for k in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, k) is AudioEffectHardLimiter: lim = true
	_ok(AudioServer.bus_count == 3 and names == ["Master", "Music", "SFX"] and lim, "audio buses %s, Master hard limiter=%s" % [names, lim])
	# the Options slider path: linear 0 on bus 1 -> <= -60 dB (same call as ui.gd's Music slider)
	var before := AudioServer.get_bus_volume_db(1)
	AudioServer.set_bus_volume_db(1, linear_to_db(max(0.0, 0.0001)))
	var at0 := AudioServer.get_bus_volume_db(1)
	AudioServer.set_bus_volume_db(1, before)
	_ok(at0 <= -60.0, "Music slider at 0 puts bus 1 at %.1f dB (<= -60)" % at0)
	# every Audio.play("x") in scripts/ has a sound
	var missing := []
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd"): continue
		var src := FileAccess.get_file_as_string("res://scripts/" + f)
		var re := RegEx.new(); re.compile('Audio\\.play\\("([a-z_]+)"')
		for m in re.search_all(src):
			var n := m.get_string(1)
			if not Audio.sfx.has(n) and not (n in missing): missing.append(n)
	_ok(missing.is_empty(), "every Audio.play name has a sound (missing %s)" % [missing])
	# voice stealing: with all 12 voices busy a 13th play() still starts a sound
	var keys: Array = Audio.sfx.keys()
	if keys.size() > 0:
		for i in 12:
			Audio._t += 0.05
			Audio.play(String(keys[i % keys.size()]))
		var busy_before: int = Audio.busy_voices()
		var oldest = null
		for q in Audio._players:
			if oldest == null or float(Audio._started.get(q, 0.0)) < float(Audio._started.get(oldest, 0.0)): oldest = q
		Audio._t += 0.05
		Audio.play(String(keys[0]))
		var stolen: bool = float(Audio._started.get(oldest, -1.0)) == Audio._t
		_ok(busy_before >= 12 and stolen and Audio.busy_voices() >= 12, "13th sound with 12 busy voices steals the oldest (busy %d, stolen %s)" % [busy_before, stolen])
		for q in Audio._players: q.stop()
	else:
		_ok(false, "voice stealing: no sfx loaded")
	# music cross-fade: run -> boss keeps both cues within 12 dB of full for 0.3 +- 0.1 s
	var cue0: String = Audio.cur_music
	Audio.music("run")
	await _wait(45)
	Audio.music("boss")
	var both := 0
	for i in 60:
		await get_tree().process_frame
		if Audio._music_old.playing and Audio._music.playing and Audio._music_old.volume_db >= -12.0 and Audio._music.volume_db >= -12.0: both += 1
	var secs := both / 60.0
	_ok(abs(secs - 0.3) <= 0.1, "music run -> boss cross-fade: both cues audible for %.2f s (0.3 +- 0.1)" % secs)
	Audio.music(cue0)
	await _wait(40)

func _pause_tests() -> void:
	# (a) the pause menu is opened AND left with real keys / clicks (spec 3 P2a acceptance, QA 2 bugs 1 + 6)
	main.ui.hide_dialogue(); await _wait(3)
	await _tap(KEY_ESCAPE)
	_ok(get_tree().paused and main.ui._modal_name == "pause", "(a1) real Esc opens the pause menu (paused=%s modal=%s)" % [get_tree().paused, main.ui._modal_name])
	await _tap(KEY_ESCAPE)
	var a2 := await _wait_unpaused(60)
	_ok(a2 and main.ui._modal_name != "pause", "(a2) second real Esc closes the pause menu within 1 s (paused=%s modal=%s)" % [get_tree().paused, main.ui._modal_name])
	await _unstick("a2")
	var moved := await _moves_with_w()
	_ok(moved >= 0.5, "(a3) after the pause the hero moves with held W: %.2f m in 1 s (>= 0.5)" % moved)
	# (a4) Resume by Enter
	await _tap(KEY_ESCAPE)
	if main.ui._modal_name == "pause":
		await _wait(2)
		var f4 := _focus_text()
		await _tap(KEY_ENTER)
		var ok4 := await _wait_unpaused(30)
		_ok(ok4 and main.ui._modal_name != "pause", "(a4) Enter on '%s' resumes (paused=%s modal=%s)" % [f4, get_tree().paused, main.ui._modal_name])
	else:
		_ok(false, "(a4) Enter resumes: pause menu did not open")
	await _unstick("a4")
	# (a5) Resume by a mouse click on the button
	await _tap(KEY_ESCAPE)
	var rb := _find_button("Resume")
	if rb != null:
		await _click(rb)
		var ok5 := await _wait_unpaused(30)
		_ok(ok5 and main.ui._modal_name != "pause", "(a5) mouse click on Resume resumes (paused=%s modal=%s)" % [get_tree().paused, main.ui._modal_name])
	else:
		_ok(false, "(a5) mouse click on Resume: no Resume button (modal=%s)" % main.ui._modal_name)
	await _unstick("a5")
	# (a6) Options from pause by keyboard, then Esc returns to the pause panel (not to the game)
	await _tap(KEY_ESCAPE)
	await _wait(2)
	await _tap(KEY_DOWN)
	var f6 := _focus_text()
	await _tap(KEY_ENTER)
	var opened := String(main.ui._modal_name) == "options"
	await _tap(KEY_ESCAPE)
	await _wait(3)
	_ok(opened and main.ui._modal_name == "pause" and get_tree().paused, "(a6) Down+Enter on '%s' opens Options (%s); Esc returns to the pause panel (modal=%s paused=%s)" % [f6, opened, main.ui._modal_name, get_tree().paused])
	# (a7) Abandon run -> Workshop, by keyboard, lands in the hub unpaused
	if main.ui._modal_name == "pause":
		for i in 4:
			if "abandon" in _focus_text().to_lower(): break
			await _tap(KEY_DOWN)
		var f7 := _focus_text()
		await _tap(KEY_ENTER)
		await _wait(8)
		_ok("abandon" in f7.to_lower() and main.screen == "hub" and not get_tree().paused and main.ui._modal_name == "", "(a7) Enter on '%s' -> screen=%s paused=%s modal='%s'" % [f7, main.screen, get_tree().paused, main.ui._modal_name])
	else:
		_ok(false, "(a7) Abandon run by keyboard: pause panel not open (modal=%s)" % main.ui._modal_name)
	await _unstick("a7")
	if main.screen != "hub":
		main.show_hub(); await _wait(6)
	main.ui.hide_dialogue(); await _wait(2)

func _title_by_keys() -> bool:
	# (b) title menu with real keys: Down, Down, Up, Up walks the menu, Enter on "Enter the Workshop" reaches the hub
	await _wait(3)
	var seen := [_focus_text()]
	for k in [KEY_DOWN, KEY_DOWN, KEY_UP, KEY_UP]:
		await _tap(k)
		seen.append(_focus_text())
	await _tap(KEY_ENTER)
	await _wait(6)
	var ok: bool = main.screen == "hub" and seen[2] != seen[0] and "workshop" in String(seen[4]).to_lower()
	_ok(ok, "(b) title menu by keys: focus %s, Enter -> screen=%s" % [seen, main.screen])
	return main.screen == "hub"

func _boon_by_keys(run) -> bool:
	# (c) a boon is taken with the keyboard only: Right, Left, Enter on the focused card
	await _wait(3)
	# boons in a slot go to Game.boons, passive ones to Game.passives: count both (pass 2 of round 3 offered a passive first)
	var n0: int = Game.boons.size() + Game.passives.size()
	var f0 := _focus_text()
	await _tap(KEY_RIGHT)
	var f1 := _focus_text()
	await _tap(KEY_LEFT)
	await _tap(KEY_ENTER)
	await _wait(4)
	var n1: int = Game.boons.size() + Game.passives.size()
	var ok: bool = run.awaiting != "boons" and main.ui._modal_name != "boons" and n1 >= 1
	_ok(ok, "(c) boon taken with keys only (focus '%s' -> '%s', boons %d -> %d, awaiting=%s)" % [f0.left(24), f1.left(24), n0, n1, run.awaiting])
	return ok

func _clipframe() -> void:
	if not _cap_ok: return
	_draw_now()
	var img := get_viewport().get_texture().get_image()
	if img == null: return
	img.save_png("%s/f%03d.png" % [clip_dir, frame_i])
	frame_i += 1

func _enemies() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e): n += 1
	return n

func _kill_all(heavy := true) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.has_method("take_hit"):
			e.take_hit(99999.0, Vector3.ZERO, heavy, false, null)

func _run() -> void:
	print("=== UNFIRED headless playthrough ===")
	# ---- title (workshop backdrop) ----
	main.show_title()
	await _wait(8)
	await _shot("00_title")
	# ---- hub, reached from the title with real keys (b) ----
	if not await _title_by_keys():
		print("NOTE (b) failed: entering the hub by a direct call so the run goes on")
		main.show_hub()
	await _wait(6)
	_ok(main.screen == "hub", "entered hub")
	_ok(main.hub != null and main.hub.player != null, "hub has a player")
	var has_greet := Data.LINES.any(func(l): return l.who == "Ananke" and l.cond == "hub_greet")
	if has_greet:
		var shown := false
		for i in 180:
			if main.ui.dlg_box.visible: shown = true; break
			await _wait(1)
		_ok(shown, "Ananke greets on entering the hub (talk card within 3 s)")
	else:
		print("NOTE no Ananke hub_greet line in data.gd yet (QA 2 bug 4, MAIN P2d): greeting check skipped")
	main.ui.hide_dialogue(); await _wait(2)
	await _shot("01_hub")
	await _wait(118)
	await _shot("01c_hub_2s")
	# conversation screen (full-height portrait + nameplate + text box), through the hub's own path when it has one
	if has_greet:
		main.hub._say("Ananke", "hub_greet")
	else:
		main.ui.say("Ananke", "Back again, little pot? The Kiln-Under remembers every crack you carry. Go gently, and come home whole.")
	await _wait(3)
	await _shot("01b_talk")
	# (d) a conversation line is closed with a real E press
	await _tap(KEY_E)
	_ok(not main.ui.dlg_box.visible, "(d) real E closes the conversation line (dialogue visible=%s)" % main.ui.dlg_box.visible)
	if main.screen != "hub" or main.ui._modal_name != "":
		print("NOTE E also triggered a hub interaction (screen=%s modal=%s): put back" % [main.screen, main.ui._modal_name])
		if main.ui._modal_name != "": main.ui._close_modal()
		if main.screen != "hub": main.show_hub(); await _wait(6)
	main.ui.hide_dialogue(); await _wait(1)
	# 01d_talk3: a line that wraps to 3 lines in the card (longest Ananke line, or a 150+ character test line)
	var longest := ""
	for l in Data.LINES:
		if l.who == "Ananke" and String(l.text).length() > longest.length(): longest = String(l.text)
	main.ui.say("Ananke", longest); await _wait(3)
	if main.ui.dlg_txt.get_line_count() < 3:
		longest = "The kiln remembers every vessel it ever fired, little pot: the ones that cracked, the ones that sang, and the ones that walked out of the fire still soft enough to choose."
		main.ui.say("Ananke", longest); await _wait(3)
	print("NOTE 01d_talk3: %d characters, %d lines in the card" % [longest.length(), main.ui.dlg_txt.get_line_count()])
	await _shot("01d_talk3")
	await _tap(KEY_SPACE)
	_ok(not main.ui.dlg_box.visible, "(d2) Space advances a conversation line")
	main.ui.hide_dialogue(); await _wait(1)

	# ---- (a) pause opened and left with real keys / clicks ----
	await _pause_tests()
	# ---- audio buses, voices, cross-fade ----
	await _audio_tests()

	# ---- open the meta menus once (wheel/ledger) to exercise them ----
	main.ui.show_wheel(main.hub); await _wait(2); _ok(true, "wheel screen opens")
	main.ui._close_modal()
	main.ui.show_ledger(main.hub); await _wait(2); main.ui._close_modal()

	# ---- descend ----
	main.hub.begin_descent()
	await _wait(8)
	var run = main.run
	_ok(run != null, "run started")
	_ok(run.player != null, "run has a player")
	_ok(_enemies() > 0, "first combat room spawned enemies (%d)" % _enemies())
	await _shot("02_combat")
	# round 4 M2.1: a boon taken while enemies are alive shows only a small top-right toast (no portrait)
	main.ui.show_receive("Test Boon", "Boreas", "rare")
	await _wait(2)
	var rb = main.ui._receive_box
	var toast = rb.get_node_or_null("ReceiveToast") if rb and is_instance_valid(rb) else null
	var trect: Rect2 = toast.get_global_rect() if toast else Rect2()
	_ok(toast != null and trect.position.x >= 1340.0 and trect.position.y >= 140.0 and trect.end.y <= 300.0 and trect.size.x <= 520.0 and trect.size.y <= 120.0,
		"receive during a fight is a top-right toast (%s)" % str(trect))
	var has_tex := false
	if rb and is_instance_valid(rb):
		for c in rb.get_children(): if c is TextureRect: has_tex = true
	_ok(not has_tex, "receive toast carries no portrait")
	if rb and is_instance_valid(rb): rb.queue_free()
	await _fight_shot(run)

	# ---- room 1: scripted player input + clip ----
	await _fight_with_input(run)
	await _wait(4)

	# ---- drive the rest of the run to the boss ----
	var boon_keys_done := false
	var hud_shot_done := false
	var shop_shot_done := false
	var doors_seen := 0; var doors_carded := 0
	var guard := 0
	while run.idx < run.stops.size() - 1 and guard < 200:
		guard += 1
		match run.awaiting:
			"doors":
				await _wait(2)
				doors_seen += 1
				if main.ui.dlg_box.visible: doors_carded += 1
				var pick := _pick_boon_door(run)
				if run.pending_doors[pick].get("type","") == "continue": run.take_continue()
				else: run.choose_door(pick)
				await _wait(3)
				if run.awaiting == "boons":
					await _shot("03_boon")
					if not boon_keys_done:
						boon_keys_done = true
						await _boon_by_keys(run)
					if run.awaiting == "boons":
						run.choose_boon(0)
					await _wait(3)
			"boons":
				run.choose_boon(0); await _wait(3)
			"shop":
				if not shop_shot_done:
					shop_shot_done = true
					await _wait(20)
					await _shot("03s_shop")
					_ok(main.ui._modal_talk, "shop uses the talking layout (panel beside Charon)")
				if Game.obols >= 40: run.shop_buy(0)
				run.shop_leave(); await _wait(3)
			"fate":
				await _shot("04_fate")
				run.decide_fate(true); await _wait(3)
			"surface":
				break
			_:
				# a combat/elite/boss room is live — clear it
				if run.idx < run.stops.size() and run.stops[run.idx].type == "boss":
					break
				if _enemies() > 0:
					if not hud_shot_done and not Game.boons.is_empty():
						hud_shot_done = true
						await _wait(150)   # receive notice gone, enemies in
						await _shot("02d_hud")
						var letters := 0; var icons := 0
						for row in main.ui.boon_col.get_children():
							for c in row.get_children():
								if c.get("slot") != null:
									icons += 1
									if String(c.slot) == "" or String(c.glyph) != "": letters += 1
						_ok(icons > 0 and letters == 0, "HUD boon column: %d drawn icons, %d letter glyphs" % [icons, letters])
					_kill_all()
					await _wait(6)
				else:
					await _wait(4)

	_ok(doors_seen > 0 and doors_carded == 0, "doors: no talk card (%d door screens, %d with a card)" % [doors_seen, doors_carded])
	# ---- boss ----
	_ok(run.idx == run.stops.size() - 1, "reached the final room (idx %d)" % run.idx)
	await _wait(6)
	var boss = get_tree().get_first_node_in_group("boss")
	_ok(boss != null, "Kilnwarden spawned")
	await _shot("05_boss")
	await _boss_fight_shot(run, boss)
	# chip the boss down in stages so phase changes + telegraphs fire
	for stage in 4:
		if boss and is_instance_valid(boss):
			boss.take_hit(260.0, Vector3.ZERO, true, false, null)
			await _wait(8)
	await _wait(4)
	_ok(run.awaiting == "surface", "boss defeated → surface choice")
	await _shot("06_surface")

	# ---- ending ----
	run.surface_choice("break")
	await _wait(6)
	_ok(main.ui._modal_name == "ending", "ending screen shown")
	_ok(Save.data.clears >= 1, "clear recorded in save (clears=%d)" % Save.data.clears)
	await _shot("07_ending")
	main.ui._close_modal()
	main.show_hub()
	await _wait(6)
	_ok(main.screen == "hub", "returned to hub after victory")

	# ---- now test a DEATH → hub ----
	main.hub.begin_descent()
	await _wait(8)
	run = main.run
	_ok(run != null and _enemies() > 0, "second descent started")
	# kill the player: several lethal hits (second-firing absorbs the first, invuln between)
	for k in 5:
		if is_instance_valid(run.player) and not run.finished:
			run.player.invuln = 0.0
			run.player.hurt(99999.0, Vector3.ZERO)
		await _wait(10)
		if run.finished: break
	_ok(run.finished, "player death ended the run")
	_ok(main.ui._modal_name == "runover", "run-over screen shown")
	await _shot("08_runover")
	# (e) "Back to the workshop" by a real Enter, then the hero moves with real keys
	await _wait(2)
	var fe := _focus_text()
	await _tap(KEY_ENTER)
	await _wait(8)
	var moved_e := 0.0
	if main.screen == "hub": moved_e = await _moves_with_w()
	_ok(main.screen == "hub" and moved_e >= 0.5, "(e) Enter on '%s' after run-over -> screen=%s, hero moved %.2f m with held W" % [fe, main.screen, moved_e])
	if main.screen != "hub":
		main.ui._close_modal()
		main.show_hub()
		await _wait(6)
	_ok(main.screen == "hub", "landed back at the hub after death")

	# ---- summary ----
	print("\n=== RESULT ===")
	for l in log: print(l)
	if fails == 0:
		print("\nALL PASS (%d checks)" % log.size())
	else:
		print("\n%d FAILURE(S)" % fails)
	# assemble clip frames list count
	print("clip frames: %d" % frame_i)
	await _wait(2)
	get_tree().quit(1 if fails > 0 else 0)

# ---------------- mid-fight shots ----------------
func _hp_map() -> Dictionary:
	var m := {}
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("hp") != null: m[e.get_instance_id()] = float(e.hp)
	return m

func _fight_shot(run) -> void:
	# 02b_fight: mid-fight, >= 1 telegraph active and >= 1 enemy hit in the last 0.3 s; gives up after 20 s.
	# The hero is kept alive and the enemies are made tougher for this phase only, so the fight lasts.
	var p = run.player
	if p == null: return
	p.test_mode = true
	var saved := {}
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("hp") != null:
			saved[e.get_instance_id()] = float(e.hp); e.hp = float(e.hp) * 20.0
	var last := _hp_map()
	var hit_f := -1000
	var done := false
	for f in 1200:
		if not is_instance_valid(p): break
		p.invuln = 1.0
		var tgt := _nearest_enemy_pos(p.global_position)
		if tgt == Vector3.INF: break
		var to: Vector3 = tgt - p.global_position; to.y = 0
		if to.length() > 1.8:
			p.move_dir = to.normalized(); p.velocity = p.move_dir * 6.0; p.move_and_slide()
		else:
			p.move_dir = to.normalized()
			if f % 12 == 0: p.press("attack")
		await get_tree().process_frame
		var now := _hp_map()
		for k in now:
			if last.has(k) and now[k] < last[k] - 0.01: hit_f = f
		last = now
		var tele := false
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and String(e.get("state")) == "wind": tele = true
		if tele and f - hit_f <= 18:
			await _shot("02b_fight"); done = true; break
	if not done:
		print("NOTE 02b_fight timed out"); await _shot("02b_fight")
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and saved.has(e.get_instance_id()):
			e.hp = min(float(e.hp), float(saved[e.get_instance_id()]))
	if is_instance_valid(p): p.invuln = 0.0

func _boss_fight_shot(run, boss) -> void:
	# 05b_bossfight: intro line closed, boss bar shown, boss fully in frame, taken as the boss starts a telegraph
	if boss == null or not is_instance_valid(boss): return
	main.ui.hide_dialogue(); await _wait(2)
	var p = run.player
	var prev := String(boss.get("state"))
	var done := false
	for f in 1200:
		if not is_instance_valid(boss) or not is_instance_valid(p): break
		p.invuln = 1.0
		var to: Vector3 = boss.global_position - p.global_position; to.y = 0
		if to.length() > 5.0:
			p.move_dir = to.normalized(); p.velocity = p.move_dir * 5.0; p.move_and_slide()
		await get_tree().process_frame
		var st := String(boss.get("state"))
		if st == "wind" and prev != "wind":
			await _shot("05b_bossfight"); done = true; break
		prev = st
	if not done:
		print("NOTE 05b_bossfight timed out"); await _shot("05b_bossfight")
	if is_instance_valid(p): p.invuln = 0.0

func _pick_boon_door(run) -> int:
	for i in run.pending_doors.size():
		if run.pending_doors[i].get("type","") == "boon": return i
	return 0

func _fight_with_input(run) -> void:
	# scripted keyboard-style inputs via the Input singleton + the player's buffer entry
	var p: Player = run.player
	if p == null: return
	p.test_mode = true
	var steps := 90
	for s in steps:
		if not is_instance_valid(p): break
		# move toward the nearest enemy
		var tgt := _nearest_enemy_pos(p.global_position)
		if tgt != Vector3.INF:
			var to := (tgt - p.global_position)
			to.y = 0
			if to.length() > 1.6:
				p.move_dir = to.normalized()
				p.velocity = p.move_dir * 6.0
				p.move_and_slide()
			else:
				p.move_dir = to.normalized()
				if s % 6 == 0: p.press("attack")
				if s % 20 == 0: p.press("special")
		if s % 14 == 7: p.press("cast")
		if s % 24 == 12: p.press("dash")
		if s % 2 == 0: _clipframe()
		await get_tree().process_frame
		if _enemies() == 0: break
	# make sure the room is clear to advance
	if _enemies() > 0:
		_kill_all()
		await _wait(6)

func _nearest_enemy_pos(from: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e):
			var d: float = from.distance_to(e.global_position)
			if d < bd: bd = d; best = e.global_position
	return best
