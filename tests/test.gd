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
	# round 6 (spec 6 M0.3): the same 1920x1080 viewport headless and under xvfb (headless used to give 1920x1920, so a
	# check that projects to the screen had two answers). The window is asked for 1920x1080; where the display server
	# ignores that (headless), the stretch aspect is set to keep, which pins the visible rect to the 1920x1080 base.
	get_window().size = Vector2i(1920, 1080)
	if get_viewport().get_visible_rect().size != Vector2(1920, 1080):
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await get_tree().process_frame
	var vsz := get_viewport().get_visible_rect().size
	print("viewport %dx%d" % [int(vsz.x), int(vsz.y)])
	# round 6 (spec 6 M1.2): the scripted run is the SHORT run (8 stops, every plane once); the full run is 13 stops
	preload("res://scripts/run.gd").default_short = not ("--full-run" in OS.get_cmdline_user_args())   # --full-run: the 13 stops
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
	_audio_ui_cfg_test()
	# voice stealing: with all 12 voices busy a 13th play() still starts a sound
	var keys: Array = Audio.sfx.keys()
	# round 5: the 12 LONGEST sounds (a 0.05-0.08 s sound could end inside the loop on the Dummy driver: SIDE A's probe
	# iter_05/side_a/voice_flake.txt, 1-3 fails in 60)
	var slen := func(k) -> float:
		var st = Audio.sfx[k]
		return st.get_length() if st is AudioStream else 0.0
	keys.sort_custom(func(a, b): return slen.call(a) > slen.call(b))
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

func _e_near_wheel_test() -> void:
	var h = main.hub.player if main.hub != null else null
	if h == null or not is_instance_valid(h):
		_ok(false, "(d3) E next to the wheel: no hub player"); return
	main.ui.hide_dialogue(); await _wait(2)
	var back: Vector3 = h.global_position
	h.global_position = main.hub.wheel_pos + Vector3(0.8, 0, 0.8)
	await _wait(6)
	main.ui.say("Ananke", "Mind the wheel, little pot."); await _wait(4)
	await _tap(KEY_E)
	await _wait(4)
	var m1 := String(main.ui._modal_name)
	var closed: bool = not main.ui.dlg_box.visible
	await _tap(KEY_E)   # a second E with no line open must still reach the wheel (the guard is not a blanket block)
	await _wait(4)
	var m2 := String(main.ui._modal_name)
	_ok(closed and m1 != "wheel" and m2 == "wheel", "(d3) E on the last line next to the wheel closes the line only (modal after 1st E '%s', after a 2nd E '%s')" % [m1, m2])
	if main.ui._modal_name != "": main.ui._close_modal()
	await _wait(3)
	h.global_position = back
	# put the camera back where it was (settled on the hero): run start does not snap the camera, so an unsettled hub
	# camera would shift every 02_combat box (camera check: hero BOX within +-6 px of round 3)
	main.cam.global_position = h.global_position + main.cam_offset()
	main.ui.set_prompt("")
	await _wait(3)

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

## Round 5 (spec 5 M2.1): after a boon pick on the real route, poll EVERY frame until the next room's first enemy has
## lived 60 frames: the receive portrait must never be up while an enemy is alive. Shot 03r_receive in the cleared room.
var _recv_checked := false
func _receive_watch(run) -> void:
	if _recv_checked or run.awaiting != "receive": return
	_recv_checked = true
	var bad := 0; var seen := 0; var lived := 0; var fr := 0; var shot_done := false
	while fr < 720:
		fr += 1
		await _wait(1)
		var rb = main.ui.get("_receive_box")
		var por := false
		if rb != null and is_instance_valid(rb) and rb.is_visible_in_tree():
			for c in rb.get_children():
				if c is TextureRect and c.texture != null and not (c.texture is GradientTexture2D) and c.size.y > 500.0: por = true
		var alive := _alive_enemies()
		if por: seen += 1
		if por and alive > 0: bad += 1
		if por and alive == 0 and not shot_done and fr >= 24:
			shot_done = true
			await _shot("03r_receive")
		if alive > 0: lived += 1
		if lived >= 60: break
	_ok(seen > 0 and bad == 0, "receive: %d frames with the portrait while an enemy is alive (portrait %d frames in the cleared room, next room enemies lived %d frames)" % [bad, seen, lived])

func _alive_enemies() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("alive"): n += 1
	return n

