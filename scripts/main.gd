extends Node3D
## Main — screen manager, fixed ~50° follow camera, kiln environment + drifting embers,
## pause input. In group "main". Owns the UI layer and swaps the hub/run worlds.

# Hades-matched camera (measured from Hades 1/2 gameplay frames, 5 Dec 2026): orthographic
# projection (verticals stay vertical, no perspective lean), ~30° elevation (2:1 dimetric:
# circles on the floor read at ~0.5 height/width), yaw 45° so floor squares read as diamonds.
const CAM_PITCH := -30.0
const CAM_YAW := 45.0
const CAM_DIST := 40.0
const CAM_SIZE := 15.5
const CAM_OFF := Vector3(0, CAM_DIST * 0.5, CAM_DIST * 0.8660254)
const CAM_LERP := 8.0

var cam: Camera3D
var ui
var world: Node3D
var hub = null
var run = null
var focus: Node3D = null
var screen := "title"
var _env: Environment
var _sun: DirectionalLight3D

func cam_offset() -> Vector3:
	return CAM_OFF.rotated(Vector3.UP, deg_to_rad(CAM_YAW))

## Called by Env.build(): per-biome sky/ambient/fog/sun.
func apply_biome(b: Dictionary) -> void:
	if _env == null: return
	_env.background_color = b.fog * 0.15
	_env.ambient_light_color = b.amb
	_env.ambient_light_energy = float(b.get("amb_e", 0.5))
	_env.fog_light_color = b.fog
	_env.fog_density = float(b.get("fog_d", 0.005))
	_sun.light_color = b.sun
	_sun.light_energy = float(b.get("sun_e", 0.95))

func _ready() -> void:
	add_to_group("main")
	_build_env()
	_build_camera()
	world = Node3D.new(); world.name = "World"; add_child(world)
	ui = preload("res://scripts/ui.gd").new()
	add_child(ui)
	if _is_headless_test():
		return   # the test harness drives the flow itself (it calls boot() itself)
	boot()

## Round 4 (A3.1, QA 3 bug 1): a real boot goes through show_title(), so the workshop (floor, Ananke, braziers)
## stands behind the title menu. Before, _ready called ui.show_title() directly and the title sat on an empty void.
func boot() -> void:
	show_title()

func _is_headless_test() -> bool:
	return "--test" in OS.get_cmdline_user_args() or "--test" in OS.get_cmdline_args()

# ---------------- environment ----------------
func _build_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.035, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.32, 0.2)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.35, 0.15, 0.08)
	env.fog_density = 0.006
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.06
	we.environment = env
	add_child(we)
	_env = env
	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.light_color = Color(1.0, 0.7, 0.45)
	sun.light_energy = 0.95
	sun.rotation_degrees = Vector3(-58, 20, 0)
	sun.shadow_enabled = true
	add_child(sun)

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.rotation_degrees = Vector3(CAM_PITCH, CAM_YAW, 0)
	cam.position = cam_offset()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = CAM_SIZE
	cam.near = 0.5
	cam.far = 200.0
	add_child(cam)
	cam.current = true

func _build_embers() -> void:
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(12, 0.5, 12)
	p.direction = Vector3(0, 1, 0)
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.3; p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.03; p.scale_amount_max = 0.09
	p.color = Color(1.0, 0.55, 0.2)
	p.position = Vector3(0, 0.5, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true; m.emission = Color(1.0,0.5,0.15); m.emission_energy_multiplier = 3.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0,0.55,0.2,0.8)
	var mesh := QuadMesh.new(); mesh.size = Vector2(0.12,0.12)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mesh.material = m
	p.mesh = mesh
	add_child(p)
	p.emitting = true

func _process(dt: float) -> void:
	if focus and is_instance_valid(focus):
		var fp := focus.global_position
		# soft framing: during the boss fight lean the camera toward the Kilnwarden
		if run != null and is_instance_valid(run) and "boss" in run and run.boss != null and is_instance_valid(run.boss):
			fp = fp.lerp(run.boss.global_position, 0.38)
		elif screen == "run":
			# iter-01 eval: spawned enemies sat on the top edge of the frame. Lean a little toward
			# the pack (nearby enemies only) so the fight is on screen; the hero stays near centre.
			var sum := Vector3.ZERO; var n := 0
			for e in get_tree().get_nodes_in_group("enemy"):
				if is_instance_valid(e) and e is Node3D and (e as Node3D).global_position.distance_to(focus.global_position) < 20.0:
					sum += (e as Node3D).global_position; n += 1
			if n > 0: fp = fp.lerp(sum / n, 0.35)
		var want := fp + cam_offset()
		cam.global_position = cam.global_position.lerp(want, clamp(dt*CAM_LERP, 0, 1))

func _unhandled_input(_e: InputEvent) -> void:
	# round 3 P2a: the pause key moved to ui.gd (_handle_pause_key), which keeps running while the
	# tree is paused. Handling it here as well would toggle twice.
	pass

# ---------------- screens ----------------
func _clear_world() -> void:
	for c in world.get_children():
		c.queue_free()
	hub = null; run = null; focus = null

func show_title() -> void:
	_clear_world(); screen = "title"
	# v2.1 (sean msg 37670 "change the background"): the title sits over the workshop
	# itself (Ananke at her wheel, braziers, abyss) instead of an empty void.
	var bd := preload("res://scripts/hub.gd").new()
	world.add_child(bd)
	bd._build()
	var anchor := Node3D.new(); anchor.position = Vector3(3.5, 0, 1.0)
	world.add_child(anchor)
	focus = anchor
	cam.global_position = anchor.position + cam_offset()
	Audio.music("hub")   # SOUND 3 item 3: the title is no longer silent
	ui.show_title(self)

func show_hub() -> void:
	if ui and String(ui.get("_modal_name")) == "title": ui._close_modal()
	_clear_world()
	screen = "hub"
	hub = preload("res://scripts/hub.gd").new()
	world.add_child(hub)
	hub.enter(ui)
	hub.start_run_requested.connect(start_run)
	focus = hub.player

func start_run() -> void:
	_clear_world()
	screen = "run"
	if ui: ui.set_prompt("")   # round 3 (QA bug 3): the hub's door prompt no longer follows you into the run
	run = preload("res://scripts/run.gd").new()
	world.add_child(run)
	run.begin(run, ui)   # run builds rooms as its own children
	focus = run.player

func _on_back_to_hub() -> void:
	show_hub()
