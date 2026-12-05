extends Node
## Test: skin a Quaternius (CC0) Universal Base Character / Fantasy Outfit onto the UAL mannequin
## skeleton so all existing animations drive it. Renders a lineup PNG.
## xvfb-run godot --path . res://tools/qtest.tscn -- --out FILE

const MANNEQUIN := preload("res://art/chars/mannequin.glb")
const MODELS := ["res://art/chars/q/outfits/Male_Peasant.gltf", "res://art/chars/q/outfits/Female_Ranger.gltf",
	"res://art/chars/q/base/Superhero_Male_FullBody.gltf", "res://art/chars/q/outfits/Male_Ranger.gltf"]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out := "/tmp/qtest.png"
	if "--out" in a: out = a[a.find("--out") + 1]
	var sv := SubViewport.new(); sv.size = Vector2i(1600, 900); sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.16, 0.12, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.55, 0.55); env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env; sv.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, -30, 0); l.light_energy = 1.3; sv.add_child(l)
	var i := 0
	for path in MODELS:
		var man := MANNEQUIN.instantiate() as Node3D
		sv.add_child(man)
		man.position = Vector3(-2.4 + i * 1.6, 0, 0)
		var skel: Skeleton3D = man.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = man.find_children("*", "AnimationPlayer", true, false)[0]
		for mi in man.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).visible = false
		var ps: PackedScene = load(path)
		var q := ps.instantiate()
		for mi in q.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var xf := m.transform
			m.get_parent().remove_child(m)
			skel.add_child(m)
			m.owner = null
			m.transform = Transform3D.IDENTITY
			m.skeleton = NodePath("..")
		q.free()
		ap.play(["Idle_Talking", "Idle", "Sword_Idle", "Jog_Fwd"][i])
		ap.seek(0.6, true)
		i += 1
	var cam := Camera3D.new(); sv.add_child(cam)
	cam.position = Vector3(0, 1.1, 6.2); cam.fov = 32; cam.look_at(Vector3(0, 0.95, 0)); cam.current = true
	for k in 40: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png(out)
	print("QTEST_SAVED ", out)
	get_tree().quit()