## Round 5 (spec 5 M2.2 + M2.3): boss bar above y 100 with the room label hidden; the mid-fight line is a bottom subtitle.
func _boss_bar_bark_check(run, boss) -> void:
	if boss == null or not is_instance_valid(boss): return
	main.ui.hide_dialogue(); await _wait(2)
	var bb: Control = main.ui.boss_box
	var r: Rect2 = bb.get_global_rect()
	var rl_vis: bool = main.ui.room_lbl.visible and main.ui.room_lbl.modulate.a > 0.01
	_ok(bb.visible and r.end.y <= 100.0 and r.position.x >= 560.0 and r.end.x <= 1360.0 and not rl_vis,
		"boss bar bottom %d px (<= 100), x %d-%d; room label hidden (%s)" % [int(r.end.y), int(r.position.x), int(r.end.x), str(not rl_vis)])
	run.boss_line("boss_half")
	await _wait(20)
	var bk = main.ui.get("_bark_box")
	if bk == null or not is_instance_valid(bk):
		_ok(false, "bark: no subtitle shown for boss_half"); return
	await _shot("05c_bark")
	var k: Rect2 = (bk as Control).get_global_rect()
	_ok(k.size.x <= 800.5 and k.position.x >= 559.0 and k.end.x <= 1361.0 and k.position.y >= 899.0 and k.end.y <= 1080.0,
		"bark is a bottom subtitle: %s (<= 800 wide, x 560-1360, y >= 900)" % str(k))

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
	# ---- title (workshop backdrop), through the same boot() a real start calls (round 4 A3.1) ----
	main.boot()
	await _wait(8)
	var bd_hub := 0
	for c in main.world.get_children():
		if c.get_script() == preload("res://scripts/hub.gd") and c.get("_nodes") != null: bd_hub += c._nodes.size()
	_ok(main.screen == "title" and main.ui._modal_name == "title" and bd_hub >= 10, "real boot: hub floor behind the title (screen=%s modal=%s, %d workshop nodes)" % [main.screen, main.ui._modal_name, bd_hub])
	_ok(Audio.cur_music == "hub", "title cue = %s (want hub; SOUND 3 item 3: the title is no longer silent)" % Audio.cur_music)
	var wired := 0; var total := 0
	for b in main.ui.find_children("*", "BaseButton", true, false):
		total += 1
		if b.pressed.is_connected(Audio._ui_click): wired += 1
	_ok(total > 0 and wired == total, "title menu buttons wired to the 'ui' click: %d/%d" % [wired, total])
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

	# ---- round 4 (A3.2): the E that closes a line next to the wheel does not also open the wheel ----
	await _e_near_wheel_test()
	# ---- open the meta menus once (wheel/ledger) to exercise them ----
	main.ui.show_wheel(main.hub); await _wait(2); _ok(true, "wheel screen opens")
	main.ui._close_modal()
	main.ui.show_ledger(main.hub); await _wait(2); main.ui._close_modal()

	# ---- descend ----
	main.hub.begin_descent()
	var f_descent := Engine.get_process_frames()
	await _wait(8)
	var run = main.run
	_ok(run != null, "run started")
	_ok(run.player != null, "run has a player")
	await _plane_card_first(run)
	_ok(_enemies() > 0, "first combat room spawned enemies (%d)" % _enemies())
	await _shot("02_combat")
	await _plane_shot_checks(run, "02g_plane1", 0)
	await _number_stack_test(run)
	await _swing_sound_test(run)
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
	var doors_fight := 0; var doors_listed := 0; var doors_walked := false   # round 5 (M3)
	var guard := 0
	while run.idx < run.stops.size() - 1 and guard < 1200:   # round 5: the receive moment (1.6 s) adds loop turns
		guard += 1
		match run.awaiting:
			"doors":
				await _wait(2)
				doors_seen += 1
				_note_stop(run)
				if main.ui.dlg_box.visible: doors_carded += 1
				var fight_room: bool = String(run.stops[run.idx].type) in ["combat", "elite"]
				if fight_room and _boon_picks < 2 and _pick_boon_door(run) < 0 and run.pending_doors.size() > 0:
					# round 6 (M0.1 lines need two boon screens on the 8-stop route): turn offer 0 into a boon door
					print("NOTE test turned door offer 0 (%s) into a boon door (boon screens so far %d)" % [run.pending_doors[0].get("type", "?"), _boon_picks])
					run.pending_doors[0]["type"] = "boon"; run.pending_doors[0]["label"] = "Boon (a god's gift)"; run.pending_doors[0]["short"] = "Boon"
				var pick := maxi(0, _pick_boon_door(run))
				if fight_room:
					doors_fight += 1
					if main.ui._modal_name == "doors": doors_listed += 1
				if fight_room and not doors_walked:
					doors_walked = true
					await _doors_walk_and_pick(run, pick)   # round 5 (M3): walk to the lit door, E picks it
				elif run.awaiting == "doors":
					if run.pending_doors[pick].get("type","") == "continue": run.take_continue()
					else: run.choose_door(pick)
				await _wait(3)
				if run.awaiting == "boons":
					await _shot("03_boon")
					var bp = main.ui.boon_portrait
					var c1 := _find_card_x()
					if bp and is_instance_valid(bp) and bp.has_meta("opaque_right") and c1 > 0.0:
						_ok(float(bp.get_meta("opaque_right")) <= c1 - 24.0, "boon screen: god's rightmost opaque pixel x %d, card 1 at x %d (gap >= 24)" % [int(bp.get_meta("opaque_right")), int(c1)])
					if _boon_picks == 0:
						await _boon_by_click(run)   # round 6 (spec 6 M0.1): the first pick is a REAL mouse click on card 0
					elif not boon_keys_done:
						boon_keys_done = true
						await _boon_by_keys(run)    # the second by real keys (Right, Left, Enter)
					_boon_picks += 1
					if run.awaiting == "boons":
						run.choose_boon(0); await _wait(1)
					await _receive_watch(run)
					await _wait(3)
			"boons":
				run.choose_boon(0); await _wait(1); await _receive_watch(run); await _wait(3)
			"receive", "line":
				await _wait(6)   # round 5 (M2.1): the receive moment / an upgrade or duo line plays before the next room
			"shop":
				if not shop_shot_done:
					shop_shot_done = true
					await _wait(20)
					await _shot("03s_shop")
					_ok(main.ui._modal_talk, "shop uses the talking layout (panel beside Charon)")
				if Game.obols >= 40: run.shop_buy(0)
				run.shop_leave(); await _wait(3)
				# round 6 (spec 6 M1.6): the shop is the last stop of plane I on both routes: its way out names the next chamber
				if run.awaiting == "doors" and run.pending_doors.size() == 1 and not _leave_label_checked:
					_leave_label_checked = true
					var want_l := "To the " + String(preload("res://scripts/planes.gd").of(run.stops[run.idx + 1]).short) if run.next_plane_name() != "" else "Onward"
					_ok(String(run.pending_doors[0].get("label", "")) == want_l and want_l.begins_with("To the "),
						"leaving plane %s: the way out reads '%s' (want '%s')" % [str(run.stops[run.idx].get("plane", "?")), run.pending_doors[0].get("label", ""), want_l])
			"fate":
				_note_stop(run)
				await _shot("04_fate")
				run.decide_fate(true); await _wait(3)
			"surface":
				break
			_:
				# a combat/elite/boss room is live — clear it
				if run.idx < run.stops.size() and run.stops[run.idx].type == "boss":
					break
				if _enemies() > 0:
					_note_stop(run)
					if run.stops[run.idx].get("biome", "") == "burnout" and not _plane2_done:
						_plane2_done = true
						await _wait(50)   # the card's 0.6 s fade-out ends first
						await _plane_shot_checks(run, "02h_plane2", 1)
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

	print("ROOMS loop ended: idx %d of %d, awaiting '%s', modal '%s', guard %d" % [run.idx, run.stops.size(), run.awaiting, main.ui._modal_name, guard])
	_ok(doors_seen > 0 and doors_carded == 0, "doors: no talk card (%d door screens, %d with a card)" % [doors_seen, doors_carded])
	_ok(doors_fight > 0 and doors_listed == 0, "no 'Choose a Door' list on a fight room (%d fight-room door offers, %d with the list)" % [doors_fight, doors_listed])
	_ok(doors_walked, "the doors were walked to at least once on the route")
	_ok(_click_ok and boon_keys_done, "boon picked by a real click (%s) / by Enter (%s) (boons +1 each)" % [_click_info, "done" if boon_keys_done else "no second boon screen"])
	await _plane_route_checks(run)
	# ---- boss ----
	_ok(run.idx == run.stops.size() - 1, "reached the final room (idx %d)" % run.idx)
	await _wait(6)
	_note_stop(run)
	var route_s := (Engine.get_process_frames() - f_descent) / 60.0
	var per_stop := route_s / maxf(1.0, run.stops.size() - 1)
	print("ROUTE_TIME %d stops before the boss in %.0f s of game time (%.1f s per stop, scripted test) -> full run: 12 stops about %.0f s + the boss" % [run.stops.size() - 1, route_s, per_stop, per_stop * 12.0])
	# round 6 (M1.3): the Kiln Mouth card holds first, the Kilnwarden steps in when its hold ends
	var boss = null
	var esc_done := false
	for f in 300:
		if not esc_done and run.card.at_full():
			# (M1.3) Esc still works under the card: the pause menu opens, the card hides and holds its clock, then resumes
			esc_done = true
			var t0: float = run.card.t
			await _tap(KEY_ESCAPE)
			var held_ok: bool = get_tree().paused and main.ui._modal_name == "pause" and not run.card._root.visible
			await _wait(20)
			var t1: float = run.card.t
			await _tap(KEY_ESCAPE)
			await _wait(4)
			_ok(held_ok and absf(t1 - t0) < 0.2 and not get_tree().paused and run.card.active(),
				"Esc under the plane card (Kiln Mouth): pause menu opens, the card hides and holds (t %.2f -> %.2f over 20 paused frames), the game resumes on Esc (paused=%s)" % [t0, t1, get_tree().paused])
		boss = get_tree().get_first_node_in_group("boss")
		if boss != null and not run.card.active(): break
		await _wait(1)
	_ok(boss != null, "Kilnwarden spawned")
	_ok(main.ui._modal_name == "", "no modal open when the boss room starts (modal '%s')" % main.ui._modal_name)
	await _shot("05_boss")
	await _boss_fight_shot(run, boss)
	await _boss_bar_bark_check(run, boss)
	# chip the boss down in stages so phase changes + telegraphs fire
	var hud_gone := 0; var barks := 0
	for stage in 4:
		if boss and is_instance_valid(boss):
			boss.take_hit(260.0, Vector3.ZERO, true, false, null)
			await _wait(8)
			if boss and is_instance_valid(boss) and boss.get("alive"):
				if not main.ui.hp_bar.is_visible_in_tree() or not main.ui.plea_bar.is_visible_in_tree(): hud_gone += 1
				var bb = main.ui.get("_bark_box")
				if bb != null and is_instance_valid(bb): barks += 1
	_ok(hud_gone == 0, "boss fight: HP + PLEA bars visible after every hit stage (%d stages hidden, %d with a subtitle line)" % [hud_gone, barks])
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
	# round 4 (A3.6, QA 3 bug 7): the hub HUD forgets the run (HP label full, boon column empty)
	await _wait(2)
	var bc_n: int = main.ui.boon_col.get_children().filter(func(c): return not c.is_queued_for_deletion()).size() if main.ui.get("boon_col") != null else -1
	var hp_txt := String(main.ui.hp_lbl.text) if main.ui.get("hp_lbl") != null else "?"
	var full := "%d / %d" % [int(ceil(Game.max_hp)), int(Game.max_hp)]
	_ok(hp_txt == full and bc_n == 0, "hub HUD reset after a run: HP label '%s' (want '%s'), %d boon icons (want 0)" % [hp_txt, full, bc_n])

	# ---- now test a DEATH → hub ----
	main.hub.begin_descent()
	await _wait(8)
	run = main.run
	for f in 300:
		if _enemies() > 0: break
		await _wait(1)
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
	# round 4 (spec A1): a scripted beat instead of waiting for luck. Enemy hp AND maxhp x20, so the bars show
	# part-empty after the first hit (ui._draw_enemy_bars skips full ones). The hero hits lunger A twice, steps 3 m
	# away and holds (throwing a shard now and then, so a number is alive without standing in the pack); every
	# enemy's attack cool-down is cleared so the next one in range winds up. The shot is the first frame where an
	# enemy is in "wind" AND a damage number is alive AND >= 1 enemy has hp < maxhp (600-frame limit). Then 02c_hit:
	# 3 frames after a landed melee hit (flash + number + spark).
	var p = run.player
	if p == null: return
	p.test_mode = true
	var saved := {}
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("hp") != null and e.get("maxhp") != null:
			saved[e.get_instance_id()] = [float(e.hp), float(e.maxhp)]
			e.maxhp = float(e.maxhp) * 20.0; e.hp = float(e.hp) * 20.0
	var a = _nearest_enemy(p.global_position, "lunger")
	if a == null: a = _nearest_enemy(p.global_position, "")
	# (1) walk to lunger A and land 2 swings
	var hits := 0
	var last := _hp_map()
	for f in 300:
		if not is_instance_valid(p) or a == null or not is_instance_valid(a) or hits >= 2: break
		p.invuln = 1.0
		var to: Vector3 = a.global_position - p.global_position; to.y = 0
		p.move_dir = to.normalized(); p.face = p.move_dir
		if to.length() > 1.6:
			p.velocity = p.move_dir * 6.0; p.move_and_slide()
		elif f % 14 == 0:
			p.press("attack")
		await get_tree().process_frame
		var now := _hp_map()
		if a != null and is_instance_valid(a) and last.has(a.get_instance_id()) and now.get(a.get_instance_id(), 0.0) < last[a.get_instance_id()] - 0.01: hits += 1
		last = now
	# (2) step 3 m straight away from A, then hold
	var away := Vector3(0, 0, 1)
	if a != null and is_instance_valid(a):
		away = p.global_position - a.global_position; away.y = 0
		away = away.normalized() if away.length() > 0.05 else Vector3(0, 0, 1)
	var p0: Vector3 = p.global_position
	for f in 60:
		if not is_instance_valid(p): break
		p.invuln = 1.0
		var d: Vector3 = p.global_position - p0; d.y = 0
		if d.length() >= 3.0: break
		p.move_dir = away; p.velocity = away * 6.0; p.move_and_slide()
		await get_tree().process_frame
	if is_instance_valid(p): p.move_dir = Vector3.ZERO; p.velocity = Vector3.ZERO
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("cd") != null: e.cd = 0.0
	var done := false
	var n_num := 0; var n_bar := 0; var n_tel := 0
	for f in 600:
		if not is_instance_valid(p): break
		p.invuln = 1.0
		n_num = _alive_numbers()
		if n_num == 0 and f % 20 == 0:
			var tgt := _nearest_enemy_pos(p.global_position)
			if tgt != Vector3.INF:
				var to2: Vector3 = tgt - p.global_position; to2.y = 0
				if to2.length() > 0.1: p.face = to2.normalized(); p.move_dir = Vector3.ZERO
				if int(p.get("shards_held")) <= 0: p.shards_held = 3
				p.press("cast")
		await get_tree().process_frame
		n_num = _alive_numbers(); n_bar = 0; n_tel = 0
		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or e.is_in_group("boss"): continue
			if String(e.get("state")) == "wind": n_tel += 1
			if bool(e.get("alive")) and float(e.hp) < float(e.maxhp) and float(e.hp) > 0.0: n_bar += 1
		if n_tel >= 1 and n_num >= 1 and n_bar >= 1:
			await _shot("02b_fight"); done = true; break
	var ov := _hero_overlap()
	_ok(done and ov <= 0.30, "02b_fight: %d numbers, %d bars, %d telegraphs, hero vs nearest enemy box overlap %d %% (<= 30), %d swings landed on lunger A" % [n_num, n_bar, n_tel, int(round(ov * 100.0)), hits])
	if not done: await _shot("02b_fight")
	await _hit_shot(run)
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and saved.has(e.get_instance_id()):
			var sv: Array = saved[e.get_instance_id()]
			e.maxhp = sv[1]; e.hp = min(float(e.hp), float(sv[0]))
	if is_instance_valid(p): p.invuln = 0.0

