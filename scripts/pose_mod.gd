class_name PoseMod
extends SkeletonModifier3D
## Round 3 (sean msgs 37883 / 37934): hand-set poses on top of an animation clip, so every speaker gets
## a pose by personality AND by context (talk / boon offer / boon upgrade / trade), like Hades swaps a
## character's portrait by situation. Axis-agnostic: an "aim" points a bone's segment (bone -> child)
## along a direction in FIGURE space (+Z = where the figure faces, +Y = up, +X = the figure's LEFT);
## a "turn" rotates a bone about a figure-space axis by degrees. Applied every frame after the
## AnimationPlayer (SkeletonModifier3D), so a looping clip keeps breathing underneath. `sway` adds a
## slow breathing / weight-shift loop (hub idle: "not rigid", spec 3 P1).

const CHILD := {"spine_01":"spine_02", "spine_02":"spine_03", "spine_03":"neck_01", "neck_01":"Head",
	"clavicle_l":"upperarm_l", "upperarm_l":"lowerarm_l", "lowerarm_l":"hand_l", "hand_l":"middle_01_l",
	"clavicle_r":"upperarm_r", "upperarm_r":"lowerarm_r", "lowerarm_r":"hand_r", "hand_r":"middle_01_r",
	"thigh_l":"calf_l", "calf_l":"foot_l", "thigh_r":"calf_r", "calf_r":"foot_r"}
## parents before children, so an arm is aimed after the spine under it has turned
const ORDER := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]

var fig: Node3D                 # the figure root; directions are in its space
var aims := {}                  # bone -> Vector3 (figure space)
var turns := {}                 # bone -> Array of [Vector3 axis (figure space), float degrees]
var sway := 0.0                 # degrees; 0 = frozen pose (portraits)
var sway_period := 4.0
var phase := 0.0                # seconds; advanced in _process (no wall clock: same commit, same shots)
var prop: Node3D                # held prop (child of a holder under the hand_r BoneAttachment3D), or null
var prop_dir := Vector3.ZERO    # figure-space direction of the prop's +Y
var prop_grip := 0.0            # metres from the prop's centre to the hand, along prop_dir
var _prop_scale := Vector3.ONE
## round 3: hands ("l"/"r") whose fingers go back toward the rest pose (an open hand); the clips close
## them into fists, which read wrong on a giving or open-palmed pose (Nyx's talk, every offer)
var open_hands: Array = []
const FINGERS := ["thumb_01", "thumb_02", "thumb_03", "index_01", "index_02", "index_03", "middle_01", "middle_02",
	"middle_03", "ring_01", "ring_02", "ring_03", "pinky_01", "pinky_02", "pinky_03"]

func _process(dt: float) -> void:
	phase += dt

func set_pose(p: Dictionary) -> void:
	aims = p.get("aim", {})
	turns = {}
	for t in p.get("turn", []):
		if not turns.has(t[0]): turns[t[0]] = []
		turns[t[0]].append([t[1], t[2]])

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or fig == null or not is_instance_valid(fig): return
	var to_sk: Basis = sk.global_transform.basis.orthonormalized().inverse() * fig.global_transform.basis.orthonormalized()
	var sw := {}
	if sway > 0.0:
		var w: float = TAU * phase / maxf(0.5, sway_period)
		sw = {"spine_02": [[Vector3(0, 0, 1), sway * sin(w)], [Vector3(1, 0, 0), sway * 0.5 * sin(w * 2.0)]],
			"Head": [[Vector3(0, 1, 0), sway * 1.2 * sin(w + 1.1)], [Vector3(1, 0, 0), sway * 0.6 * sin(w * 0.5 + 0.4)]],
			"upperarm_l": [[Vector3(1, 0, 0), sway * 0.9 * sin(w + 0.6)]], "upperarm_r": [[Vector3(1, 0, 0), sway * 0.9 * sin(w + 2.2)]]}
	for b in ORDER:
		var i := sk.find_bone(b)
		if i < 0: continue
		if turns.has(b):
			for t in turns[b]: _turn(sk, i, to_sk * (t[0] as Vector3), t[1])
		if aims.has(b) and CHILD.has(b):
			var c := sk.find_bone(CHILD[b])
			if c >= 0: _aim(sk, i, c, to_sk * (aims[b] as Vector3))
		if sw.has(b):
			for t in sw[b]: _turn(sk, i, to_sk * (t[0] as Vector3), t[1])
	for sd in open_hands:
		for f in FINGERS:
			var fi := sk.find_bone("%s_%s" % [f, sd])
			if fi < 0: continue
			var rest: Quaternion = sk.get_bone_rest(fi).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(fi, sk.get_bone_pose_rotation(fi).slerp(rest, 0.8))
	if prop != null and is_instance_valid(prop) and prop_dir != Vector3.ZERO:
		_place_prop(sk)

## The hand_r BoneAttachment3D follows the MODIFIED pose after this pass, so set the prop's local
## transform against that future transform: it ends up pointing along prop_dir in figure space.
func _place_prop(sk: Skeleton3D) -> void:
	var hi := sk.find_bone("hand_r")
	var holder := prop.get_parent() as Node3D
	if hi < 0 or holder == null: return
	var hand_w: Transform3D = sk.global_transform * sk.get_bone_global_pose(hi)
	var parent_w: Transform3D = hand_w * holder.transform
	var fb: Basis = fig.global_transform.basis.orthonormalized()
	var d: Vector3 = (fb * prop_dir).normalized()
	var side: Vector3 = d.cross(fb * Vector3(0, 0, 1))
	if side.length() < 0.05: side = d.cross(fb * Vector3(1, 0, 0))
	side = side.normalized()
	var fwd: Vector3 = side.cross(d).normalized()
	var want := Transform3D(Basis(side * _prop_scale.x, d * _prop_scale.y, fwd * _prop_scale.z), hand_w.origin + d * prop_grip)
	prop.transform = parent_w.affine_inverse() * want

func _set_global_basis(sk: Skeleton3D, i: int, gb: Basis) -> void:
	var p := sk.get_bone_parent(i)
	var pb: Basis = sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (pb.inverse() * gb).get_rotation_quaternion())

func _turn(sk: Skeleton3D, i: int, axis: Vector3, deg: float) -> void:
	if axis.length() < 0.001 or absf(deg) < 0.01: return
	var g: Basis = sk.get_bone_global_pose(i).basis.orthonormalized()
	_set_global_basis(sk, i, Basis(axis.normalized(), deg_to_rad(deg)) * g)

func _aim(sk: Skeleton3D, i: int, c: int, want: Vector3) -> void:
	var gi := sk.get_bone_global_pose(i)
	var cur: Vector3 = sk.get_bone_global_pose(c).origin - gi.origin
	if cur.length() < 0.0001 or want.length() < 0.0001: return
	cur = cur.normalized(); var w := want.normalized()
	if cur.dot(w) > 0.99995: return
	var q := Quaternion(cur, w) if cur.dot(w) > -0.9999 else Quaternion(cur.cross(Vector3.UP).normalized(), PI)
	_set_global_basis(sk, i, Basis(q) * gi.basis.orthonormalized())
