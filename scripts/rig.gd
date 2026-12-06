class_name ClayRig
extends Node3D
## ClayRig — an animated clay figure. Body = the CC0 Quaternius "Universal Animation Library"
## mannequin (skinned, 40+ mocap-style clips), re-shaded as toon clay with an ink outline and
## dressed per archetype with sculpted props (helms, weapons, pots, kiln parts) on bone
## attachments. Locomotion (idle/run) follows the parent body's velocity automatically;
## one-shots (attack, dash, hit, cast) are triggered by gameplay code via act().

const MANNEQUIN := preload("res://art/chars/mannequin.glb")
const LOOPS := ["Idle", "Jog_Fwd", "Sprint", "Walk", "Sword_Idle", "Sitting_Idle", "Idle_Talking", "Spell_Simple_Idle", "Crouch_Idle", "Walk_Formal", "Idle_Torch", "Fixing_Kneeling"]

var kind := ""
var ap: AnimationPlayer
var skel: Skeleton3D
var body_mesh: MeshInstance3D
var body_mat: StandardMaterial3D
var loco_idle := "Idle"
var loco_run := "Jog_Fwd"
var run_speed := 1.0
var _busy_until := 0.0
var _cur := ""
var dead := false
var glows: Array = []        # emissive parts (phase / wind-up pulses)
## v2.2 (sean msg 37795 "character/npc model can be better"): the player and the speaking gods wear a
## sculpted CC0 Quaternius "Universal Base Characters" body (real face, eyes, brows, hair) skinned onto
## the same UAL skeleton, so every animation still works. Enemies stay clay constructs.
const Q_BASE_M := "res://art/chars/q/base/Superhero_Male_FullBody.gltf"
const Q_BASE_F := "res://art/chars/q/base/Superhero_Female_FullBody.gltf"
const Q_FP := "res://art/chars/q/outfits/Female_Peasant.gltf"
const Q_MP := "res://art/chars/q/outfits/Male_Peasant.gltf"
const Q_FR := "res://art/chars/q/outfits/Female_Ranger.gltf"
const Q_MR := "res://art/chars/q/outfits/Male_Ranger.gltf"
const Q_KINDS := ["player", "ananke", "boreas", "hephaestus", "demeter", "nyx", "charon", "hades"]
var q_on := false
## Round 5 (spec 5 M1.2): robed standing speakers hide the sculpted legs from mid-thigh down (vertex alpha 0,
## discarded by the body / outfit / ink materials), so no knee or shin can poke through the rigid skirt as skin.
var hide_legs := false
var _body_top := 1.8
const LEG_CUT := 0.50   # share of the body height: below it the legs are hidden (0.88-0.91 m, just under the hip joint; the arms are at 1.35 m+ in the T-pose bind, so hands never cut). 0.42 left a thigh sliver between the fold ridges (ticket R render 08:22)
const ROBED := ["ananke", "boreas", "demeter", "nyx", "charon"]

func build(k: String) -> void:
	kind = k
	var inst := MANNEQUIN.instantiate()
	add_child(inst)
	ap = inst.find_children("*", "AnimationPlayer", true, false)[0]
	skel = inst.find_children("*", "Skeleton3D", true, false)[0]
	body_mesh = inst.find_children("*", "MeshInstance3D", true, false)[0]
	for a in LOOPS:
		if ap.has_animation(a):
			ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	q_on = k in Q_KINDS and ResourceLoader.exists(Q_BASE_M)
	hide_legs = q_on and k in ROBED
	match k:
		"player": _dress_player()
		"lunger": _dress_lunger()
		"lobber": _dress_lobber()
		"brute": _dress_brute()
		"elite": _dress_elite()
		"boss": _dress_boss()
		"ananke": _dress_ananke()
		"boreas", "hephaestus", "demeter", "nyx", "charon", "hades": _dress_npc(k)
		_: _skin(Clay.TERRACOTTA, 0.5)
	_play(loco_idle, 0.0)
	ap.seek(randf() * 0.8, true)

func _skin(c: Color, rim := 0.5, out_w := 0.012) -> void:
	body_mat = Clay.mat(c, rim, true, out_w)
	body_mesh.material_override = body_mat

## Swap the mannequin for a sculpted CC0 body. clay=true: the whole body in clay (the player, an
## unfired clay child with a real sculpted face); otherwise textured skin tinted by `tint`.
func _q_body(female: bool, tint: Color, hair: Array = [], hair_col := Color(0.15, 0.1, 0.08), clay := false) -> void:
	var ps: PackedScene = load(Q_BASE_F if female else Q_BASE_M)
	if ps == null: return
	body_mesh.visible = false
	var q := ps.instantiate()
	var meshes := q.find_children("*", "MeshInstance3D", true, false)
	var head_bind := Transform3D.IDENTITY
	for m in meshes:
		var sk: Skin = (m as MeshInstance3D).skin
		if sk:
			for i in sk.get_bind_count():
				if sk.get_bind_name(i) == "Head": head_bind = sk.get_bind_pose(i)
	var tops := 0.0
	for m0 in meshes:
		if (m0 as MeshInstance3D).skin: tops = maxf(tops, (m0 as MeshInstance3D).mesh.get_aabb().end.y)
	if tops > 0.0: _body_top = tops
	for m0 in meshes:
		var m := m0 as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != null and n != q:
			if n is Node3D: xf = (n as Node3D).transform * xf
			n = n.get_parent()
		m.get_parent().remove_child(m)
		m.owner = null
		if m.skin and not clay: _face_mask(m)
		_q_mats(m, tint, hair_col, clay)
		if m.skin:
			skel.add_child(m); m.transform = Transform3D.IDENTITY; m.skeleton = NodePath("..")
		else:
			_q_head(m, head_bind * xf)
	q.free()
	for h in hair:
		var hp: PackedScene = load("res://art/chars/q/hair/%s.gltf" % h)
		if hp == null: continue
		var hq := hp.instantiate()
		for m0 in hq.find_children("*", "MeshInstance3D", true, false):
			var m := m0 as MeshInstance3D
			m.get_parent().remove_child(m); m.owner = null
			_q_mats(m, tint, hair_col, clay)
			_q_head(m, head_bind * m.transform)
		hq.free()

## Round 4 (spec 4 M1.4): vertex colour R = 0 on the head, 1 below the neck (rest-pose height, from the mesh's own
## top), read by Clay.ink_face so the face gets a fine outline. Keeps bones/weights (still skinned).
func _face_mask(m: MeshInstance3D, top := -1.0, rgb_one := false) -> void:
	var src := m.mesh as ArrayMesh
	if src == null: return
	if top <= 0.0: top = src.get_aabb().end.y
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var col := PackedColorArray(); col.resize(v.size())
		for i in v.size():
			var a := 1.0
			if hide_legs and v[i].y < top * LEG_CUT: a = 0.0
			var r := 1.0 if rgb_one else 1.0 - smoothstep(top * 0.855, top * 0.885, v[i].y)
			col[i] = Color(r, 1, 1, a)
		arr[Mesh.ARRAY_COLOR] = col
		for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arr[c] = null   # glTF extra channels the materials never read (re-adding them needs their format bits)
		var fl := src.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr, [], {}, fl)
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	m.mesh = out

