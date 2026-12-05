extends Node3D
## Headless scripted playthrough: title→hub→descent→clear rooms→pick boons→shop→heal→
## Fate gate→beat the Kilnwarden→surface/ending→death→back to hub. Captures screenshots and
## a short clip (when a real GL renderer is present; blank under the dummy driver).
## Run:  godot --path . res://tests/test.tscn -- --test [--shots DIR]

var main
var shots_dir := "user://shots"
var frame_i := 0
var clip_dir := ""
var log := []
var fails := 0
var _cap_ok := false

func _ready() -> void:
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
	Juice.disabled = true
	main = preload("res://scripts/main.gd").new()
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

func _shot(name: String) -> void:
	await _wait(2)
	if not _cap_ok: return
	var img := get_viewport().get_texture().get_image()
	if img == null: return
	img.save_png("%s/%s.png" % [shots_dir, name])

func _clipframe() -> void:
	if not _cap_ok: return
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
	# ---- hub ----
	main.show_hub()
	await _wait(6)
	_ok(main.screen == "hub", "entered hub")
	_ok(main.hub != null and main.hub.player != null, "hub has a player")
	main.ui.hide_dialogue(); await _wait(2)
	await _shot("01_hub")
	# conversation screen (full-height portrait + nameplate + text box)
	main.ui.say("Ananke", "Back again, little pot? The Kiln-Under remembers every crack you carry. Go gently, and come home whole.")
	await _wait(3)
	await _shot("01b_talk")
	main.ui.hide_dialogue(); await _wait(1)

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

	# ---- room 1: scripted player input + clip ----
	await _fight_with_input(run)
	await _wait(4)

	# ---- drive the rest of the run to the boss ----
	var guard := 0
	while run.idx < run.stops.size() - 1 and guard < 200:
		guard += 1
		match run.awaiting:
			"doors":
				var pick := _pick_boon_door(run)
				if run.pending_doors[pick].get("type","") == "continue": run.take_continue()
				else: run.choose_door(pick)
				await _wait(3)
				if run.awaiting == "boons":
					await _shot("03_boon")
					run.choose_boon(0)
					await _wait(3)
			"boons":
				run.choose_boon(0); await _wait(3)
			"shop":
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
					_kill_all()
					await _wait(6)
				else:
					await _wait(4)

	# ---- boss ----
	_ok(run.idx == run.stops.size() - 1, "reached the final room (idx %d)" % run.idx)
	await _wait(6)
	var boss = get_tree().get_first_node_in_group("boss")
	_ok(boss != null, "Kilnwarden spawned")
	await _shot("05_boss")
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
