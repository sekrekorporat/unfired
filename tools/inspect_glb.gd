extends SceneTree
## Dev helper: print the node tree + animations of a glb loaded at runtime.
## godot --headless --path . -s res://tools/inspect_glb.gd -- file.glb
func _init() -> void:
	for p in OS.get_cmdline_user_args():
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(p, st) != OK: print("FAIL ", p); continue
		var n := doc.generate_scene(st)
		print("== ", p.get_file())
		_pr(n, 0)
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			print("  anims: ", (ap as AnimationPlayer).get_animation_list().slice(0, 60))
	quit()

func _pr(n: Node, d: int) -> void:
	if d > 3: return
	var extra := ""
	if n is Skeleton3D: extra = " bones=%d e.g. %s" % [(n as Skeleton3D).get_bone_count(), [(n as Skeleton3D).get_bone_name(0), (n as Skeleton3D).find_bone("handslot.r")]]
	print("  ".repeat(d), n.name, " (", n.get_class(), ")", extra)
	for c in n.get_children(): _pr(c, d + 1)