## Layer CC0 Quaternius outfit pieces (meshes whose name contains one of `parts`) over the body,
## tinted to the speaker's colour. Bare-skin surfaces of the outfit are hidden (the body shows).
func _q_garment(path: String, parts: Array, tint: Color) -> void:
	if not q_on: return
	var ps: PackedScene = load(path)
	if ps == null: return
	var q := ps.instantiate()
	var none := StandardMaterial3D.new()
	none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; none.albedo_color = Color(0, 0, 0, 0)
	for m0 in q.find_children("*", "MeshInstance3D", true, false):
		var m := m0 as MeshInstance3D
		var hit := false
		for pt in parts:
			if String(m.name).contains(pt): hit = true
		if not hit or m.skin == null: continue
		m.get_parent().remove_child(m); m.owner = null
		if hide_legs: _face_mask(m, _body_top, true)   # round 5: outfit legs hidden under the skirt too
		for si in m.mesh.get_surface_count():
			var src := m.get_active_material(si)
			var nm := String(src.resource_name) if src else ""
			if nm.contains("Regular"):
				m.set_surface_override_material(si, none); continue
			if src is BaseMaterial3D:
				var d := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
				d.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				d.specular_mode = BaseMaterial3D.SPECULAR_TOON
				d.rim_enabled = true; d.rim = 0.5; d.rim_tint = 0.5
				d.albedo_color = tint
				d.grow = true; d.grow_amount = 0.03   # the CC0 outfits fit a slimmer body than the hero base (round 3: 0.022 let skin poke through Boreas' shirt)
				d.next_pass = Clay.ink(0.03)
				if hide_legs:
					d.vertex_color_use_as_albedo = true
					d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; d.alpha_scissor_threshold = 0.5
					var ik := d.next_pass as StandardMaterial3D
					ik.vertex_color_use_as_albedo = true
					ik.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; ik.alpha_scissor_threshold = 0.5
				m.set_surface_override_material(si, d)
		skel.add_child(m); m.transform = Transform3D.IDENTITY; m.skeleton = NodePath("..")
	q.free()

func _q_head(m: MeshInstance3D, xf: Transform3D) -> void:
	var ba := BoneAttachment3D.new(); ba.bone_name = "Head"
	skel.add_child(ba)
	ba.add_child(m)
	m.transform = xf

func _q_mats(m: MeshInstance3D, tint: Color, hair_col: Color, clay: bool) -> void:
	for si in m.mesh.get_surface_count():
		var src := m.get_active_material(si)
		var nm := String(src.resource_name) if src else ""
		var is_hair := nm.contains("Hair")
		var is_eye := nm.contains("Eye")
		var mt: Material
		if clay and not is_eye:
			mt = body_mat if not is_hair else Clay.mat(hair_col, 0.7, false, 0.008)
		elif src is BaseMaterial3D:
			var d := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
			d.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			d.specular_mode = BaseMaterial3D.SPECULAR_TOON
			d.rim_enabled = true; d.rim = 0.45; d.rim_tint = 0.5
			if is_hair: d.albedo_color = hair_col
			elif not is_eye:
				d.albedo_color = tint
				d.next_pass = Clay.ink_face(0.008)   # round 4: thin ink on the face (no black line by the mouth)
			mt = d
			if hide_legs and not is_hair and not is_eye:
				mt = Clay.cut_body(d.albedo_texture, tint, d.next_pass)
		else:
			mt = src
		m.set_surface_override_material(si, mt)

# --- attach helpers -------------------------------------------------------
func _skel_to_rig() -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = skel
	while n != null and n != self:
		if n is Node3D: t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

## Attach `node` to `bone`; `off` is the position in rig space (mannequin units, ~1.83 tall,
## +Z forward) relative to the bone's rest position; the node keeps rig-space orientation
## `rot_deg` at rest and then follows the bone.
func attach(bone: String, node: Node3D, off := Vector3.ZERO, rot_deg := Vector3.ZERO) -> Node3D:
	var bi := skel.find_bone(bone)
	if bi < 0: add_child(node); return node
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var rest := skel.get_bone_global_rest(bi)
	var s2r := _skel_to_rig()
	var bone_rig := s2r * rest
	var want := Transform3D(Basis.from_euler(rot_deg * PI / 180.0), bone_rig.origin + off)
	var holder := Node3D.new()
	holder.transform = bone_rig.affine_inverse() * want
	ba.add_child(holder)
	holder.add_child(node)
	return node

