extends Node
## Renders the conversation portraits (art/portraits/<key>.png) from the clay rigs, on a
## transparent background. Placeholder art (procedural, free). Run under a real GL:
## xvfb-run godot --path . res://tools/portraits.tscn -- --out DIR
## then tools/portraits_fx.sh adds the ink outline + aura.

var out := "/tmp"
const KINDS := {"ananke":"ananke", "boreas":"boreas", "hephaestus":"hephaestus", "demeter":"demeter",
	"nyx":"nyx", "charon":"charon", "hades":"hades", "kilnwarden":"boss"}
const RIM := {"ananke":Color(1.0,0.8,0.4), "boreas":Color(0.55,0.85,1.0), "hephaestus":Color(1.0,0.5,0.2),
	"demeter":Color(0.6,1.0,0.45), "nyx":Color(0.7,0.5,1.0), "charon":Color(0.7,0.5,1.0), "hades":Color(1.0,0.3,0.2), "kilnwarden":Color(1.0,0.5,0.15)}

## v2.2: a different pose per speaker (sean msg 37795; eval: "same stiff pose for every god").
const POSE := {"ananke": ["Idle_Talking", 0.4], "boreas": ["Spell_Simple_Idle", 0.6], "hephaestus": ["Idle_Talking", 1.2],
	"demeter": ["Idle_Talking", 2.2], "nyx": ["Idle", 0.8], "charon": ["Idle", 1.6], "hades": ["Idle_Talking", 3.4]}

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if "--out" in a: out = a[a.find("--out") + 1]
	var only := ""
	if "--only" in a: only = a[a.find("--only") + 1]
	for key in KINDS:
		if only != "" and key != only: continue
		await _render(key)
	get_tree().quit()

func _render(key: String) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(900, 1400)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.55, 0.45, 0.5); env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env; sv.add_child(we)
	var key_l := DirectionalLight3D.new(); key_l.light_color = Color(1.0, 0.86, 0.7); key_l.light_energy = 1.3
	key_l.rotation_degrees = Vector3(-30, -35, 0); sv.add_child(key_l)
	var rim := DirectionalLight3D.new(); rim.light_color = RIM[key]; rim.light_energy = 1.6
	rim.rotation_degrees = Vector3(-15, 160, 0); sv.add_child(rim)
	var holder := CharacterBody3D.new(); sv.add_child(holder)
	var f: Node3D = Clay.figure(KINDS[key])
	holder.add_child(f)
	f.rotation.y = deg_to_rad(28)     # turned toward screen-right (the portrait stands left)
	var s: float = f.scale.y
	var cam := Camera3D.new(); sv.add_child(cam)
	cam.fov = 21
	var cy := 1.42 * s
	var d := 3.9 * s
	cam.position = Vector3(0, cy - 0.12 * s, d)
	cam.look_at(Vector3(0, cy, 0))
	cam.current = true
	if key in POSE and "loco_idle" in f: f.loco_idle = POSE[key][0]
	for i in 50: await get_tree().process_frame
	if key in POSE:
		var aps := f.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			var ap := aps[0] as AnimationPlayer
			if ap.has_animation(POSE[key][0]):
				ap.play(POSE[key][0]); ap.seek(minf(POSE[key][1], ap.current_animation_length * 0.9), true); ap.speed_scale = 0.0
		for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png("%s/%s.png" % [out, key])
	sv.queue_free()
	await get_tree().process_frame
