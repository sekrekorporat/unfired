extends Node3D
## Character turntable for the art review: dollies along every figure while they cycle attacks.
## godot --path . --write-movie out.avi --fixed-fps 30 res://tools/turntable.tscn

var out := "/tmp"
var figs := []

func _ready() -> void:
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
	cam = Camera3D.new(); add_child(cam)
	# same camera as the game (scripts/main.gd): orthographic, 30° elevation, yaw 45°
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-30, 45, 0)
	cam.size = 7.0
	cam.near = 0.5; cam.far = 200.0
	cam.current = true
	set_process(true)

var cam: Camera3D
var t := 0.0
var frame := 0
var acts := ["attack", "lunge", "throw", "slam", "", "sweep", "cast", "roar"]

func _process(dt: float) -> void:
	t += dt
	frame += 1
	# slow dolly along the line, then pull back to show everyone
	var k: float = clamp(t / 7.0, 0.0, 1.0)
	var along: float = lerp(-6.0, 5.6, smoothstep(0.0, 1.0, k))
	var right := Vector3(1, 0, -1).normalized()
	var target := right * along + Vector3(0, 1.1, 0)
	cam.size = lerp(6.0, 12.0, smoothstep(0.55, 1.0, k))
	if k > 0.55: target = target.lerp(Vector3(0, 1.1, 0), smoothstep(0.55, 1.0, k))
	cam.position = target + Vector3(0, 20.0, 34.64).rotated(Vector3.UP, deg_to_rad(45))
	if frame % 45 == 20:
		for i in figs.size():
			if acts[i] != "" and figs[i].has_method("act"): figs[i].act(acts[(i + frame / 45) % acts.size()] if acts[(i + frame / 45) % acts.size()] != "" else "attack", 1.0)
	if t > 9.0: get_tree().quit()
