extends Node
## Design-sheet renderer (sean msg 37829): current clay enemies/player next to CC0 candidate models
## (KayKit Skeletons + Adventurers, CC0, loaded at runtime from _dl — not shipped in the game yet).
## xvfb-run godot --path . --fixed-fps 60 res://tools/designs.tscn -- --out DIR --kk /work/unfired/_dl/kk/x

var out := "/tmp/designs"
var kk := "/work/unfired/_dl/kk/x"
var libs := {}

# card: [file, kind, label-tint, scale, weapon R, weapon L, anim]
func _cards() -> Array:
	var S := kk + "/KayKit_Skeletons_1.1_FREE/"
	var A := kk + "/KayKit_Adventurers_2.0_FREE/Characters/gltf/"
	var SC := S + "characters/gltf/"; var SA := S + "assets/gltf/"
	return [
		["now_lunger", "clay:lunger"], ["now_lobber", "clay:lobber"], ["now_brute", "clay:brute"],
		["now_exploder", "clay:exploder"], ["now_elite", "clay:elite"], ["now_player", "clay:player"],
		["kk_lunger", SC + "Skeleton_Rogue.glb", Color(1.0, 0.55, 0.45), 1.0, SA + "Skeleton_Blade.gltf", "", "m/Melee_1H_Attack_Stab:0.35", Color(1.0, 0.35, 0.2)],
		["kk_lobber", SC + "Skeleton_Mage.glb", Color(1.0, 0.82, 0.55), 1.0, SA + "Skeleton_Staff.gltf", "", "r/Ranged_Magic_Spellcasting:0.5", Color(1.0, 0.7, 0.3)],
		["kk_brute", SC + "Skeleton_Warrior.glb", Color(0.85, 0.55, 0.42), 1.35, SA + "Skeleton_Axe.gltf", SA + "Skeleton_Shield_Large_A.gltf", "m/Melee_2H_Attack_Chop:0.35", Color(1.0, 0.45, 0.15)],
		["kk_exploder", SC + "Skeleton_Minion.glb", Color(1.0, 0.62, 0.40), 0.85, "", "", "g/Idle_B", Color(1.0, 0.55, 0.1)],
		["kk_elite", SC + "Skeleton_Warrior.glb", Color(0.62, 0.48, 0.85), 1.2, SA + "Skeleton_Blade.gltf", SA + "Skeleton_Shield_Small_A.gltf", "m/Melee_Blocking:0.3", Color(0.75, 0.5, 1.0)],
		["kk_p_rogue", A + "Rogue_Hooded.glb", Color(0.92, 0.86, 0.80), 1.0, "", "", "m/Melee_Unarmed_Idle:0.5", Color(0.4, 0.9, 1.0)],
		["kk_p_ranger", A + "Ranger.glb", Color(0.92, 0.86, 0.80), 1.0, "", "", "m/Melee_Unarmed_Idle:0.5", Color(0.4, 0.9, 1.0)],
		["kk_p_knight", A + "Knight.glb", Color(0.92, 0.86, 0.80), 1.0, "", "", "m/Melee_Unarmed_Idle:0.5", Color(0.4, 0.9, 1.0)],
		["kk_p_barbarian", A + "Barbarian.glb", Color(0.92, 0.86, 0.80), 1.0, "", "", "m/Melee_Unarmed_Idle:0.5", Color(0.4, 0.9, 1.0)],
	]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if "--out" in a: out = a[a.find("--out") + 1]
	if "--kk" in a: kk = a[a.find("--kk") + 1]
	DirAccess.make_dir_recursive_absolute(out)
	var AD := kk + "/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/Rig_Medium_"
	for pair in [["g", "General"], ["m", "CombatMelee"], ["r", "CombatRanged"]]:
		var rig := _load(AD + pair[1] + ".glb")
		if rig == null: continue
		var ap := rig.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		libs[pair[0]] = ap.get_animation_library(ap.get_animation_library_list()[0])
	for c in _cards():
		await _render(c)
	get_tree().quit()

func _load(p: String) -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(p, st) != OK: push_error("load fail " + p); return null
	return doc.generate_scene(st) as Node3D

func _glaze(root: Node, tint: Color, rim_c: Color) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var src := m.get_active_material(s)
			if not (src is BaseMaterial3D): continue
			var nm := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
			nm.albedo_color = nm.albedo_color * tint
			nm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON; nm.specular_mode = BaseMaterial3D.SPECULAR_TOON
			nm.rim_enabled = true; nm.rim = 0.6; nm.rim_tint = 0.7
			nm.roughness = 0.75
			if m.name.ends_with("_Eyes"):
				nm.emission_enabled = true; nm.emission = rim_c; nm.emission_energy_multiplier = 3.0
			nm.next_pass = Clay.ink(0.012)
			m.set_surface_override_material(s, nm)

func _attach(f: Node3D, bone: String, path: String, tint: Color, rim_c: Color) -> void:
	if path == "": return
	var sk := f.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var w := _load(path)
	if w == null: return
	var ba := BoneAttachment3D.new(); ba.bone_name = bone
	sk.add_child(ba); ba.add_child(w)
	_glaze(w, tint, rim_c)

func _render(c: Array) -> void:
	var key: String = c[0]
	var sv := SubViewport.new()
	sv.size = Vector2i(700, 1000)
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
	key_l.rotation_degrees = Vector3(-35, -35, 0); sv.add_child(key_l)
	var rim := DirectionalLight3D.new(); rim.light_energy = 1.6
	rim.rotation_degrees = Vector3(-15, 160, 0); sv.add_child(rim)
	var holder := CharacterBody3D.new(); sv.add_child(holder)
	var f: Node3D
	var h := 1.9
	if (c[1] as String).begins_with("clay:"):
		rim.light_color = Color(1.0, 0.5, 0.2)
		f = Clay.figure((c[1] as String).substr(5))
		holder.add_child(f)
		h = 1.9 * f.scale.y
	else:
		rim.light_color = c[7]
		f = _load(c[1])
		holder.add_child(f)
		f.scale = Vector3.ONE * float(c[3])
		_glaze(f, c[2], c[7])
		_attach(f, "handslot.r", c[4], c[2], c[7])
		_attach(f, "handslot.l", c[5], c[2], c[7])
		if libs.size() > 0:
			var ap := AnimationPlayer.new(); f.add_child(ap); ap.root_node = NodePath("..")
			for ln in libs: ap.add_animation_library(ln, libs[ln])
			var an: String = c[6]; var at := 0.6
			if ":" in an: at = float(an.split(":")[1]); an = an.split(":")[0]
			if ap.has_animation(an): ap.play(an); ap.seek(at, true); ap.speed_scale = 0.0
			else: push_error("no anim " + an)
		h = 2.4 * float(c[3])
	f.rotation.y = deg_to_rad(-30)
	var cam := Camera3D.new(); sv.add_child(cam)
	cam.fov = 24
	var cy := h * 0.48
	var d := h * 2.9
	cam.position = Vector3(0, cy + d * 0.42, d)      # ~23° down: a touch of the game's top-down angle
	cam.look_at(Vector3(0, cy, 0))
	cam.current = true
	for i in 40: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png("%s/%s.png" % [out, key])
	sv.queue_free()
	await get_tree().process_frame