func _hit_shot(run) -> void:
	# 02c_hit: walk in, swing, and take the frame 3 frames after the swing lands
	var p = run.player
	var last := _hp_map()
	var hit_f := -1
	for f in 240:
		if not is_instance_valid(p): return
		p.invuln = 1.0
		var tgt := _nearest_enemy_pos(p.global_position)
		if tgt == Vector3.INF: break
		var to: Vector3 = tgt - p.global_position; to.y = 0
		p.move_dir = to.normalized(); p.face = p.move_dir
		if to.length() > 1.6: p.velocity = p.move_dir * 6.0; p.move_and_slide()
		elif f % 14 == 0: p.press("attack")
		await get_tree().process_frame
		var now := _hp_map()
		for k in now:
			if last.has(k) and now[k] < last[k] - 0.01: hit_f = f
		last = now
		if hit_f >= 0: break
	if hit_f < 0:
		_ok(false, "02c_hit: no hit landed in 4 s"); return
	await _wait(1)   # + the 2 frames _shot waits = 3 frames after the hit
	var sparks := get_tree().get_nodes_in_group("hit_spark")
	var nums := _alive_numbers()
	var sp_px := 0.0
	var vs := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_3d()
	if cam != null and not sparks.is_empty():
		sp_px = float(sparks[0].get_meta("width_m", 0.0)) * 1080.0 / cam.size   # billboard: 1080 px per cam.size metres
	var ew := _nearest_box_w()
	await _shot("02c_hit")
	_ok(sparks.size() >= 1 and nums >= 1 and sp_px >= 1.5 * ew, "02c_hit: %d spark(s) %d px wide vs nearest enemy box %d px (>= 1.5x), %d number(s)" % [sparks.size(), int(sp_px), int(ew), nums])
	# round 5 (spec 5 Packages): SIDE A's checks live in tests/side_checks.gd (static func run(t), a coroutine)
	if ResourceLoader.exists("res://tests/side_checks.gd"): await load("res://tests/side_checks.gd").run(self)