func _part(mesh: Mesh, m: Material, pos := Vector3.ZERO, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := Clay._mi(mesh, m, pos, scl)
	mi.rotation_degrees = rot
	return mi

func _glow_part(mesh: Mesh, c: Color, e := 3.0, pos := Vector3.ZERO, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := _part(mesh, Clay.glow(c, e), pos, scl, rot)
	glows.append(mi)
	return mi

# --- archetypes -------------------------------------------------------------
func _dress_player() -> void:
	# The clay child: pale unfired clay, teal glaze sash, an ember heart and ember crown.
	scale = Vector3.ONE * 0.86
	_skin(Color(0.82, 0.66, 0.52), 0.7)
	_q_body(false, Color(0.82, 0.66, 0.52), ["Hair_SimpleParted"], Color(0.42, 0.30, 0.22), true)
	_q_garment(Q_MR, ["Body", "Bracer"], Color(0.30, 0.78, 0.80))   # teal-glazed tunic + bracers
	var glaze := Clay.mat(Color(0.16, 0.52, 0.56), 0.8)
	var dark := Clay.mat(Color(0.12, 0.10, 0.12), 0.6)
	# round 5 (spec 5 M1.6): the cyan sash box across the chest (the "flat cyan slab") is gone. A closed tunic: a
	# tunic-coloured filler inside the outfit closes the lace gaps where the clay body showed as 20+ small holes,
	# a leather belt (0.10 m) at the waist, and the short skirt gets folds in a darker glaze.
	var tunic := Clay.mat(Color(0.14, 0.50, 0.30), 0.6, false)
	attach("spine_02", _part(Clay._sph(1.0), tunic, Vector3.ZERO, Vector3(0.165, 0.2, 0.115)), Vector3(0, 0.06, 0.012))
	attach("spine_03", _part(Clay._sph(1.0), tunic, Vector3.ZERO, Vector3(0.175, 0.15, 0.12)), Vector3(0, 0.0, 0.015))
	var leather := Clay.mat(Color(0.36, 0.22, 0.13), 0.5, true, 0.006)
	attach("pelvis", _part(Clay._cyl(0.205, 0.215, 0.10, 24), leather), Vector3(0, 0.07, 0))
	attach("pelvis", _part(Clay._box(Vector3(0.07, 0.07, 0.02)), Clay.mat(Color(0.80, 0.62, 0.30), 0.9, true, 0.004)), Vector3(0, 0.07, 0.215))   # buckle
	attach("pelvis", _skirt([Vector2(0.0,0.06), Vector2(0.205,0.06), Vector2(0.25,-0.1), Vector2(0.31,-0.3), Vector2(0.0,-0.3)], Color(0.12, 0.42, 0.44), 0.8, 12, 0.10, 0.02), Vector3(0, 0.0, 0))
	# ember heart (kiln-crack in the chest)
	attach("spine_03", _glow_part(Clay._sph(0.06), Color(1.0, 0.55, 0.15), 4.0), Vector3(0.0, -0.02, 0.13))
	# ember crown: 5 flame-tongues
	for i in 5:
		var a := -0.9 + i * 0.45
		var flame := _glow_part(Clay._cyl(0.0, 0.035, 0.16, 6), Color(1.0, 0.45 + 0.1 * (i % 2), 0.12), 3.5)
		attach("Head", flame, Vector3(sin(a) * 0.1, 0.2, -cos(a) * 0.02 + 0.02), Vector3(-15 + abs(a) * 10, 0, -a * 25))
	# shard blade (dark glazed obsidian with a glowing edge)
	var blade := Node3D.new()
	blade.add_child(_part(Clay._box(Vector3(0.05, 0.05, 0.22)), dark, Vector3(0, 0, 0.0)))
	blade.add_child(_part(Clay._box(Vector3(0.18, 0.04, 0.05)), glaze, Vector3(0, 0, 0.1)))
	blade.add_child(_part(Clay._cyl(0.0, 0.07, 0.85, 4), dark, Vector3(0, 0, 0.55), Vector3(1, 1, 0.35), Vector3(90, 0, 0)))
	blade.add_child(_glow_part(Clay._cyl(0.0, 0.03, 0.8, 4), Color(0.4, 0.95, 1.0), 2.2, Vector3(0, 0.0, 0.56), Vector3(1, 1, 1.3), Vector3(90, 0, 0)))
	attach("hand_r", blade, Vector3(0.0, 0.0, 0.02))
	loco_idle = "Sword_Idle"; loco_run = "Jog_Fwd"; run_speed = 1.25

func _dress_lunger() -> void:
	scale = Vector3(0.66, 0.78, 0.66)
	# round 3 (MUST 3): pale ash slip body so it reads against the red-brown floor; dark red = accents only.
	# The combat key light is strongly red (measured on 02_combat: R x1.03, G x0.30, B x0.26), so a neutral grey
	# albedo rendered pink (160,87,87) on a (136,65,66) floor, dE 9. The albedo is pre-compensated toward cyan so
	# it RENDERS as neutral ash (~142,141,140, dE ~40 by the same transfer).
	_skin(Color(0.55, 0.95, 1.0), 0.8)
	var m := Clay.mat(Color(0.50, 0.15, 0.13), 0.5)
	var shaft := Clay.mat(Color(0.14, 0.12, 0.13), 0.4)   # the spear crosses the torso: charcoal, not floor red
	var bonec := Clay.mat(Color(0.86, 0.78, 0.64), 0.5)
	# crested spike helm
	attach("Head", _part(Clay._cyl(0.0, 0.16, 0.42, 8), m), Vector3(0, 0.2, -0.02), Vector3(-20, 0, 0))
	for i in 3:
		attach("Head", _part(Clay._cyl(0.0, 0.04, 0.2, 5), bonec), Vector3(0, 0.17 - i * 0.06, -0.12 - i * 0.04), Vector3(-70, 0, 0))
	# glowing eye slit
	attach("Head", _glow_part(Clay._box(Vector3(0.16, 0.025, 0.02)), Color(1.0, 0.35, 0.1), 3.0), Vector3(0, 0.07, 0.12))
	# spear
	var spear := Node3D.new()
	spear.add_child(_part(Clay._cyl(0.02, 0.02, 1.5, 6), shaft, Vector3(0, 0, 0.25), Vector3.ONE, Vector3(90, 0, 0)))
	spear.add_child(_part(Clay._cyl(0.0, 0.07, 0.32, 4), bonec, Vector3(0, 0, 1.12), Vector3.ONE, Vector3(90, 0, 0)))
	attach("hand_r", spear, Vector3(0, 0, 0))
	loco_idle = "Crouch_Idle"; loco_run = "Sprint"; run_speed = 1.1

func _dress_lobber() -> void:
	scale = Vector3(0.8, 0.72, 0.8)
	_skin(Color(0.70, 0.45, 0.22), 0.5)
	var m := Clay.mat(Color(0.56, 0.33, 0.16), 0.55)
	var band := Clay.mat(Color(0.12, 0.08, 0.06), 0.4)
	# jar-head (pot worn as a helm) with a dark painted band
	attach("Head", Clay.pot(Clay.BELLY, m, Vector3(0.36, 0.36, 0.36)), Vector3(0, -0.06, 0))
	attach("Head", _part(Clay._cyl(0.185, 0.185, 0.04, 16), band), Vector3(0, 0.15, 0))
	attach("Head", _glow_part(Clay._sph(0.035), Color(1.0, 0.7, 0.2), 4.0), Vector3(-0.06, 0.1, 0.17))
	attach("Head", _glow_part(Clay._sph(0.035), Color(1.0, 0.7, 0.2), 4.0), Vector3(0.06, 0.1, 0.17))
	# amphora of molten slip on its back
	attach("spine_03", Clay.pot(Clay.AMPHORA, m, Vector3(0.6, 0.6, 0.6)), Vector3(0, -0.35, -0.3), Vector3(-15, 0, 0))
	attach("spine_03", _glow_part(Clay._cyl(0.06, 0.06, 0.02, 10), Color(1.0, 0.5, 0.1), 3.0), Vector3(0, 0.36, -0.42))
	# held pot to throw
	attach("hand_r", Clay.pot(Clay.BELLY, m, Vector3(0.22, 0.22, 0.22)), Vector3(0, -0.05, 0.08))
	loco_idle = "Spell_Simple_Idle"; loco_run = "Walk"; run_speed = 1.3

func _dress_brute() -> void:
	scale = Vector3(1.2, 1.0, 1.15)
	# round 3 (MUST 3): light basalt blue-grey (was dark red-brown, dE 8 against the floor)
	_skin(Color(0.45, 0.80, 1.0), 0.45, 0.016)   # round 3: renders blue-grey basalt under the red key light (see lunger)
	var m := Clay.mat(Color(0.30, 0.33, 0.42), 0.45, true, 0.02)
	var stone := Clay.mat(Color(0.66, 0.63, 0.60), 0.4, true, 0.02)
	# pauldrons
	attach("clavicle_l", _part(Clay._sph(0.2), m, Vector3.ZERO, Vector3(1.1, 0.7, 1.1)), Vector3(0.1, 0.08, 0))
	attach("clavicle_r", _part(Clay._sph(0.2), m, Vector3.ZERO, Vector3(1.1, 0.7, 1.1)), Vector3(-0.1, 0.08, 0))
	# horned helm
	attach("Head", _part(Clay._sph(0.16), m, Vector3.ZERO, Vector3(1.05, 0.9, 1.05)), Vector3(0, 0.07, 0))
	attach("Head", _part(Clay._cyl(0.0, 0.06, 0.35, 6), stone, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, 60)), Vector3(0.22, 0.17, 0))
	attach("Head", _part(Clay._cyl(0.0, 0.06, 0.35, 6), stone, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, -60)), Vector3(-0.22, 0.17, 0))
	attach("Head", _glow_part(Clay._box(Vector3(0.2, 0.03, 0.02)), Color(1.0, 0.3, 0.08), 3.0), Vector3(0, 0.06, 0.16))
	# kiln-brick maul
	var maul := Node3D.new()
	maul.add_child(_part(Clay._cyl(0.035, 0.035, 1.0, 6), m, Vector3(0, 0, 0.3), Vector3.ONE, Vector3(90, 0, 0)))
	maul.add_child(_part(Clay._box(Vector3(0.34, 0.3, 0.44)), stone, Vector3(0, 0, 0.82)))
	maul.add_child(_glow_part(Clay._box(Vector3(0.36, 0.04, 0.3)), Color(1.0, 0.4, 0.1), 2.0, Vector3(0, 0, 0.82)))
	attach("hand_r", maul, Vector3(0, 0, 0))
	loco_idle = "Sword_Idle"; loco_run = "Walk"; run_speed = 1.4

