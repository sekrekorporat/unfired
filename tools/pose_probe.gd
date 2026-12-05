extends Node
## Round 3 dev helper (no GL needed): builds every speaker in every context pose, headless, and dumps
## the joint positions to JSON so tools/pose_probe_draw.py can draw stick figures before a real render.
##   godot --headless --path . res://tools/pose_probe.tscn -- --out /tmp/poses.json
const KINDS := {"ananke":"ananke", "boreas":"boreas", "hephaestus":"hephaestus", "demeter":"demeter",
	"nyx":"nyx", "charon":"charon", "hades":"hades", "player":"player"}
const J := ["middle_04_leaf_l","middle_04_leaf_r","pelvis","spine_02","spine_03","neck_01","Head","upperarm_l","lowerarm_l","hand_l","middle_01_l","upperarm_r","lowerarm_r","hand_r","middle_01_r","thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r"]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out := "/tmp/poses.json"
	if "--out" in a: out = a[a.find("--out") + 1]
	var res := {}
	for key in KINDS:
		for ctx in Poses.contexts(key):
			var holder := CharacterBody3D.new(); add_child(holder)
			var f: Node3D = Clay.figure(KINDS[key])
			holder.add_child(f)
			f.rotation.y = deg_to_rad(28)
			for i in 3: await get_tree().process_frame
			var mod: PoseMod = Poses.apply(f, key, ctx)
			for i in 4: await get_tree().process_frame
			var sk: Skeleton3D = f.get("skel")
			var d := {}
			# the modified pose only exists during the modifier pass: read it there
			mod.modification_processed.connect(func():
				for b in J:
					var i := sk.find_bone(b)
					var g: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
					d[b] = [g.x, g.y, g.z], CONNECT_ONE_SHOT)
			for i in 3: await get_tree().process_frame
			var props := f.find_children("Prop", "Node3D", true, false)
			if props.size() > 0:
				var p := props[0] as Node3D
				var e1: Vector3 = p.global_transform * Vector3(0, -0.45, 0)
				var e2: Vector3 = p.global_transform * Vector3(0, 0.45, 0)
				d["prop"] = [e1.x, e1.y, e1.z, e2.x, e2.y, e2.z]
			d["scale"] = f.scale.y
			res["%s/%s" % [key, ctx]] = d
			holder.queue_free()
			await get_tree().process_frame
	var fa := FileAccess.open(out, FileAccess.WRITE)
	fa.store_string(JSON.stringify(res))
	fa.close()
	print("PROBE OK ", res.size())
	get_tree().quit()