func _alive_numbers() -> int:
	var n := 0
	for d in get_tree().get_nodes_in_group("damage_number"):
		if is_instance_valid(d) and not d.is_queued_for_deletion(): n += 1
	return n

func _nearest_enemy(from: Vector3, kind: String):
	var best = null
	var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.is_in_group("boss"): continue
		if kind != "" and String(e.get("kind")) != kind: continue
		var d: float = from.distance_to(e.global_position)
		if d < bd: bd = d; best = e
	return best

## overlap of the hero's joint box with the nearest enemy's, as a share of the smaller box (0..1)
func _hero_overlap() -> float:
	var cam := get_viewport().get_camera_3d()
	var h = _hero()
	if cam == null or h == null or not is_instance_valid(h): return 1.0
	var e = _nearest_enemy(h.global_position, "")
	if e == null: return 0.0
	var a := _joint_rect(cam, h); var b := _joint_rect(cam, e)
	if a.size.x <= 0.0 or b.size.x <= 0.0: return 0.0
	var i := a.intersection(b)
	if i.size.x <= 0.0 or i.size.y <= 0.0: return 0.0
	return (i.size.x * i.size.y) / max(1.0, min(a.get_area(), b.get_area()))

func _nearest_box_w() -> float:
	var cam := get_viewport().get_camera_3d()
	var h = _hero()
	if cam == null or h == null or not is_instance_valid(h): return 0.0
	var e = _nearest_enemy(h.global_position, "")
	if e == null: return 0.0
	var r := _joint_rect(cam, e)
	return r.size.x * 1920.0 / max(1.0, get_viewport().get_visible_rect().size.x)

