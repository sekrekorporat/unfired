extends Node3D
## Renders a character lineup (idle + action pose) for the art review. Run under a real GL:
## godot --path . res://tools/lineup.tscn -- --out DIR

var out := "/tmp"
var figs := []

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if "--out" in a: out = a[a.find("--out") + 1]
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.09, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.36, 0.4); env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true; env.glow_intensity = 0.45
	we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1.0, 0.8, 0.62); sun.light_energy = 1.0
	sun.rotation_degrees = Vector3(-50, 20, 0); sun.shadow_enabled = true; add_child(sun)
	var rim := DirectionalLight3D.new(); rim.light_color = Color(0.55, 0.6, 1.0); rim.light_energy = 0.6
	rim.rotation_degrees = Vector3(-20, 200, 0); add_child(rim)
	for n in Env.build(self, "hub", "hub", 30.0, 3): pass
	var right := Vector3(1, 0, -1).normalized()
	var kinds := ["player", "lunger", "lobber", "brute", "exploder", "elite", "ananke", "boss"]
	var xs := [-6.2, -4.6, -3.0, -1.2, 0.5, 2.1, 3.7, 6.2]
	for i in kinds.size():
		var holder := CharacterBody3D.new()   # rig reads parent velocity
		add_child(holder)
		var f: Node3D = Clay.figure(kinds[i])
		holder.add_child(f)
		holder.position = right * xs[i] + Vector3(0, 0, 0)
		f.rotation.y = deg_to_rad(45)
		figs.append(f)
	var cam := Camera3D.new(); add_child(cam)
	cam.fov = 32
	cam.position = Vector3(0, 1.4, 0) + Vector3(0, 6.0, 13.5).rotated(Vector3.UP, deg_to_rad(45))
	cam.look_at(Vector3(0, 1.4, 0))
	cam.current = true
	await _frames(40)
	await _shot("lineup_idle")
	var acts := ["attack", "lunge", "throw", "slam", "", "sweep", "", "roar"]
	for i in figs.size():
		if acts[i] != "" and figs[i].has_method("act"): figs[i].act(acts[i], 1.0)
	await _frames(16)
	await _shot("lineup_action")
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