func _dress_elite() -> void:
	scale = Vector3(1.25, 1.08, 1.2)
	_skin(Color(0.70, 0.55, 1.0), 0.7, 0.016)   # round 3: violet kept; pre-compensated for the red key light (see lunger)
	var shell := Clay.mat(Color(0.32, 0.22, 0.46), 0.8, true, 0.02)
	var gold := Clay.mat(Color(0.9, 0.68, 0.28), 0.9, true, 0.012)
	attach("clavicle_l", _part(Clay._sph(0.22), shell, Vector3.ZERO, Vector3(1.2, 0.75, 1.2)), Vector3(0.1, 0.1, 0))
	attach("clavicle_r", _part(Clay._sph(0.22), shell, Vector3.ZERO, Vector3(1.2, 0.75, 1.2)), Vector3(-0.1, 0.1, 0))
	attach("spine_03", _part(Clay._box(Vector3(0.5, 0.06, 0.34)), gold), Vector3(0, 0.05, 0.0))
	# crown of fired spikes
	for i in 5:
		var a := -0.8 + i * 0.4
		attach("Head", _part(Clay._cyl(0.0, 0.04, 0.22, 5), gold), Vector3(sin(a) * 0.12, 0.2, cos(a) * 0.03), Vector3(0, 0, -a * 30))
	attach("Head", _glow_part(Clay._box(Vector3(0.2, 0.03, 0.02)), Color(0.75, 0.4, 1.0), 3.5), Vector3(0, 0.06, 0.16))
	# shield + glaive
	attach("lowerarm_l", _part(Clay._cyl(0.32, 0.32, 0.06, 12), shell, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, 90)), Vector3(0.12, 0, 0.1))
	attach("lowerarm_l", _glow_part(Clay._cyl(0.1, 0.1, 0.07, 10), Color(0.75, 0.4, 1.0), 2.5, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, 90)), Vector3(0.13, 0, 0.1))
	var gl := Node3D.new()
	gl.add_child(_part(Clay._cyl(0.03, 0.03, 1.4, 6), shell, Vector3(0, 0, 0.3), Vector3.ONE, Vector3(90, 0, 0)))
	gl.add_child(_part(Clay._cyl(0.0, 0.12, 0.5, 4), gold, Vector3(0, 0, 1.2), Vector3(1, 1, 0.3), Vector3(90, 0, 0)))
	attach("hand_r", gl)
	loco_idle = "Sword_Idle"; loco_run = "Walk"; run_speed = 1.3

func _dress_boss() -> void:
	# The Kilnwarden: a towering basalt-clay warden with a live kiln for a torso.
	scale = Vector3.ONE * 2.35
	_skin(Color(0.48, 0.45, 0.48), 0.55, 0.01)   # round 3: basalt grey so the warden reads against the dark heart floor
	var m := Clay.mat(Color(0.30, 0.27, 0.30), 0.5, true, 0.012)
	var brick := Clay.mat(Color(0.55, 0.24, 0.15), 0.5, true, 0.012)
	# kiln torso (urn shell) with a glowing firing-mouth
	attach("spine_02", Clay.pot(Clay.URN, brick, Vector3(0.3, 0.27, 0.27)), Vector3(0, -0.22, 0))
	attach("spine_02", _glow_part(Clay._sph(0.11), Color(1.0, 0.5, 0.1), 5.0, Vector3.ZERO, Vector3(1.2, 1.0, 0.5)), Vector3(0, 0.06, 0.22))
	attach("spine_02", _part(Clay._box(Vector3(0.34, 0.04, 0.05)), m), Vector3(0, 0.17, 0.24))
	# chimney crown
	for i in 3:
		var x := (i - 1) * 0.11
		attach("Head", _part(Clay._cyl(0.045, 0.06, 0.28 - abs(x), 8), brick), Vector3(x, 0.24 - abs(x) * 0.5, -0.02))
		attach("Head", _glow_part(Clay._cyl(0.035, 0.035, 0.02, 8), Color(1.0, 0.6, 0.15), 4.0), Vector3(x, 0.38 - abs(x) * 1.0, -0.02))
	# mask face
	attach("Head", _part(Clay._sph(0.14), brick, Vector3.ZERO, Vector3(1.0, 1.15, 0.55)), Vector3(0, 0.06, 0.08))
	attach("Head", _glow_part(Clay._box(Vector3(0.05, 0.02, 0.02)), Color(1.0, 0.8, 0.3), 5.0), Vector3(-0.05, 0.08, 0.16))
	attach("Head", _glow_part(Clay._box(Vector3(0.05, 0.02, 0.02)), Color(1.0, 0.8, 0.3), 5.0), Vector3(0.05, 0.08, 0.16))
	# great clay gauntlets
	attach("hand_l", _part(Clay._sph(0.13), m, Vector3.ZERO, Vector3(1.0, 0.9, 1.2)), Vector3(0, -0.03, 0.04))
	attach("hand_r", _part(Clay._sph(0.13), m, Vector3.ZERO, Vector3(1.0, 0.9, 1.2)), Vector3(0, -0.03, 0.04))
	attach("lowerarm_l", _glow_part(Clay._box(Vector3(0.2, 0.02, 0.1)), Color(1.0, 0.45, 0.1), 3.0), Vector3(0.1, 0.0, 0.05))
	attach("lowerarm_r", _glow_part(Clay._box(Vector3(0.2, 0.02, 0.1)), Color(1.0, 0.45, 0.1), 3.0), Vector3(-0.1, 0.0, 0.05))
	attach("clavicle_l", _part(Clay._sph(0.15), brick, Vector3.ZERO, Vector3(1.3, 0.8, 1.2)), Vector3(0.12, 0.08, 0))
	attach("clavicle_r", _part(Clay._sph(0.15), brick, Vector3.ZERO, Vector3(1.3, 0.8, 1.2)), Vector3(-0.12, 0.08, 0))
	loco_idle = "Sword_Idle"; loco_run = "Walk"; run_speed = 0.9
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18); l.light_energy = 2.0; l.omni_range = 5.0
	attach("spine_02", l, Vector3(0, 0.1, 0.5))

