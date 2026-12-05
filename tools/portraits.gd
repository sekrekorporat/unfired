extends Node
## Renders the conversation portraits (art/portraits/<key>.png) from the clay rigs, on a
## transparent background. Placeholder art (procedural, free). Run under a real GL:
## xvfb-run godot --path . res://tools/portraits.tscn -- --out DIR
## then tools/portraits_fx.sh adds the ink outline + aura.

var out := "/tmp"
const KINDS_ALL := {"player":"player"}
const KINDS := {"ananke":"ananke", "boreas":"boreas", "hephaestus":"hephaestus", "demeter":"demeter",
	"nyx":"nyx", "charon":"charon", "hades":"hades", "kilnwarden":"boss"}
const RIM := {"ananke":Color(1.0,0.8,0.4), "boreas":Color(0.55,0.85,1.0), "hephaestus":Color(1.0,0.5,0.2),
	"demeter":Color(0.6,1.0,0.45), "nyx":Color(0.7,0.5,1.0), "charon":Color(0.7,0.5,1.0), "hades":Color(1.0,0.3,0.2), "kilnwarden":Color(1.0,0.5,0.15), "player":Color(0.4,0.95,1.0)}

## Round 3 (sean msgs 37883 + 37934): poses by personality AND context come from scripts/poses.gd
## (Poses.LIB). <key>.png = talk; <key>_<ctx>.png = offer / upgrade / trade / reach; player_receive.png =
## the clay child raising a god's orb (boon pickup). --only <key> renders one speaker's set.

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if "--out" in a: out = a[a.find("--out") + 1]
	var only := ""
	if "--only" in a: only = a[a.find("--only") + 1]
	if "--width" in a: width = int(a[a.find("--width") + 1])
	var jobs := []
	for key in KINDS:
		var cx: Array = Poses.contexts(key)
		if cx.is_empty(): cx = ["talk"]
		for c in cx: jobs.append([key, c])
	# the boon pickup: the clay child raises the chosen god's orb, one render per god colour
	for g in Data.GODS: jobs.append(["player", "receive", g])
	# round 5 (spec 5 M1.6): the title key art, the whole clay child in its sword stance, blade inside the canvas
	jobs.append(["player", "title"])
	for j in jobs:
		if only != "" and j[0] != only: continue
		await _render(j[0], j[1], j[2] if j.size() > 2 else "")
	get_tree().quit()

## A glowing orb in the figure's left hand (raised), tinted by the god, with a small light so the
## god's colour falls on the face (Hades boon pickup energy).
func _orb(f: Node3D, gkey: String) -> void:
	var c: Color = Data.GODS[gkey].tint
	var sk: Skeleton3D = f.get("skel")
	if sk == null: return
	var hi := sk.find_bone("hand_l"); var mi := sk.find_bone("middle_01_l")
	var dir := Vector3(0.1, 0, 0)
	if hi >= 0 and mi >= 0:
		var s2r: Transform3D = f.call("_skel_to_rig")
		dir = (s2r * sk.get_bone_global_rest(mi)).origin - (s2r * sk.get_bone_global_rest(hi)).origin
	var orb := Node3D.new()
	# round 4 pass 2: energy 4.0 (core) / 1.6 (halo) clipped every god's orb to the same flat white disc (A renders), and the
	# additive halo drew a dark ring on the transparent canvas. Lower energies keep the god's hue; the halo is plain alpha.
	orb.add_child(Clay._mi(Clay._sph(0.085), Clay.glow(c.lightened(0.1), 0.35)))
	var halo := Clay._mi(Clay._sph(0.15), Clay.glow(c, 0.25))
	var hm := halo.material_override as StandardMaterial3D
	if hm:
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.albedo_color = Color(c, 0.35)
	orb.add_child(halo)
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = 2.2; l.omni_range = 1.6
	orb.add_child(l)
	f.call("attach", "hand_l", orb, dir * 1.9)

## --width N: a wider canvas for a set whose reach still touches the 1500 px edge (same height and vertical fov,
## so the figure keeps its size and the UI, which places a portrait by height and centre, shows it the same)
var width := 1500

func _render(key: String, ctx := "talk", gkey := "") -> void:
	var sv := SubViewport.new()
	# round 3: 900 -> 1500 wide (same height, same vertical fov, so the same figure size): the held-out hands of the
	# offer/upgrade/trade poses, Boreas' flung arm, the hammer and the oar were cut by the 900 px canvas edge
	sv.size = Vector2i(width, 1400)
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
	var kind: String = KINDS.get(key, KINDS_ALL.get(key, key))
	var f: Node3D = Clay.figure(kind)
	holder.add_child(f)
	f.rotation.y = deg_to_rad(28)     # turned toward screen-right (the portrait stands left)
	var s: float = f.scale.y
	var pose: Dictionary = Poses.LIB.get(key, {}).get(ctx, {})
	holder.position.y = float(pose.get("lift", 0.0)) * s
	var cam := Camera3D.new(); sv.add_child(cam)
	cam.fov = 21
	var cy := 1.42 * s
	# round 3: pulled back from 3.9 so flung arms, the hammer and the oar stay inside the canvas
	var d := 4.35 * s
	if key == "kilnwarden": d = 4.7 * s
	if key == "player" and ctx == "receive": cy = 1.55 * s; d = 4.6 * s
	if key == "player" and ctx == "title": cy = 0.86; d = 5.3   # whole figure (1.57 m) about 1130 px of 1400, feet inside
	cam.position = Vector3(0, cy - 0.12 * s, d)
	cam.look_at(Vector3(0, cy, 0))
	cam.current = true
	for i in 20: await get_tree().process_frame
	if gkey != "": _orb(f, gkey)
	if not pose.is_empty() and ctx != "title":
		Poses.apply(f, key, ctx)
	for i in 30: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var name := key if ctx == "talk" else "%s_%s" % [key, ctx]
	if gkey != "": name += "_" + gkey
	sv.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("PORTRAIT ", name)
	sv.queue_free()
	await get_tree().process_frame