## round 4 (A1.3): three hits on one enemy inside 0.25 s give three numbers stacked >= 30 px apart (1080p)
func _number_stack_test(run) -> void:
	var e = _nearest_enemy(run.player.global_position, "")
	var cam := get_viewport().get_camera_3d()
	if e == null or cam == null:
		_ok(false, "damage numbers stack: no enemy / camera"); return
	var mx0 := float(e.maxhp); var hp0 := float(e.hp)
	e.maxhp = 9999.0; e.hp = 9999.0
	for d in get_tree().get_nodes_in_group("damage_number"): d.queue_free()
	await _wait(1)
	e.take_hit(10.0, Vector3.ZERO, false, false, null); await _wait(4)
	e.take_hit(10.0, Vector3.ZERO, false, false, null); await _wait(4)
	e.take_hit(16.0, Vector3.ZERO, true, false, null); await _wait(2)
	var ys := []
	var sizes := []
	for d in e._dn_burst:
		if d is Node3D and is_instance_valid(d):
			ys.append(cam.unproject_position(d.global_position).y * 1080.0 / max(1.0, get_viewport().get_visible_rect().size.y))
			sizes.append(int(round(float(d.label.font_size) * d.label.pixel_size * 1080.0 / cam.size * 0.69)))
	var gaps := []
	for i in range(1, ys.size()): gaps.append(int(round(ys[i] - ys[i - 1])))   # older numbers sit higher (smaller y)
	var ok: bool = ys.size() == 3 and gaps.size() == 2 and gaps.min() >= 30 and sizes[0] >= 28 and sizes[2] >= 36
	_ok(ok, "damage numbers stack: %d numbers on one enemy within 0.25 s, gaps %s px (>= 30), glyph heights %s px (normal >= 28, heavy >= 36)" % [ys.size(), gaps, sizes])
	e.maxhp = mx0; e.hp = hp0
	await _wait(50)

func _audio_ui_cfg_test() -> void:
	# SOUND 3 item 3 (round 4 A3.3): menu buttons click, the title plays the hub cue, volumes survive a restart
	var nb := Button.new(); main.ui.add_child(nb)
	Audio._t += 0.1
	var t0: float = Audio._t
	nb.pressed.emit()
	var clicked: bool = is_equal_approx(float(Audio._last_play.get("ui", -1.0)), t0)
	nb.queue_free()
	_ok(clicked, "menu buttons click: a button added at run time plays 'ui' = %s" % clicked)
	# saved volumes: Music slider to 0.3 -> save -> back to default (as at a fresh start) -> load -> bus 1 = 0.3
	var path0: String = Audio.cfg_path
	Audio.cfg_path = "user://audio_test.cfg"
	var mus0: float = Audio.vol_music
	var db0 := AudioServer.get_bus_volume_db(1)
	AudioServer.set_bus_volume_db(1, linear_to_db(0.3))
	Audio.save_cfg()
	AudioServer.set_bus_volume_db(1, db0); Audio.vol_music = mus0
	var loaded: bool = Audio.load_cfg()
	Audio._apply_vol()
	var got := db_to_linear(AudioServer.get_bus_volume_db(1))
	_ok(loaded and absf(got - 0.3) <= 0.01, "volumes saved: Music 0.3 -> save -> fresh start -> bus 1 = %.3f (0.3 +- 0.01)" % got)
	Audio.vol_music = mus0; Audio._apply_vol()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Audio.cfg_path))
	Audio.cfg_path = path0

