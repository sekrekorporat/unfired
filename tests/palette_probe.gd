extends Node3D
## Round 4 (side A, spec A2): palette probe. Renders the hub, the first combat room and the boss room for each
## palette variant in a JSON file, so palettes are compared by numbers in ONE heavy-queue run instead of one full
## test run each. Not part of the game or the test suite.
## Run (heavy: through the queue, under xvfb):
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . res://tests/palette_probe.tscn -- --test --probe VARIANTS.json --out DIR
## VARIANTS.json: [{"name": "v1", "biomes": {"kiln": {"floor": [r,g,b], ...}, "hub": {...}, "heart": {...}}}]
## A biome left out uses the shipping palette (Env.BIOMES). Colour values are [r, g, b] lists.
## Writes DIR/<room>_<name>.png and DIR/points.json (screen points of fixed floor spots, for the stats script).
var main
var out := "/tmp/probe"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	var vfile := ""
	for i in args.size():
		if args[i] == "--probe": vfile = args[i + 1]
		if args[i] == "--out": out = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out)
	var variants: Array = [{"name": "ship", "biomes": {}}]
	if vfile != "":
		variants = JSON.parse_string(FileAccess.get_file_as_string(vfile))
	RenderingServer.render_loop_enabled = false
	Juice.disabled = true
	seed(20261205)
	main = preload("res://scripts/main.gd").new()
	add_child(main)
	await get_tree().process_frame
	var pts := {}
	for v in variants:
		Env.palette_override = _decode(v.get("biomes", {}))
		var nm := String(v.name)
		# hub
		main.show_hub()
		await _wait(10); main.ui.hide_dialogue(); await _wait(50)
		pts["hub_" + nm] = _points([Vector3(-4, 0, 7), Vector3(5, 0, 7), Vector3(-9, 0, 4), Vector3(9, 0, -8), Vector3(-3, 0, -8)])
		await _shot("hub_" + nm)
		# first combat room
		main.start_run()
		var run = main.run
		run.player.test_mode = true
		run.player.invuln = 999.0
		await _wait(40)
		pts["combat_" + nm] = _points([Vector3(-3, 0, 5), Vector3(4, 0, 8), Vector3(-7, 0, -2), Vector3(6, 0, -4), Vector3(0, 0, 9)])
		await _shot("combat_" + nm)
		# boss room
		run._clear_room()
		run.idx = run.stops.size() - 1
		run._build_room("boss")
		run._start_boss()
		run.player.invuln = 999.0
		await _wait(10); main.ui.hide_dialogue()
		var boss = run.boss
		var shot_done := false
		for f in 400:
			run.player.invuln = 999.0
			await get_tree().process_frame
			if f % 30 == 0: main.ui.hide_dialogue()
			if boss != null and is_instance_valid(boss) and String(boss.state) == "wind" and f > 40:
				await _wait(3)
				shot_done = true
				break
		pts["boss_" + nm] = _points([Vector3(-5, 0, 6), Vector3(5, 0, 7), Vector3(-8, 0, -1), Vector3(8, 0, 1), Vector3(0, 0, 9)])
		if boss != null and is_instance_valid(boss):
			var r := _proj_rect(boss.global_position, 2.0, 3.6)
			pts["boss_" + nm + "_box"] = [r.position.x, r.position.y, r.size.x, r.size.y]
		await _shot("boss_" + nm)
		print("PROBE %s done (boss wind %s)" % [nm, shot_done])
		main._clear_world()
		await _wait(5)
	var f := FileAccess.open(out + "/points.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(pts))
	f.close()
	print("PROBE ALL DONE")
	get_tree().quit(0)

func _decode(b: Dictionary) -> Dictionary:
	var res := {}
	for biome in b:
		var base: Dictionary = Env.BIOMES.get(biome, Env.BIOMES["kiln"]).duplicate()
		for k in b[biome]:
			var val = b[biome][k]
			if val is Array and val.size() == 3: base[k] = Color(val[0], val[1], val[2])
			else: base[k] = val
		res[biome] = base
	return res

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _points(world: Array) -> Array:
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var res := []
	for w in world:
		var q := cam.unproject_position(w)
		res.append([int(q.x * 1920.0 / vs.x), int(q.y * 1080.0 / vs.y)])
	return res

func _proj_rect(base: Vector3, w: float, h: float) -> Rect2:
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var a := cam.unproject_position(base + Vector3(0, h, 0))
	var b := cam.unproject_position(base)
	var cx := (a.x + b.x) * 0.5
	var half := w * 0.5 * 1080.0 / cam.size
	return Rect2((cx - half) * 1920.0 / vs.x, a.y * 1080.0 / vs.y, half * 2.0, (b.y - a.y) * 1080.0 / vs.y)

func _shot(n: String) -> void:
	for i in 2: RenderingServer.force_draw(true, 0.0)
	var img := get_viewport().get_texture().get_image()
	if img != null: img.save_png("%s/%s.png" % [out, n])