func _dress_ananke() -> void:
	# Ananke, the Potter: tall robed figure, indigo glaze robe, gold thread, veiled hood.
	scale = Vector3.ONE * 0.98
	_skin(Color(0.78, 0.70, 0.60), 0.6)
	_q_body(true, Color(0.95, 0.90, 0.86), ["Hair_Long"], Color(0.86, 0.84, 0.80))
	var robe := Clay.mat(Color(0.20, 0.16, 0.36), 0.75)
	var gold := Clay.mat(Color(0.92, 0.72, 0.32), 0.9)
	attach("pelvis", _skirt([Vector2(0.0,0.12), Vector2(0.2,0.12), Vector2(0.32,-0.3), Vector2(0.46,-0.9), Vector2(0.5,-1.0), Vector2(0.0,-1.0)], Color(0.20, 0.16, 0.36)), Vector3(0, 0, 0))
	var band := _part(TorusMesh.new(), gold); (band.mesh as TorusMesh).inner_radius = 0.463; (band.mesh as TorusMesh).outer_radius = 0.487
	attach("pelvis", band, Vector3(0, -0.84, 0))
	if not hide_legs: _leg_cloth(robe)   # round 3: knees poked through her skirt as skin patches (round 5: legs hidden)
	if not q_on: attach("Head", Clay.pot([Vector2(0.0,0.3), Vector2(0.1,0.29), Vector2(0.17,0.2), Vector2(0.19,0.0), Vector2(0.2,-0.2), Vector2(0.0,-0.2)], robe, Vector3(1.12, 1.08, 1.0)), Vector3(0, 0.0, -0.13))
	_eyes(Color(1.0, 0.85, 0.45), 3.0)
	attach("Head", _halo(0.2, Color(1.0, 0.82, 0.4), 2.0), Vector3(0, 0.22, -0.04), Vector3(-75, 0, 0))
	if not q_on: attach("spine_03", _part(Clay._box(Vector3(0.44, 0.05, 0.3)), gold), Vector3(0, 0.08, 0))
	_q_garment(Q_FP, ["Body"], Color(0.42, 0.36, 0.78))
	loco_idle = "Idle_Talking"; loco_run = "Walk_Formal"


## v2.1: gods, Charon and Hades for conversation portraits (placeholder clay sculpts, all
## procedural; distinct colour + silhouette prop per speaker).
## Round 4 (spec 4 M1.1): the cloth follows the leg. Round 3 offset each box +Y in RIG space from its joint, i.e.
## UP: the thigh box stood in the torso (the flat panel behind Nyx and Charon, the two slabs on Hades' lap, Ananke's
## hip blocks) and the calf box sat on the thigh. Now one tapered round tube per segment, joint to joint along the
## bone, plus a round knee: inside the skirt when standing (thigh r 0.095 vs skirt r ~0.23 at the hip), and it only
## shows when a leg leaves the skirt (seated Hades, a long stride).
func _leg_cloth(robe: Material) -> void:
	var s2r := _skel_to_rig()
	for sd in ["l", "r"]:
		# round 4 pass 2: thicker (the 0.095 / 0.078 tubes left the outer knee skin showing through the skirts as a slit)
		for sg in [["thigh_" + sd, "calf_" + sd, 0.125, 0.105], ["calf_" + sd, "foot_" + sd, 0.105, 0.08]]:
			var a := skel.find_bone(sg[0]); var b := skel.find_bone(sg[1])
			if a < 0 or b < 0: continue
			var pa: Vector3 = (s2r * skel.get_bone_global_rest(a)).origin
			var pb: Vector3 = (s2r * skel.get_bone_global_rest(b)).origin
			var seg: Vector3 = pb - pa
			# CylinderMesh: top_radius at +Y -> +Y points back up the segment (wide end at the upper joint)
			var tube := _part(Clay._cyl(sg[2], sg[3], seg.length() * 1.02, 16), robe)
			tube.basis = Basis(Quaternion(Vector3.UP, (-seg).normalized()))
			attach(sg[0], tube, seg * 0.5)
		attach("calf_" + sd, _part(Clay._sph(0.11), robe), Vector3.ZERO)   # round knee (no seam when the leg bends)

## Round 4 (spec 4 M1.1): Hades seated: one draped lap piece over both thighs (rounded, two folds) instead of the two
## flat slabs. It rides on the left thigh (both thighs move together in Sitting_Idle) and spans to the right one.
## Rest pose: the thigh points down (-Y), so rest +Z (front) is the top of the lap when he sits.
func _lap(robe: Material, fold: Material) -> void:
	var s2r := _skel_to_rig()
	var a := skel.find_bone("thigh_l"); var b := skel.find_bone("calf_l"); var r := skel.find_bone("thigh_r")
	if a < 0 or b < 0 or r < 0: return
	var pa: Vector3 = (s2r * skel.get_bone_global_rest(a)).origin
	var pb: Vector3 = (s2r * skel.get_bone_global_rest(b)).origin
	var pr: Vector3 = (s2r * skel.get_bone_global_rest(r)).origin
	var mid: Vector3 = (pb - pa) * 0.5 + (pr - pa) * 0.5   # between both thighs, half way to the knee
	var L: float = (pb - pa).length()
	attach("thigh_l", _part(Clay._sph(1.0), robe, Vector3.ZERO, Vector3(0.22, L * 0.56, 0.115)), mid + Vector3(0, 0.0, 0.012))
	for x in [-0.07, 0.065]:   # two folds running down the lap
		attach("thigh_l", _part(Clay._cyl(0.016, 0.022, L * 0.8, 10), fold), mid + Vector3(x, -0.02, 0.118))