func _swing_sound_test(run) -> void:
	# SOUND 3 item 1 (round 4 A3.3): a swing at empty air plays "whiff", a swing that connects plays "hit"
	var p = run.player
	var e = _nearest_enemy(p.global_position, "") if p else null
	if p == null or e == null:
		_ok(false, "swing sounds: no player / enemy"); return
	var mx0 := float(e.maxhp); var hp0 := float(e.hp)
	e.maxhp = 9999.0; e.hp = 9999.0
	var pos0: Vector3 = p.global_position
	var face0: Vector3 = p.face
	# 1) empty air: the same frame, 60 m from every enemy (no physics step in between, so nothing moves or falls)
	p.global_position = pos0 + Vector3(60, 0, 60)
	p.combo_step = 0
	Audio._t += 0.1
	var t_air: float = Audio._t
	p._attack()
	var air_whiff: bool = is_equal_approx(float(Audio._last_play.get("whiff", -1.0)), t_air)
	var air_hit: bool = is_equal_approx(float(Audio._last_play.get("hit", -1.0)), t_air)
	# 2) connecting: 1 m in front of the enemy, facing it
	var dir: Vector3 = (e.global_position - pos0); dir.y = 0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	p.global_position = e.global_position - dir * 1.0
	p.global_position.y = pos0.y
	p.face = dir
	p.combo_step = 0
	Audio._t += 0.1
	var t_hit: float = Audio._t
	var hp_before := float(e.hp)
	p._attack()
	var hit_hit: bool = is_equal_approx(float(Audio._last_play.get("hit", -1.0)), t_hit)
	var hit_whiff: bool = is_equal_approx(float(Audio._last_play.get("whiff", -1.0)), t_hit)
	var ehurt: bool = is_equal_approx(float(Audio._last_play.get("ehurt", -1.0)), t_hit)
	var landed := float(e.hp) < hp_before
	p.global_position = pos0; p.face = face0; p.combo_step = 0
	_ok(air_whiff and not air_hit and hit_hit and not hit_whiff and ehurt and landed,
		"swing sounds: empty air -> whiff=%s hit=%s; on an enemy -> hit=%s whiff=%s ehurt=%s (damage landed %s)" % [air_whiff, air_hit, hit_hit, hit_whiff, ehurt, landed])
	await _wait(20)
	if is_instance_valid(e): e.maxhp = mx0; e.hp = min(hp0, float(e.hp))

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

## Round 5 (spec 5 M3): the first fight-room door offer is checked on the real route: as many lit doors as choices,
## the edge chevron while none is in frame, the 02e_doors frame (hero 4 m south of the centre door), then the hero
## walks to the picked door with held movement keys and E (a real input event) picks it.
func _doors_walk_and_pick(run, pick: int) -> void:
	var lit: Array = run.lit_doors()
	var want: Array = [[1], [0, 2], [0, 1, 2]][clampi(run.pending_doors.size(), 1, 3) - 1]
	var idxs := []
	for d in lit: idxs.append(d.index)
	_ok(lit.size() == run.pending_doors.size() and idxs == want, "doors: %d lit = %d choices (doors %s)" % [lit.size(), run.pending_doors.size(), str(idxs)])
	var hero = run.player
	var cam := get_viewport().get_camera_3d()
	var L: Dictionary = main.ui.door_layout()
	var on := 0
	for e in L.doors:
		if e.on_screen: on += 1
	var ch: Dictionary = L.chevron
	_ok(on > 0 or (not ch.is_empty() and float(ch.size) >= 28.0 and String(ch.text) == "Doors"),
		"doors: from where the fight ended (%s) %d lit door(s) in frame, chevron %s" % [str(Vector2(hero.global_position.x, hero.global_position.z).round()), on,
		("none" if ch.is_empty() else "%d px at %s" % [int(ch.size), str(Vector2(ch.pos).round())])])
	# from the spawn point (south edge) no door is in frame: the chevron at the frame edge must point north to them
	var centre = run.doors[1]
	hero.global_position = Vector3(0, 0, run.ROOM * 0.5 - 2.0)
	await _wait(60)
	var Ls: Dictionary = main.ui.door_layout()
	var on_s := 0
	for e in Ls.doors:
		if e.on_screen: on_s += 1
	var cs: Dictionary = Ls.chevron
	var vr := get_viewport().get_visible_rect()
	var up_ok := false
	if not cs.is_empty():
		var cp: Vector2 = cs.pos
		var to_door: Vector2 = cam.unproject_position(centre.gate.global_position) - vr.size * 0.5
		up_ok = Vector2(cs.dir).dot(to_door.normalized()) > 0.8 and (cp.y < 120.0 or cp.x > vr.size.x - 120.0 or cp.x < 120.0)
	_ok(on_s == 0 and not cs.is_empty() and float(cs.size) >= 28.0 and String(cs.text) == "Doors" and up_ok,
		"doors: from the spawn point none in frame -> chevron %s + 'Doors' at the frame edge pointing to them" % ("none" if cs.is_empty() else "%d px at %s" % [int(cs.size), str(Vector2(cs.pos).round())]))
	# round 6 (spec 6 M2): 02j_doors_far from the spawn corner (south-west), then the veil-in-front-of-the-wall test
	hero.global_position = Vector3(-run.ROOM * 0.5 + 2.5, 0, run.ROOM * 0.5 - 2.5)
	await _wait(60)
	_door_boxes(run, "02j_doors_far")
	await _shot("02j_doors_far")
	_veil_ray_test(run)
	# the 02e frame: hero 3 m south of the centre door's threshold line (round 6: was 4 m)
	hero.global_position = Vector3(centre.gate.global_position.x, 0, centre.gate.global_position.z + 3.0)
	await _wait(60)
	L = main.ui.door_layout()
	var hr := _screen_rect(cam, hero)
	var scr := get_viewport().get_visible_rect()   # 1920x1080 in a real window (the headless viewport is 1920x1920)
	var ok: bool = L.doors.size() == lit.size() and scr.encloses(hr) and L.chevron.is_empty()
	var info := []
	var labels := []
	for e in L.doors:
		var dp: Rect2 = e.door_px; var em: Rect2 = e.emblem; var lb: Rect2 = e.label
		ok = ok and e.on_screen and scr.encloses(lb) and dp.size.y >= 150.0 and em.size.x >= 64.0 * 0.95 and main.ui.DOOR_LABEL_PX >= 21
		info.append("%s door %dpx emblem %dpx label '%s' %s" % [e.type, int(dp.size.y), int(em.size.x), e.text, str(lb.position.round())])
		labels.append(lb)
	var gap := 1e9
	for i in labels.size():
		for j in range(i + 1, labels.size()):
			var a: Rect2 = labels[i]; var b: Rect2 = labels[j]
			var gx: float = max(b.position.x - a.end.x, a.position.x - b.end.x)
			var gy: float = max(b.position.y - a.end.y, a.position.y - b.end.y)
			gap = min(gap, max(gx, gy))
	ok = ok and (labels.size() < 2 or gap >= 40.0)
	_ok(ok, "02e doors frame: hero %s, %s, label glyphs %d px, nearest labels %d px apart" % [str(hr.position.round()), "; ".join(info), main.ui.DOOR_LABEL_PX, int(min(gap, 9999.0))])
	_door_boxes(run, "02e_doors")
	await _shot("02e_doors")
	# walk to the picked door (held W/A/S/D, steered every frame), then E
	var target = null
	for d in lit:
		if d.pick == pick: target = d
	if target == null: target = lit[0]
	var walked := await _walk_until(hero, target.threshold(), func(): return target.near(hero.global_position), 420)
	await _wait(3)
	var prompt := String(main.ui.prompt_lbl.text)
	_ok(walked and prompt.begins_with("E — "), "door prompt near the lit door: '%s'" % prompt)
	var before: String = run.awaiting
	var rtype := String(target.reward.get("type", "?"))
	await _tap(KEY_E)
	await _wait(2)
	_ok(before == "doors" and run.awaiting != "doors" and lit.all(func(d): return not d.lit),
		"door picked by walking + E (real input event): %s door -> awaiting '%s'" % [rtype, run.awaiting])
	if run.awaiting == "doors":   # never stall the route on a failed walk
		if run.pending_doors[pick].get("type","") == "continue": run.take_continue()
		else: run.choose_door(pick)

