class_name Poses
extends RefCounted
## Round 3 (sean msgs 37883 + 37934): poses by PERSONALITY and by CONTEXT, Hades-style (a character's
## portrait changes with the situation). Each speaker has a base "talk" pose that says who they are;
## the context poses are variations of it:
##   talk     conversation (hub chat, run lines)
##   offer    boon screen: the god holds a hand out toward the cards / the player (giving)
##   upgrade  a boon of theirs levels up (Grog): pleased, approving
##   trade    Charon's shop: palm out for obols        reach   Hades at the surface: hand out to you
##   receive  the clay child raising the god's orb (the boon you just took), like the Hades boon pickup
## Directions are in FIGURE space (+Z = facing, +Y = up, +X = the figure's LEFT, which is screen-right in
## a portrait: the side the text card and the player are on). Arms: upper = shoulder->elbow,
## lower = elbow->wrist, hand = wrist->fingers. turn = [bone, figure-space axis, degrees]
## (+X axis = bow forward / nod down, +Y = turn toward screen-right, +Z = lean toward the figure's right).
## "prop": direction of the held prop's +Y (head of the hammer, blade of the oar) and where the hand grips
## it (metres along that direction from the prop's centre). "lift": raise a seated figure in the frame.

const X := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)

const LIB := {
	"ananke": {
		# calm, sure hands: the Potter, one hand palm-up as if turning a pot, head bowed to the child
		"talk": {"clip": "Idle_Talking", "t": 0.4,
			"aim": {"upperarm_r": Vector3(-0.18, -0.95, 0.22), "lowerarm_r": Vector3(0.25, -0.35, 0.9), "hand_r": Vector3(0.35, -0.2, 0.9),
				"upperarm_l": Vector3(0.32, -0.8, 0.5), "lowerarm_l": Vector3(0.3, 0.3, 0.9), "hand_l": Vector3(0.25, 0.15, 1.0)},
			"turn": [["spine_02", X, 4.0], ["Head", X, 14.0], ["Head", Y, 12.0], ["Head", Z, -6.0]]},
		# heal / fate gate: a blessing. The left hand lifts out and up toward the child, palm up (giving the light),
		# the right hand rests on her chest; the talk pose keeps that hand low on her belly and the other arm low
		"offer": {"clip": "Idle", "t": 0.6,
			"aim": {"upperarm_r": Vector3(-0.15, -0.9, 0.35), "lowerarm_r": Vector3(0.5, 0.55, 0.65), "hand_r": Vector3(0.45, 0.6, 0.6),
				"upperarm_l": Vector3(0.5, 0.1, 0.85), "lowerarm_l": Vector3(0.42, 0.48, 0.78), "hand_l": Vector3(0.35, 0.45, 0.82)},
			"turn": [["spine_02", X, 6.0], ["spine_03", X, -4.0], ["Head", X, 4.0], ["Head", Y, 10.0]]},
	},
	"boreas": {
		# restless, proud: wide stance, one arm flung out and up, the other fist on the hip, chest out
		"talk": {"clip": "Spell_Simple_Idle", "t": 0.6, "fist": ["l"],
			"aim": {"upperarm_r": Vector3(-0.72, 0.35, 0.6), "lowerarm_r": Vector3(-0.55, 0.62, 0.55),
				"upperarm_l": Vector3(0.62, -0.7, -0.3), "lowerarm_l": Vector3(-0.55, -0.35, 0.5)},
			"turn": [["spine_03", X, -9.0], ["spine_02", Z, -5.0], ["Head", X, -10.0], ["Head", Y, 14.0]]},
		# offer: the left hand thrust toward the cards, palm up; the right arm swept back
		"offer": {"clip": "Spell_Simple_Idle", "t": 1.2,
			"aim": {"upperarm_l": Vector3(0.5, 0.3, 0.8), "lowerarm_l": Vector3(0.45, 0.48, 0.75), "hand_l": Vector3(0.5, 0.55, 0.68),
				"upperarm_r": Vector3(-0.6, -0.65, -0.35), "lowerarm_r": Vector3(-0.35, -0.8, -0.3)},
			"turn": [["spine_02", Y, 16.0], ["spine_03", X, 6.0], ["Head", Y, 8.0], ["Head", X, -4.0]]},
		# upgrade: a fist raised high, head thrown back (a gale of a laugh)
		"upgrade": {"clip": "Spell_Simple_Idle", "t": 0.2, "fist": ["r", "l"],
			"aim": {"upperarm_r": Vector3(-0.35, 0.92, 0.15), "lowerarm_r": Vector3(-0.1, 1.0, 0.12),
				"upperarm_l": Vector3(0.62, -0.7, -0.3), "lowerarm_l": Vector3(-0.55, -0.35, 0.5)},
			"turn": [["spine_03", X, -12.0], ["Head", X, -20.0], ["Head", Y, 10.0]]},
	},
	"hephaestus": {
		# heavy, tired, kind: hammer head on the ground at his side, the other hand rubbing the back of his neck,
		# head down (round 3: was both hands stacked on the handle in front, the same block as Hades seated)
		"talk": {"clip": "Idle", "t": 1.2,
			"aim": {"upperarm_r": Vector3(-0.3, -0.9, 0.15), "lowerarm_r": Vector3(-0.15, -0.75, 0.6), "hand_r": Vector3(-0.1, -0.6, 0.75),
				"upperarm_l": Vector3(0.55, 0.55, -0.1), "lowerarm_l": Vector3(-0.95, -0.15, -0.25), "hand_l": Vector3(-0.8, 0.2, -0.3)},
			"turn": [["spine_01", X, 6.0], ["spine_03", X, 6.0], ["clavicle_r", Z, -6.0], ["Head", X, 12.0], ["Head", Y, 14.0], ["Head", Z, -6.0]],
			"prop": {"dir": Vector3(-0.25, -1.0, 0.25), "grip": 0.44}},
		# offer: hammer leaning on the free hand side, the left hand held open to you
		"offer": {"clip": "Idle", "t": 0.4,
			"aim": {"upperarm_r": Vector3(-0.3, -0.85, 0.3), "lowerarm_r": Vector3(-0.1, -0.55, 0.8),
				"upperarm_l": Vector3(0.28, -0.85, 0.45), "lowerarm_l": Vector3(0.25, 0.0, 0.97), "hand_l": Vector3(0.3, 0.12, 0.95)},
			"turn": [["spine_03", X, 4.0], ["Head", Y, 16.0], ["Head", X, 8.0]],
			"prop": {"dir": Vector3(-0.15, -1.0, 0.2), "grip": 0.44}},
		# upgrade: hammer hoisted onto the shoulder, chest up (proud of the work)
		"upgrade": {"clip": "Idle", "t": 0.8,
			"aim": {"upperarm_r": Vector3(-0.35, 0.15, 0.6), "lowerarm_r": Vector3(0.25, 0.9, -0.2),
				"upperarm_l": Vector3(0.55, -0.7, -0.2), "lowerarm_l": Vector3(-0.5, -0.4, 0.55)},
			"turn": [["spine_03", X, -8.0], ["Head", X, -8.0], ["Head", Y, 12.0]],
			"prop": {"dir": Vector3(-0.25, 0.35, -0.9), "grip": 0.4}},
	},
	"demeter": {
		# stern warmth: arms crossed, chin up
		"talk": {"clip": "Idle", "t": 2.0,
			"aim": {"upperarm_r": Vector3(-0.3, -0.75, 0.55), "lowerarm_r": Vector3(0.95, 0.18, 0.25), "hand_r": Vector3(0.9, 0.3, -0.2),
				"upperarm_l": Vector3(0.3, -0.72, 0.6), "lowerarm_l": Vector3(-0.95, 0.28, 0.12), "hand_l": Vector3(-0.9, 0.3, -0.25)},
			"turn": [["spine_03", X, -4.0], ["Head", X, -12.0], ["Head", Y, 10.0], ["Head", Z, -4.0]],
			"prop": {"dir": Vector3(0.35, 0.85, -0.3), "grip": -0.1}},
		# offer: the sheaf held low, ears up and toward you (round 4 pass 2: it hung ears-down, a leftover of the old
		# "sickle lowered" prop direction), the left hand opened to you, head tilted (warmth wins)
		"offer": {"clip": "Idle", "t": 1.0,
			"aim": {"upperarm_r": Vector3(-0.25, -0.95, 0.1), "lowerarm_r": Vector3(-0.15, -0.75, 0.6),
				"upperarm_l": Vector3(0.42, -0.42, 0.8), "lowerarm_l": Vector3(0.38, 0.12, 0.92), "hand_l": Vector3(0.4, 0.25, 0.88)},
			"turn": [["spine_02", Y, 10.0], ["Head", Z, -12.0], ["Head", Y, 10.0], ["Head", X, 4.0]],
			"prop": {"dir": Vector3(-0.2, 0.6, 0.75), "grip": -0.12}},
		# upgrade: both hands open at the chest as if something blooms between them
		"upgrade": {"clip": "Idle", "t": 0.5,
			"aim": {"upperarm_r": Vector3(-0.4, -0.55, 0.7), "lowerarm_r": Vector3(-0.35, 0.6, 0.7),
				"upperarm_l": Vector3(0.4, -0.55, 0.7), "lowerarm_l": Vector3(0.35, 0.6, 0.7)},
			"turn": [["spine_03", X, -6.0], ["Head", X, -6.0], ["Head", Z, 8.0], ["Head", Y, 6.0]],
			"prop": {"dir": Vector3(-0.3, 0.9, 0.2), "grip": -0.1}},
	},
	"nyx": {
		# round 4 (spec 4 M1.2; personality: cool, amused, slow). Round 3's three poses were all "arms down, a little
		# open" (within-speaker IoU 0.8+). Now three silhouettes:
		# talk: weight on one hip, the left hand on that hip (elbow out), the right hand lifted to her chin, head tilted
		"talk": {"clip": "Idle", "t": 0.9,
			"aim": {"upperarm_r": Vector3(-0.32, -0.66, 0.68), "lowerarm_r": Vector3(0.5, 0.75, 0.45), "hand_r": Vector3(0.4, 0.65, 0.62),
				"upperarm_l": Vector3(0.66, -0.68, -0.3), "lowerarm_l": Vector3(-0.5, -0.42, 0.55), "hand_l": Vector3(-0.6, -0.5, 0.4),
				"thigh_l": Vector3(0.06, -1.0, 0.02), "thigh_r": Vector3(-0.1, -1.0, 0.06)},
			"turn": [["spine_01", Z, 6.0], ["spine_03", Z, -4.0], ["Head", Z, 9.0], ["Head", Y, 10.0], ["Head", X, -4.0]]},
		# offer: the left arm stretched to the player at shoulder height, palm up; the right hand draws her robe back
		"offer": {"clip": "Idle", "t": 1.6,
			"aim": {"upperarm_l": Vector3(0.62, 0.06, 0.78), "lowerarm_l": Vector3(0.58, 0.1, 0.8), "hand_l": Vector3(0.6, 0.18, 0.78),
				"upperarm_r": Vector3(-0.45, -0.86, -0.22), "lowerarm_r": Vector3(-0.42, -0.9, 0.05), "hand_r": Vector3(-0.5, -0.85, 0.1),
				"thigh_l": Vector3(-0.02, -1.0, 0.0), "thigh_r": Vector3(0.02, -1.0, 0.0)},
			"turn": [["spine_02", Y, 14.0], ["spine_03", X, -3.0], ["Head", Y, 12.0], ["Head", X, 6.0], ["Head", Z, -5.0]]},
		# upgrade (round 4 pass 2): the A renders gave talk-upgrade IoU 0.74 (spec: Nyx <= 0.65) with both hands at the chest.
		# Now she lifts the night orb high on the far side (screen-left), the other hand at her heart, head up to the orb.
		"upgrade": {"clip": "Idle", "t": 2.2,
			"aim": {"upperarm_r": Vector3(-0.62, 0.5, 0.42), "lowerarm_r": Vector3(-0.3, 0.88, 0.3), "hand_r": Vector3(-0.15, 0.95, 0.25),
				"upperarm_l": Vector3(0.3, -0.88, 0.3), "lowerarm_l": Vector3(-0.55, 0.45, 0.7), "hand_l": Vector3(-0.6, 0.3, 0.72),
				"thigh_l": Vector3(-0.02, -1.0, 0.0), "thigh_r": Vector3(0.02, -1.0, 0.0)},
			"turn": [["spine_03", X, -4.0], ["Head", X, -10.0], ["Head", Y, -10.0], ["Head", Z, 6.0]],
			"orb": {"color": Color(0.62, 0.45, 1.0), "at": Vector3(-0.47, 2.02, 0.2), "r": 0.08}},
	},
	"charon": {
		# hunched, silent: bent forward over the oar, both hands on it
		"talk": {"clip": "Idle", "t": 1.8,
			"aim": {"upperarm_r": Vector3(-0.6, -0.6, 0.5), "lowerarm_r": Vector3(-0.25, 0.3, 0.92), "hand_r": Vector3(-0.2, 0.35, 0.9),
				"upperarm_l": Vector3(0.15, -0.72, 0.68), "lowerarm_l": Vector3(-0.42, -0.05, 0.9), "hand_l": Vector3(-0.4, 0.2, 0.9)},
			"turn": [["spine_01", X, 10.0], ["spine_02", X, 10.0], ["spine_03", X, 8.0], ["neck_01", X, -12.0], ["Head", Y, 10.0]],
			"prop": {"dir": Vector3(-0.3, 1.0, 0.05), "grip": -0.3}},
		# trade: the free hand held out, palm up, for obols
		"trade": {"clip": "Idle", "t": 0.7,
			"aim": {"upperarm_r": Vector3(-0.6, -0.65, 0.45), "lowerarm_r": Vector3(-0.2, 0.35, 0.92),
				"upperarm_l": Vector3(0.38, -0.35, 0.85), "lowerarm_l": Vector3(0.35, 0.05, 0.94), "hand_l": Vector3(0.45, 0.0, 0.9)},
			"turn": [["spine_01", X, 8.0], ["spine_02", X, 8.0], ["neck_01", X, -10.0], ["Head", Y, 16.0]],
			"prop": {"dir": Vector3(-0.35, 1.0, 0.05), "grip": -0.35}},
	},
	"hades": {
		# weary, seated: the only seated portrait; elbow on the knee, forearm hanging forward over it, head low
		# (round 3: the forearm used to rise to his face and read as a face-palm in the render)
		"talk": {"clip": "Sitting_Idle", "t": 0.3, "lift": 0.42,
			"aim": {"upperarm_r": Vector3(-0.2, -0.65, 0.72), "lowerarm_r": Vector3(0.3, -0.3, 0.9), "hand_r": Vector3(0.25, -0.65, 0.7),
				"upperarm_l": Vector3(0.22, -0.8, 0.5), "lowerarm_l": Vector3(0.05, -0.35, 0.94)},
			"turn": [["spine_02", X, 12.0], ["spine_03", X, 6.0], ["Head", X, 10.0], ["Head", Y, 14.0], ["Head", Z, 6.0]]},
		# reach: at the surface he holds a hand out to his child
		"reach": {"clip": "Sitting_Idle", "t": 0.9, "lift": 0.42,
			"aim": {"upperarm_l": Vector3(0.4, -0.15, 0.9), "lowerarm_l": Vector3(0.35, 0.02, 0.94), "hand_l": Vector3(0.45, 0.0, 0.9),
				"upperarm_r": Vector3(-0.22, -0.8, 0.5), "lowerarm_r": Vector3(0.0, -0.35, 0.94)},
			"turn": [["spine_02", X, 4.0], ["Head", Y, 18.0], ["Head", X, -2.0]]},
	},
	"player": {
		# the clay child raising the god's orb overhead (the boon pickup moment of Hades)
		"receive": {"clip": "Sword_Idle", "t": 0.3, "fist": ["r"],   # the right hand keeps its grip (blade)
			"aim": {"upperarm_l": Vector3(0.3, 0.92, 0.2), "lowerarm_l": Vector3(0.1, 1.0, 0.12), "hand_l": Vector3(0.05, 1.0, 0.0),
				"upperarm_r": Vector3(-0.35, -0.9, 0.2), "lowerarm_r": Vector3(-0.15, -0.6, 0.78)},
			"turn": [["spine_03", X, -8.0], ["Head", X, -18.0], ["Head", Y, 18.0]]},
	},
}