## Round 5 (spec 5 M1.1/M1.3): a skirt with folds. The lathe profile (radius, height; walked like Clay.lathe) gets
## `folds` ridges around (every 360/folds deg; 12 -> 6 on the visible half), growing from 0 at the waist to `amp` of
## the radius at the hem, ridges one tone and valleys `shade` darker (vertex colour), an uneven hem (+-hem_jit m) and
## NO ink pass (round 4's black slashes were the outline catching the inner edges and the leg tubes).
func _skirt(profile: Array, col: Color, rim := 0.75, folds := 12, amp := 0.09, hem_jit := 0.035, shade := 0.18, seg := 96) -> MeshInstance3D:
	var pr := PackedVector2Array(profile)
	if pr.size() > 1 and pr[pr.size() - 1].y < pr[0].y: pr.reverse()
	var ytop := pr[pr.size() - 1].y; var ybot := pr[0].y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var ph := 0.7
	for i in pr.size() - 1:
		var a := pr[i]; var b := pr[i + 1]
		for sgi in seg:
			var t0 := TAU * float(sgi) / seg
			var t1 := TAU * float(sgi + 1) / seg
			var q := []
			for pt in [[a, t0], [a, t1], [b, t0], [b, t1]]:
				var v: Vector2 = pt[0]; var t: float = pt[1]
				var k := clampf((ytop - v.y) / max(ytop - ybot, 0.01), 0.0, 1.0)   # 0 waist .. 1 hem
				var w := cos(folds * t + ph)
				var r := v.x * (1.0 + amp * k * w) if v.x > 0.03 else v.x
				var y := v.y
				if k > 0.9 and v.x > 0.03: y += hem_jit * (0.6 * sin(3.0 * t + 1.3) + 0.4 * sin(7.0 * t + 0.4))
				var c := 1.0 - shade * k * (0.5 - 0.5 * w)
				q.append([Vector3(cos(t) * r, y, sin(t) * r), Color(c, c, c, 1)])
			for idx in [0, 1, 2, 1, 3, 2]:
				st.set_color(q[idx][1]); st.add_vertex(q[idx][0])
	st.generate_normals()
	var m := Clay.mat(col, rim, false)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return Clay._mi(st.commit(), m)

## Round 5 (spec 5 M1.4): a halo ring (inner 74 % open) instead of a filled disc.
func _halo(r: float, c: Color, e: float) -> MeshInstance3D:
	var t := TorusMesh.new(); t.inner_radius = r * 0.74; t.outer_radius = r; t.rings = 48; t.ring_segments = 10
	var mi := _part(t, Clay.glow(c, e))
	glows.append(mi)
	return mi

func _robe(robe: Material, trim: Material, flare := 0.46, hood := true) -> void:
	var rc: Color = (robe as StandardMaterial3D).albedo_color
	attach("pelvis", _skirt([Vector2(0.0,0.12), Vector2(0.2,0.12), Vector2(0.3,-0.3), Vector2(flare,-0.9), Vector2(flare+0.04,-1.0), Vector2(0.0,-1.0)], rc), Vector3(0, 0, 0))
	# round 5: the trim band became a thin gold line just above the uneven hem (a flat 20-sided ring cut the folds)
	var band := _part(TorusMesh.new(), trim); (band.mesh as TorusMesh).inner_radius = flare * 1.005; (band.mesh as TorusMesh).outer_radius = flare * 1.005 + 0.022
	attach("pelvis", band, Vector3(0, -0.84, 0))
	# round 3: the rigid skirt cannot follow a stride or a seat, so knees and shins poked through it as skin
	# patches (Ananke, Boreas) and Hades' thighs came out bare when seated: robe-coloured cloth on each leg.
	# Round 5: standing robed speakers hide their legs instead (hide_legs); only seated Hades keeps the leg cloth.
	if not hide_legs: _leg_cloth(robe)
	if not q_on:   # the sculpted bodies wear a CC0 outfit top instead
		attach("spine_03", Clay.pot([Vector2(0.0,0.16), Vector2(0.17,0.15), Vector2(0.24,0.0), Vector2(0.2,-0.25), Vector2(0.0,-0.25)], robe), Vector3(0, 0.0, 0))
		attach("spine_03", _part(Clay._box(Vector3(0.46, 0.05, 0.3)), trim), Vector3(0, 0.1, 0))
	if hood and not q_on:   # set back so the face shows in close-ups
		attach("Head", Clay.pot([Vector2(0.0,0.3), Vector2(0.1,0.29), Vector2(0.17,0.2), Vector2(0.19,0.0), Vector2(0.2,-0.2), Vector2(0.0,-0.2)], robe, Vector3(1.12, 1.08, 1.0)), Vector3(0, 0.0, -0.13))

func _eyes(c: Color, e := 3.0, y := 0.1, z := 0.11, sep := 0.042) -> void:
	if q_on: return   # the sculpted body has a real face
	attach("Head", _glow_part(Clay._sph(0.017), c, e, Vector3.ZERO, Vector3(1.3, 0.8, 0.6)), Vector3(-sep, y, z))
	attach("Head", _glow_part(Clay._sph(0.017), c, e, Vector3.ZERO, Vector3(1.3, 0.8, 0.6)), Vector3(sep, y, z))
	# v2.1 iter 2: sculpted brows, nose and mouth so portrait faces aren't blank
	var ink := Clay.mat(Color(0.16, 0.10, 0.10), 0.3)
	var skin_col: Color = body_mat.albedo_color if body_mat else Color(0.8, 0.65, 0.55)
	attach("Head", _part(Clay._box(Vector3(0.05, 0.011, 0.014)), ink), Vector3(-sep - 0.003, y + 0.03, z - 0.004), Vector3(0, 0, -10))
	attach("Head", _part(Clay._box(Vector3(0.05, 0.011, 0.014)), ink), Vector3(sep + 0.003, y + 0.03, z - 0.004), Vector3(0, 0, 10))
	attach("Head", _part(Clay._sph(0.014), Clay.mat(skin_col.darkened(0.15), 0.6), Vector3.ZERO, Vector3(0.8, 1.25, 1.0)), Vector3(0, y - 0.033, z))
	attach("Head", _part(Clay._box(Vector3(0.048, 0.009, 0.012)), Clay.mat(Color(0.35, 0.12, 0.12), 0.4)), Vector3(0, y - 0.066, z - 0.008))