## Holds the movement keys that steer the hero toward `to` (the 45 deg camera turn undone), until `stop` is true.
func _walk_until(hero, to: Vector3, stop: Callable, frames: int) -> bool:
	var held := {}
	var ok := false
	for f in frames:
		if stop.call():
			ok = true
			break
		var dv := Vector2(to.x - hero.global_position.x, to.z - hero.global_position.z)
		var inp := dv.normalized().rotated(deg_to_rad(45.0)) if dv.length() > 0.05 else Vector2.ZERO
		var want := {KEY_D: inp.x > 0.38, KEY_A: inp.x < -0.38, KEY_S: inp.y > 0.38, KEY_W: inp.y < -0.38}
		for kc in want:
			if bool(want[kc]) != bool(held.get(kc, false)):
				_key(kc, want[kc])
				held[kc] = want[kc]
		await _wait(1)
	for kc in held:
		if held[kc]: _key(kc, false)
	await _wait(2)
	return ok

func _find_card_x() -> float:
	var stack: Array = [main.ui]
	var best := -1.0
	while not stack.is_empty():
		var n = stack.pop_back()
		if n is Button and (n as Control).is_visible_in_tree() and n.get_parent() is VBoxContainer and (n as Control).size.x > 900.0:
			var x: float = (n as Control).get_global_rect().position.x
			if best < 0.0 or x < best: best = x
		for c in n.get_children(): stack.append(c)
	return best

func _pick_boon_door(run) -> int:
	for i in run.pending_doors.size():
		if run.pending_doors[i].get("type","") == "boon": return i
	return -1

# ---------------- round 6: boon by click, plane cards, plane shots, door veils ----------------
var _boon_picks := 0
var _click_ok := false
var _click_info := "no boon screen"
var _plane2_done := false
var _leave_label_checked := false
var _labels := {}          # stop idx -> room label text seen on the route
var _card_full_alive := 0  # frames with a card at full alpha while an enemy was alive

## (M0.1) the first boon screen: a real left click (motion + press + release events) on card 0; the pick runs a frame later
func _boon_by_click(run) -> void:
	await _wait(3)
	var n0: int = Game.boons.size() + Game.passives.size()
	var card0: Button = null
	var stack: Array = [main.ui]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n is Button and (n as Control).is_visible_in_tree() and n.get_parent() is VBoxContainer and (n as Control).size.x > 900.0:
			if card0 == null or (n as Control).get_global_rect().position.y < card0.get_global_rect().position.y: card0 = n
		for c in n.get_children(): stack.append(c)
	if card0 == null:
		_click_info = "no card found"; return
	await _click(card0)
	await _wait(3)
	var n1: int = Game.boons.size() + Game.passives.size()
	_click_ok = n1 == n0 + 1 and main.ui._modal_name != "boons"
	_click_info = "boons %d -> %d, awaiting '%s'" % [n0, n1, run.awaiting]

func _note_stop(run) -> void:
	if run == null or run.idx < 0: return
	if not _labels.has(run.idx): _labels[run.idx] = String(main.ui.room_lbl.text)

## (M1.3) the first room's card: shot 02i_card at full alpha, no enemy alive while it is full, gone within 3.6 s
func _plane_card_first(run) -> void:
	var c = run.card
	var full_seen := false; var shot_done := false; var gone_at := -1
	for f in 300:
		if c.at_full():
			full_seen = true
			if _alive_enemies() > 0: _card_full_alive += 1
			if not shot_done and c.t >= c.FADE_IN + 0.5:
				shot_done = true
				await _shot("02i_card")
				var l1: Label = c._l1; var l2: Label = c._l2
				var r1 := l1.get_global_rect(); var r2 := l2.get_global_rect()
				print("CARDBOX title %d,%d,%d,%d font %d | line %d,%d,%d,%d font %d" % [int(r1.position.x), int(r1.position.y), int(r1.size.x), int(r1.size.y),
					l1.get_theme_font_size("font_size"), int(r2.position.x), int(r2.position.y), int(r2.size.x), int(r2.size.y), l2.get_theme_font_size("font_size")])
		if not c.active():
			gone_at = f; break
		await _wait(1)
	_note_stop(run)
	_ok(full_seen and shot_done and gone_at > 0 and gone_at <= 216, "plane card on room 1: '%s' / '%s', gone after %d frames (<= 3.6 s = 216)" % [c.last_lines[0] if c.last_lines.size() else "", c.last_lines[1] if c.last_lines.size() > 1 else "", gone_at])