## Portrait contexts each speaker has (art/portraits/<key>.png = talk, <key>_<ctx>.png for the others).
static func contexts(key: String) -> Array:
	if not LIB.has(key): return []
	return LIB[key].keys()

## Which context a spoken line belongs to, from its LINES `cond` (talk when nothing else fits).
static func ctx_for(cond: String) -> String:
	if cond == "offer" or cond.begins_with("rival_") or cond == "duo": return "offer"
	if cond == "upgrade": return "upgrade"
	if cond == "shop": return "trade"
	if cond in ["heal", "fate_gate"]: return "offer"
	if cond == "surface" or cond.begins_with("ending_"): return "reach"
	return "talk"

## Put a figure (ClayRig) into a pose. sway > 0 keeps a slow breathing loop on top (room idle).
static func apply(fig: Node3D, key: String, ctx := "talk", sway := 0.0) -> PoseMod:
	if not LIB.has(key) or fig == null: return null
	var set: Dictionary = LIB[key]
	var p: Dictionary = set.get(ctx, set.get("talk", set.values()[0]))
	var sk: Skeleton3D = fig.get("skel")
	if sk == null: return null
	var mod: PoseMod = null
	for c in sk.get_children():
		if c is PoseMod: mod = c
	if mod == null:
		mod = PoseMod.new(); mod.name = "PoseMod"
		sk.add_child(mod)
	mod.fig = fig
	mod.set_pose(p)
	# open hands by default (left always, right unless it grips the prop); "fist": ["l"] keeps a fist
	var fist: Array = p.get("fist", [])
	mod.open_hands = []
	if not "l" in fist: mod.open_hands.append("l")
	if not "r" in fist and not p.has("prop"): mod.open_hands.append("r")
	mod.sway = sway
	mod.prop = null; mod.prop_dir = Vector3.ZERO
	if p.has("prop"):
		var props := fig.find_children("Prop", "Node3D", true, false)
		if props.size() > 0:
			mod.prop = props[0] as Node3D
			mod._prop_scale = mod.prop.global_transform.basis.get_scale()
			mod.prop_dir = p.prop.dir
			mod.prop_grip = float(p.prop.grip)
	# round 4 (Nyx upgrade): a small glowing orb held in front of the figure (rig space position), only for that pose
	for o in fig.find_children("PoseOrb", "Node3D", true, false): o.queue_free()
	if p.has("orb"):
		var orb := Node3D.new(); orb.name = "PoseOrb"
		var oc: Color = p.orb.color
		orb.add_child(Clay._mi(Clay._sph(float(p.orb.r)), Clay.glow(oc.lightened(0.1), 0.35)))
		var l := OmniLight3D.new(); l.light_color = oc; l.light_energy = 1.6; l.omni_range = 1.2
		orb.add_child(l)
		fig.add_child(orb)
		orb.position = p.orb.at
	if "loco_idle" in fig: fig.set("loco_idle", String(p.get("clip", "Idle")))
	var ap: AnimationPlayer = fig.get("ap")
	if ap and ap.has_animation(String(p.get("clip", "Idle"))):
		ap.play(String(p.get("clip", "Idle")), 0.0)
		ap.seek(minf(float(p.get("t", 0.0)), ap.current_animation_length * 0.9), true)
		if sway <= 0.0: ap.speed_scale = 0.0
	return mod