func _dress_npc(k: String) -> void:
	loco_idle = "Idle_Talking"; loco_run = "Walk_Formal"
	match k:
		"boreas":
			_skin(Color(0.70, 0.80, 0.88), 0.8)
			# Hair_Buzzed under Hair_Long covers the crown (Hair_Long alone left a bare band above the brow; spec 3 P1 c)
			_q_body(false, Color(0.80, 0.90, 1.0), ["Hair_Buzzed", "Hair_Long", "Hair_Beard"], Color(0.88, 0.93, 1.0))
			var robe := Clay.mat(Color(0.30, 0.50, 0.70), 0.8); var trim := Clay.mat(Color(0.92, 0.96, 1.0), 0.9)
			_robe(robe, trim, 0.5, false)
			_q_garment(Q_MP, ["Body"], Color(0.62, 0.80, 1.0))
			for i in 7:   # crown of ice
				var a := -1.2 + i * 0.4
				attach("Head", _glow_part(Clay._cyl(0.0, 0.035, 0.22 - abs(a) * 0.06, 5), Color(0.6, 0.9, 1.0), 2.5), Vector3(sin(a) * 0.12, 0.2, -cos(a) * 0.05), Vector3(-10, 0, -a * 22))
			if not q_on: attach("Head", _part(Clay._sph(0.11), trim, Vector3.ZERO, Vector3(0.74, 0.62, 0.45)), Vector3(0, -0.035, 0.065))   # frost beard
			_eyes(Color(0.6, 0.95, 1.0), 4.0)
			var ring := _halo(0.36, Color(0.7, 0.92, 1.0), 1.4)
			attach("spine_03", ring, Vector3(0, 0.1, -0.12), Vector3(80, 0, 0))
		"hephaestus":
			scale = Vector3.ONE * 1.08
			_skin(Color(0.45, 0.30, 0.22), 0.5)
			_q_body(false, Color(0.78, 0.62, 0.52), ["Hair_Buzzed", "Hair_Beard"], Color(0.14, 0.09, 0.07))
			var lea := Clay.mat(Color(0.36, 0.20, 0.12), 0.5); var bron := Clay.mat(Color(0.75, 0.50, 0.25), 0.9)
			attach("pelvis", Clay.pot([Vector2(0.0,0.12), Vector2(0.22,0.12), Vector2(0.3,-0.3), Vector2(0.34,-0.55), Vector2(0.0,-0.55)], lea), Vector3.ZERO)
			# round 3 (spec P1 repair b): the flat leather bib read as a rectangular slab on his chest; now a bare
			# smith's chest with one diagonal leather strap (the waist apron and bracers stay)
			if not q_on: attach("spine_02", _part(Clay._box(Vector3(0.36, 0.5, 0.06)), lea), Vector3(0, 0.0, 0.14))
			else: attach("spine_03", _part(Clay._box(Vector3(0.055, 0.62, 0.025)), lea), Vector3(0.0, -0.08, 0.135), Vector3(0, 0, 38))
			if not q_on: attach("spine_03", _part(Clay._box(Vector3(0.62, 0.08, 0.32)), bron), Vector3(0, 0.12, 0))
			_q_garment(Q_MR, ["Bracer", "Belt_1"], Color(0.80, 0.55, 0.35))
			if not q_on: attach("Head", _part(Clay._sph(0.13), Clay.mat(Color(0.14, 0.09, 0.07), 0.4), Vector3.ZERO, Vector3(0.66, 0.55, 0.42)), Vector3(0, -0.04, 0.065))  # beard
			_eyes(Color(1.0, 0.6, 0.2), 4.0)
			var ham := Node3D.new(); ham.name = "Prop"   # round 3: long enough to lean on (head on the ground)
			ham.add_child(_part(Clay._cyl(0.03, 0.03, 0.85, 8), lea, Vector3(0, 0, 0.0)))
			ham.add_child(_part(Clay._box(Vector3(0.28, 0.15, 0.15)), Clay.mat(Color(0.2, 0.18, 0.2), 0.7), Vector3(0, 0.42, 0)))
			ham.add_child(_glow_part(Clay._box(Vector3(0.29, 0.03, 0.16)), Color(1.0, 0.5, 0.15), 3.0, Vector3(0, 0.42, 0)))
			attach("hand_r", ham, Vector3(0, 0, 0.02))
		"demeter":
			_skin(Color(0.80, 0.68, 0.55), 0.6)
			_q_body(true, Color(1.0, 0.92, 0.84), ["Hair_Buns"], Color(0.70, 0.52, 0.22))
			var robe := Clay.mat(Color(0.30, 0.48, 0.22), 0.75); var gold := Clay.mat(Color(0.92, 0.76, 0.35), 0.9)
			_robe(robe, gold, 0.48, true)
			_q_garment(Q_FP, ["Body"], Color(0.62, 0.90, 0.48))
			_eyes(Color(0.15, 0.3, 0.1), 1.0)
			for i in 9:   # wheat crown
				var a := -1.3 + i * 0.325
				attach("Head", _part(Clay._cyl(0.012, 0.02, 0.22, 5), gold), Vector3(sin(a) * 0.13, 0.22, -cos(a) * 0.06), Vector3(-12, 0, -a * 20))
			# round 4 (spec 4 M1.3): a wheat sheaf (was one flat pale-green disc): 7 fanned stalks, a straw tie where the
			# hand holds it (prop +Y = ears; the poses grip about 0.1 below the centre) and 7 golden ears on top
			var sheaf := Node3D.new(); sheaf.name = "Prop"
			var stalk := Clay.mat(Color(0.72, 0.60, 0.28), 0.6, true, 0.006)
			var ear := Clay.mat(Color(0.95, 0.78, 0.36), 0.8, true, 0.006)
			for i in 7:   # each stalk turns about the tie: fanned out sideways (Z) and a little front/back (X)
				var t := (i - 3) / 3.0
				var piv := Node3D.new()
				piv.position = Vector3(t * 0.012, 0.1, ((i % 2) - 0.5) * 0.016)
				piv.rotation_degrees = Vector3(((i % 2) - 0.5) * 8.0, 0, -t * 11.0)
				piv.add_child(_part(Clay._cyl(0.007, 0.009, 0.55, 6), stalk, Vector3(0, 0.075, 0)))
				piv.add_child(_part(Clay._sph(0.022), ear, Vector3(0, 0.40, 0), Vector3(0.8, 2.6, 0.8)))
				sheaf.add_child(piv)
			sheaf.add_child(_part(Clay._cyl(0.04, 0.042, 0.035, 12), Clay.mat(Color(0.55, 0.36, 0.18), 0.5, true, 0.006), Vector3(0, 0.1, 0)))
			attach("hand_r", sheaf, Vector3(0, 0, 0.02))
		"nyx":
			scale = Vector3.ONE * 1.02
			_skin(Color(0.55, 0.50, 0.68), 0.8)
			_q_body(true, Color(0.80, 0.76, 0.92), ["Hair_Long"], Color(0.10, 0.07, 0.16))
			var robe := Clay.mat(Color(0.12, 0.08, 0.20), 0.8); var trim := Clay.mat(Color(0.55, 0.40, 0.85), 0.9)
			_robe(robe, trim, 0.58, true)
			_q_garment(Q_FP, ["Body"], Color(0.40, 0.28, 0.62)); _q_garment(Q_FR, ["Pauldron"], Color(0.55, 0.42, 0.85))
			_eyes(Color(0.85, 0.75, 1.0), 4.0)
			attach("Head", _halo(0.24, Color(0.75, 0.6, 1.0), 2.2), Vector3(0, 0.2, -0.08), Vector3(-75, 0, 0))
			# stars sewn into the hem, ON the skirt surface (round 4, spec 4 M1.4: round 3 put them inside the skirt
			# at 0.3-0.42 m, so only the front one poked out at the hip as a lone white dot in every Nyx portrait)
			for i in 12:
				var a := i * TAU / 12.0 + 0.2
				var y := -0.72 - (i % 3) * 0.07
				var rr := 0.3 + 0.28 * (-0.3 - y) / 0.6 + 0.004
				attach("pelvis", _glow_part(Clay._sph(0.014), Color(0.9, 0.85, 1.0), 3.0), Vector3(sin(a) * rr, y, cos(a) * rr))
		"charon":
			scale = Vector3.ONE * 1.06
			_skin(Color(0.30, 0.24, 0.36), 0.6)
			_q_body(false, Color(0.62, 0.56, 0.70), ["Hair_Buzzed"], Color(0.20, 0.18, 0.24))
			var robe := Clay.mat(Color(0.18, 0.12, 0.26), 0.7); var trim := Clay.mat(Color(0.75, 0.62, 0.30), 0.8)
			_robe(robe, trim, 0.5, not q_on)
			_q_garment(Q_MP, ["Body"], Color(0.36, 0.28, 0.48)); _q_garment(Q_MR, ["Pauldron", "Hood"], Color(0.42, 0.34, 0.55))
			attach("Head", _part(Clay._sph(0.12), Clay.mat(Color(0.05, 0.03, 0.07), 0.3), Vector3.ZERO, Vector3(1.0, 1.1, 0.7)), Vector3(0, 0.0, 0.08))
			attach("Head", _glow_part(Clay._sph(0.022), Color(0.8, 0.5, 1.0), 5.0), Vector3(-0.045, 0.03, 0.15))
			attach("Head", _glow_part(Clay._sph(0.022), Color(0.8, 0.5, 1.0), 5.0), Vector3(0.045, 0.03, 0.15))
			var oar := Node3D.new(); oar.name = "Prop"
			# round 4 (spec 4 M1.5): 1.8 -> 1.5 m so the blade stays >= 24 px inside the portrait canvas
			oar.add_child(_part(Clay._cyl(0.025, 0.025, 1.5, 8), Clay.mat(Color(0.3, 0.22, 0.15), 0.5)))
			oar.add_child(_part(Clay._box(Vector3(0.16, 0.36, 0.03)), trim, Vector3(0, 0.78, 0)))
			attach("hand_r", oar, Vector3(0, 0, 0.02))
		"hades":
			scale = Vector3.ONE * 1.1
			_skin(Color(0.52, 0.46, 0.44), 0.5)
			_q_body(false, Color(0.86, 0.80, 0.80), ["Hair_SimpleParted", "Hair_Beard"], Color(0.08, 0.06, 0.07))
			var robe := Clay.mat(Color(0.10, 0.06, 0.07), 0.6); var crim := Clay.mat(Color(0.55, 0.10, 0.08), 0.7)
			_robe(robe, crim, 0.56, false)
			_lap(robe, Clay.mat(Color(0.16, 0.09, 0.10), 0.6))
			if not q_on:
				attach("clavicle_l", _part(Clay._sph(0.13), crim, Vector3.ZERO, Vector3(1.3, 0.7, 1.1)), Vector3(0.1, 0.06, 0))
				attach("clavicle_r", _part(Clay._sph(0.13), crim, Vector3.ZERO, Vector3(1.3, 0.7, 1.1)), Vector3(-0.1, 0.06, 0))
			_q_garment(Q_MP, ["Body"], Color(0.30, 0.12, 0.12)); _q_garment(Q_MR, ["Pauldron"], Color(0.70, 0.22, 0.16))
			for i in 5:   # dying ember crown
				var a := -0.8 + i * 0.4
				attach("Head", _glow_part(Clay._cyl(0.0, 0.03, 0.2, 5), Color(1.0, 0.3, 0.12), 2.5), Vector3(sin(a) * 0.11, 0.2, -cos(a) * 0.03), Vector3(-10, 0, -a * 25))
			if not q_on: attach("Head", _part(Clay._sph(0.12), Clay.mat(Color(0.12, 0.10, 0.10), 0.4), Vector3.ZERO, Vector3(0.7, 0.62, 0.45)), Vector3(0, -0.04, 0.065))   # beard
			_eyes(Color(1.0, 0.35, 0.2), 4.0)
			# round 5 (spec 5 M1.5): the orange chest strip (a glowing 'crack' box) is gone