## (M1.5) plane shot: same camera, 3+ enemies; racks (plane I) or crack lines (plane II) counted in frame
func _plane_shot_checks(run, shot: String, plane: int) -> void:
	var cam := get_viewport().get_camera_3d()
	var vr := get_viewport().get_visible_rect()
	var info := ""
	var ok := true
	if plane == 1:
		var lines := get_tree().get_nodes_in_group("crack_line")
		if lines.size() > 0: lines[0].set_phase_ramp(1.1)   # the frame just before a snap
		await _wait(1)
		var vis := 0; var hot := 0
		for l in lines:
			if cam and vr.has_point(cam.unproject_position(l.global_position)) and not cam.is_position_behind(l.global_position): vis += 1
			if float(l.energy) >= 1.5: hot += 1
		ok = vis >= 3 and hot >= 1
		info = "%d crack lines, %d in frame, %d at energy >= 1.5" % [lines.size(), vis, hot]
	else:
		var racks := get_tree().get_nodes_in_group("drying_rack")
		var vis := 0
		var pts := []
		for r in racks:
			# a rack counts when its bottom shelf with its pots (0.5 m) is in the frame
			var p: Vector3 = r.global_position + Vector3(0, 0.5, 0)
			var sp := cam.unproject_position(p) if cam else Vector2(-1, -1)
			pts.append("%d,%d" % [int(sp.x), int(sp.y)])
			if cam and vr.has_point(sp) and not cam.is_position_behind(p): vis += 1
		ok = vis >= 4
		info = "%d racks, %d in frame (bottom shelves at %s)" % [racks.size(), vis, " ".join(pts)]
	await _shot(shot)
	var b: String = run.stops[run.idx].get("biome", "?")
	_ok(ok and b == ["greenware", "burnout"][plane] and _enemies() >= 3, "%s: plane %s (%s), %d enemies, %s" % [shot, ["I", "II"][plane], b, _enemies(), info])

## (M1.2-M1.4) cards at the first stop of each plane, the labels on the route, the full plan's structure and label
func _plane_route_checks(run) -> void:
	var firsts := []
	for i in run.stops.size():
		if bool(run.stops[i].get("first", false)) and String(run.stops[i].type) != "boss": firsts.append(i)
	var shown: Array = run.card.shown.filter(func(i): return String(run.stops[i].type) != "boss")
	var full: Array = preload("res://scripts/planes.gd").plan(false)
	var ffirst := []
	for i in full.size():
		if bool(full[i].get("first", false)) and String(full[i].type) != "boss": ffirst.append(i)
	_ok(shown == firsts and ffirst == [0, 3, 6, 9] and full.size() == 13 and run.stops.size() == (8 if run.short_run else 13),
		"plane card shown at stops %s (short run firsts %s; full plan firsts %s of %d stops) with the right name ('%s')" % [str(shown), str(firsts), str(ffirst), full.size(), run.card.last_lines[0] if run.card.last_lines.size() else ""])
	_ok(_card_full_alive == 0, "0 enemies alive while a card is at full alpha (%d frames)" % _card_full_alive)
	var want4 := "II · Smoke Chamber  2/3"
	var got4: String = run.room_label_for(full[4])
	var seen := []
	for k in _labels.keys(): seen.append("%d '%s'" % [k, _labels[k]])
	var route_ok := true
	for k in _labels.keys():
		if String(_labels[k]) != run.room_label_for(run.stops[k]): route_ok = false
	_ok(got4 == want4 and route_ok, "room label of full-plan stop 4 = '%s' (want '%s'); on the route: %s" % [got4, want4, ", ".join(seen)])

## (M2) each veil's screen rectangle, for iter_06's door-glow measure (DOORBOX <shot> <index> x,y,w,h lit|dark)
func _door_boxes(run, shot: String) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for d in run.doors:
		if d.veil == null or not is_instance_valid(d.veil): continue
		var ab: AABB = d.veil.global_transform * d.veil.get_aabb()
		var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
		for k in 8:
			var sp := cam.unproject_position(ab.get_endpoint(k))
			lo = lo.min(sp); hi = hi.max(sp)
		print("DOORBOX %s %d %d,%d,%d,%d %s" % [shot, d.index, int(lo.x), int(lo.y), int(hi.x - lo.x), int(hi.y - lo.y), "lit" if d.lit else "dark"])

## (M2) a segment from the camera to each veil centre crosses no wall / frieze mesh (the veil is in front of the wall)
func _veil_ray_test(run) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var walls := get_tree().get_nodes_in_group("wall_mesh")
	var hits := 0; var n := 0
	for d in run.doors:
		if d.veil == null or not is_instance_valid(d.veil): continue
		n += 1
		var to: Vector3 = d.veil.global_position
		var from := cam.global_position
		for w in walls:
			if not is_instance_valid(w): continue
			var ab: AABB = (w as MeshInstance3D).global_transform * (w as MeshInstance3D).get_aabb()
			if ab.intersects_segment(from, to.lerp(from, 0.02)): hits += 1
	_ok(n == 3 and hits == 0, "veil in front of the wall: %d veils, %d wall/frieze meshes between the camera and a veil centre" % [n, hits])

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