# --- animation --------------------------------------------------------------
## Round 3 (SIDE A note): a frame clock, not the wall clock, so fights play the same at any machine speed
## (and the fixed-fps test run gives the same shots for the same commit).
var _clock := 0.0
func _now() -> float:
	return _clock

func _play(a: String, blend := 0.15, spd := 1.0) -> void:
	if ap == null or not ap.has_animation(a): return
	if _cur == a and ap.is_playing(): return
	_cur = a
	ap.play(a, blend, spd)

## One-shot action. kind: attack/attack2/attack3/dash/hit/cast/throw/slam/sweep/lunge/roar
func act(what: String, spd := 1.0) -> void:
	if dead or ap == null: return
	var a := ""
	match what:
		"attack": a = "Sword_Attack"
		"attack2": a = "Punch_Cross"
		"attack3": a = "Sword_Attack"; spd *= 0.8
		"dash": a = "Roll"; spd *= 1.6
		"hit": a = "Hit_Chest"; spd *= 1.4
		"cast", "throw": a = "Spell_Simple_Shoot"
		"slam": a = "Sword_Attack"
		"sweep": a = "Punch_Cross"
		"lunge": a = "Punch_Jab"
		"wind": a = "Spell_Simple_Enter"
		"roar": a = "Jump"
		_: a = what
	if not ap.has_animation(a): return
	_cur = a
	ap.play(a, 0.05, spd)
	ap.seek(0.0, true)
	_busy_until = _now() + ap.get_animation(a).length / max(0.1, spd) * 0.92

func die() -> void:
	if dead: return
	dead = true
	if ap and ap.has_animation("Death01"):
		_cur = "Death01"
		ap.play("Death01", 0.08, 1.5)

func busy() -> bool:
	return _now() < _busy_until

func _process(_dt: float) -> void:
	_clock += _dt
	if dead or ap == null: return
	if busy(): return
	var p := get_parent()
	var v := Vector3.ZERO
	if p is CharacterBody3D: v = (p as CharacterBody3D).velocity
	if Vector2(v.x, v.z).length() > 0.6:
		_play(loco_run, 0.15, run_speed)
	else:
		_play(loco_idle, 0.2)

func set_glow(mult: float) -> void:
	for g in glows:
		if is_instance_valid(g) and g.material_override is StandardMaterial3D:
			(g.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 * mult
