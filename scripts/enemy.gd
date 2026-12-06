extends CharacterBody3D
class_name Enemy
## Corrupted clay child. 4 archetypes + elite. Each telegraphs >=0.4s before attacking.
## Statuses: Rime / Scorch / Bloom / Umbra.

var kind := "lunger"
var hp := 30.0
var maxhp := 30.0
var dmg := 10.0
var speed := 3.0
var armour := 0.0           # elite only
var armour_max := 0.0
var alive := true
var model: Node3D
var _tele: MeshInstance3D   # ground telegraph decal
var face := Vector3(0,0,1)

# status
var rime := 0
var rime_cap := 5
var frozen := false
var scorch_t := 0.0
var scorch_dps := 0.0
var rooted_t := 0.0
var slow_t := 0.0
var umbra := false
var blind_t := 0.0
var scorch_max := Status.SCORCH_T   # round 6 A1.1: full duration of the current Scorch / root (icon arc)
var rooted_max := Status.BLOOM_ROOT_T

# AI timing
var state := "idle"         # idle / wind / strike / cd
var timer := 0.0
var cd := 0.0
var player: Node = null
var _dn_burst := []          # round 4 (A1.3): this enemy's recent damage numbers; hits within 0.25 s stack upward
var _hit_heavy := false
# round 4 (A1.4): hit spark width in metres, >= 1.5x the kind's widest on-screen box (69.7 px per metre;
# widest boxes in round 3's run: lunger 74 px, lobber 114 px)
const SPARK_W := {"lunger": 1.8, "lobber": 2.6, "brute": 2.6, "exploder": 1.6, "elite": 3.0}
const SPARK_Y := {"lunger": 0.9, "lobber": 1.0, "brute": 1.25, "exploder": 0.7, "elite": 1.4}
# round 5 (A1.1): damage numbers start from the top of this enemy's health bar (same heights as ui.gd _BAR_H, which
# draws the bar centred there, 8 px tall); damage_number.gd adds the gap so the glyph clears the bar by >= 8 px
const NUM_BAR_H := {"lunger": 1.75, "lobber": 2.05, "brute": 2.45, "elite": 2.7, "exploder": 1.35}

func configure(k: String) -> void:
	kind = k
	match k:
		"lunger":   maxhp=28; dmg=10; speed=4.2
		"lobber":   maxhp=24; dmg=12; speed=2.4
		"brute":    maxhp=55; dmg=16; speed=2.2
		"exploder": maxhp=22; dmg=20; speed=3.0
		"elite":    maxhp=160; dmg=18; speed=2.4; armour_max=60
	maxhp *= Game.enemy_hp_mult
	dmg *= Game.enemy_dmg_mult
	hp = maxhp
	armour = armour_max
	if k == "boreas": pass
	rime_cap = Status.RIME_CAP_BIG if (k == "elite" or kind == "brute") else Status.RIME_CAP   # round 6: numbers in status.gd

func _ready() -> void:
	add_to_group("enemy")
	if kind == "elite": add_to_group("elite")
	model = Clay.figure(kind)
	add_child(model)
	if kind == "lobber": _lobber_glow()
	# round 4 (A2.4): ground shadow about 1.2x the figure's width
	add_child(FX.blob_shadow({"lunger": 1.15, "lobber": 1.25, "brute": 1.7, "exploder": 1.0, "elite": 2.0}.get(kind, 1.2)))
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.4
	col.shape = cap; col.position.y = 0.7
	add_child(col)
	_tele = MeshInstance3D.new()
	_tele.visible = false
	add_child(_tele)
	if Game.boons.has("dash") and false: pass
	cd = randf_range(0.3, 1.0)

func facing_dir() -> Vector3:
	return face

func _physics_process(delta: float) -> void:
	if not alive: return
	_tick_status(delta)
	var pls := get_tree().get_nodes_in_group("player")
	player = pls[0] if not pls.is_empty() else null
	if player == null or not is_instance_valid(player):
		return
	var to: Vector3 = player.global_position - global_position
	to.y = 0
	var dist := to.length()
	var dirn := to.normalized() if dist > 0.01 else Vector3.ZERO
	if not blind_t > 0.0:
		face = dirn if dirn != Vector3.ZERO else face
	if model and face != Vector3.ZERO:
		model.rotation.y = atan2(face.x, face.z)

	var move_scale := 1.0
	if frozen or rooted_t > 0.0: move_scale = 0.0
	elif slow_t > 0.0: move_scale = Status.RIME_HIT_SLOW
	move_scale *= _rime_slow()

	cd = max(0.0, cd - delta)
	match state:
		"idle": _ai_idle(dist, dirn, move_scale, delta)
		"wind": _ai_wind(delta)
		"strike": pass
		"cd": pass
	move_and_slide()

func _rime_slow() -> float:
	if frozen: return 0.0
	return clamp(1.0 - Status.RIME_SLOW_PER_STACK * rime, Status.RIME_SLOW_FLOOR, 1.0)

func _ai_idle(dist: float, dirn: Vector3, ms: float, _delta: float) -> void:
	var want := 0.0
	match kind:
		"lunger": want = 4.0
		"lobber": want = 7.0
		"brute": want = 2.2
		"exploder": want = 0.8
		"elite": want = 2.4
	if kind == "lobber" and dist < 4.0:
		velocity = -dirn * speed * ms      # kite
	elif dist > want:
		velocity = dirn * speed * ms
	else:
		velocity = Vector3.ZERO
		if cd <= 0.0:
			_begin_wind()

func _begin_wind() -> void:
	state = "wind"
	timer = 0.5 if kind != "exploder" else 0.9
	velocity = Vector3.ZERO
	_show_telegraph()
	_flash(Color(1,0.2,0.1), 0.5)

func _ai_wind(delta: float) -> void:
	timer -= delta
	if kind == "lunger":
		velocity = Vector3.ZERO
	if timer <= 0.0:
		_strike()

func _strike() -> void:
	state = "cd"
	_tele.visible = false
	cd = {"lunger":1.1,"lobber":1.4,"brute":1.6,"exploder":0.0,"elite":1.8}.get(kind, 1.2)
	if model and model.has_method("act"):
		model.act({"lunger":"lunge","lobber":"throw","brute":"slam","elite":"slam"}.get(kind, "attack"), 1.6)
	match kind:
		"lunger":
			# lunge dash toward player; contact damage during a short window
			var dir := face
			velocity = dir * 14.0
			_contact_window(0.35)
		"lobber":
			_lob_at(player.global_position)
		"brute":
			_cone_hit(2.6, deg_to_rad(80))
			Juice.shake(0.05, 0.12)
		"elite":
			_cone_hit(3.0, deg_to_rad(90))
			Juice.shake(0.06, 0.12)
		"exploder":
			_blast(2.6)
			_die(null)
	get_tree().create_timer(0.4).timeout.connect(func():
		if alive: state = "idle"; velocity = Vector3.ZERO)

func _contact_window(t: float) -> void:
	var hit := [false]
	var step := 0.05
	var elapsed := [0.0]
	var tm := get_tree().create_timer(step)
	tm.timeout.connect(_contact_check.bind(hit, elapsed, t), CONNECT_DEFERRED)

func _contact_check(hit: Array, elapsed: Array, total: float) -> void:
	if not alive: return
	if hit[0]: return
	if player and is_instance_valid(player):
		if global_position.distance_to(player.global_position) < 1.2:
			player.hurt(dmg, (player.global_position-global_position).normalized())
			hit[0] = true
			return
	elapsed[0] += 0.05
	if elapsed[0] < total:
		var tm := get_tree().create_timer(0.05)
		tm.timeout.connect(_contact_check.bind(hit, elapsed, total))

func _cone_hit(reach: float, arc: float) -> void:
	if player == null or not is_instance_valid(player): return
	var to: Vector3 = player.global_position - global_position; to.y = 0
	if to.length() <= reach and face.angle_to(to.normalized()) < arc * 0.5:
		player.hurt(dmg, to.normalized())

func _blast(r: float) -> void:
	Juice.shake(0.08, 0.2)
	if player and is_instance_valid(player) and player.global_position.distance_to(global_position) < r:
		player.hurt(dmg, (player.global_position-global_position).normalized())

func _lob_at(target: Vector3) -> void:
	var proj = preload("res://scripts/enemy_shot.gd").new()
	get_parent().add_child(proj)
	proj.setup(self, global_position + Vector3(0,1,0), target, dmg)

# ---------- telegraph visuals ----------
func _show_telegraph() -> void:
	Audio.play_at("tell", global_position, 1.0, -4.0)   # SOUND 3 item 1: audible wind-up; round 5 (A2.1): panned to where it is
	var mesh: Mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.3, 0.2, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match kind:
		"lobber":
			var cyl := CylinderMesh.new(); cyl.top_radius=1.3; cyl.bottom_radius=1.3; cyl.height=0.05
			mesh = cyl
			_tele.position = Vector3.ZERO
			_tele.global_position = player.global_position + Vector3(0,0.05,0)
		"brute", "elite":
			var pm := PrismMesh.new(); pm.size = Vector3(2.4, 0.05, 2.8)
			mesh = pm
			_tele.position = face * 1.4 + Vector3(0,0.05,0)
			_tele.rotation.y = atan2(face.x, face.z)
		"lunger":
			var bm := BoxMesh.new(); bm.size = Vector3(0.6, 0.05, 4.0)
			mesh = bm
			_tele.position = face * 2.0 + Vector3(0,0.05,0)
			_tele.rotation.y = atan2(face.x, face.z)
		_:
			var cyl := CylinderMesh.new(); cyl.top_radius=2.6; cyl.bottom_radius=2.6; cyl.height=0.05
			mesh = cyl
	_tele.mesh = mesh
	_tele.material_override = FX.tele_mat(Color(1.0, 0.22, 0.08) if kind != "elite" else Color(0.8, 0.3, 1.0))
	_tele.visible = true

# ---------- status ----------
func apply_status(god: String, stacks: int) -> void:
	var before := Status.active_on(self).map(func(x): return x.id)
	_apply_status(god, stacks)
	# round 6 (spec A1.2): tell the HUD which statuses just landed (it shows each one's explainer once per run)
	if alive and is_inside_tree():
		for st in Status.active_on(self):
			if not before.has(st.id): get_tree().call_group("hud", "status_landed", String(st.id))

func _apply_status(god: String, stacks: int) -> void:
	match god:
		"boreas":
			rime += stacks
			if rime >= _rime_cap_now() and not frozen:
				frozen = true
			slow_t = Status.RIME_HIT_SLOW_T
		"hephaestus":
			scorch_dps = max(scorch_dps, _scorch_dps())
			if scorch_t <= 0.0 or Status.SCORCH_T >= scorch_t: scorch_max = Status.SCORCH_T
			scorch_t = max(scorch_t, Status.SCORCH_T)
			_flash(Color(1,0.4,0.1), 0.2)
		"demeter":
			if randf() < Status.BLOOM_CHANCE:
				var rt := _root_time()
				if rt >= rooted_t: rooted_max = rt
				rooted_t = max(rooted_t, rt)
			_flash(Color(0.4,1,0.3), 0.2)
		"nyx":
			umbra = true
			if Game.boons.get("cast",{}).get("id","")=="N3":
				blind_t = Status.BLIND_T

func _rime_cap_now() -> int:
	var cap := rime_cap
	for p in Game.passives:
		if p.id == "B8": cap = Status.RIME_CAP_DEEP
	return cap

func _scorch_dps() -> float:
	return Game.boon_val("attack", Status.SCORCH_DPS) if Game.boons.get("attack",{}).get("id","")=="H1" else Status.SCORCH_DPS

func _root_time() -> float:
	return Game.boon_val("attack", Status.BLOOM_ROOT_T) if Game.boons.get("attack",{}).get("id","")=="D1" else Status.BLOOM_ROOT_T

func _tick_status(delta: float) -> void:
	rooted_t = max(0.0, rooted_t - delta)
	slow_t = max(0.0, slow_t - delta)
	blind_t = max(0.0, blind_t - delta)
	if scorch_t > 0.0:
		scorch_t -= delta
		_apply_dmg_raw(scorch_dps * delta, false)
	_update_tint()

func _update_tint() -> void:
	if not model: return
	var tint := Color(1,1,1)
	if frozen: tint = Color(0.6,0.8,1.0)
	elif rime > 0: tint = Color(0.8,0.9,1.0)
	elif scorch_t > 0.0: tint = Color(1.0,0.7,0.5)
	elif rooted_t > 0.0: tint = Color(0.7,1.0,0.7)
	pass  # status tint shown by particles/flash in v2

# ---------- damage ----------
func take_hit(amount: float, dir: Vector3, heavy: bool, crit: bool, source: Node) -> void:
	if not alive: return
	# armour on elite absorbs until broken
	if armour > 0.0:
		armour -= amount * 0.6
		if armour < 0.0: armour = 0.0
		amount *= 0.35
	# Deep Roots / Overfire amplifiers
	if rooted_t > 0.0 and _has_passive("D7"): amount *= 1.2
	if scorch_t > 0.0 and _has_passive("H8"): amount *= 1.15
	if umbra and crit and _has_passive("N6"): amount *= 1.0 + Status.UMBRA_N6_CRIT
	var shatter := false
	if frozen and (heavy or crit):
		shatter = true
	_hit_heavy = heavy
	Audio.play_at("ehurt", global_position, 1.25 if crit else 1.0)   # SOUND 3 item 1: enemy hurt "tock"
	_apply_dmg_raw(amount, crit)
	_hit_heavy = false
	if is_inside_tree():
		FX.hit_spark(get_parent(), global_position + Vector3(0, float(SPARK_Y.get(kind, 0.9)), 0),
			float(SPARK_W.get(kind, 1.8)) * (1.2 if heavy or crit else 1.0), heavy or crit)
	# knockback
	if not frozen:
		global_position += dir * (0.5 if heavy else 0.25)
	_flash(Color(1,1,1), 0.06)
	if model and model.has_method("busy") and not model.busy() and state != "wind":
		model.act("hit", 1.3)
	if shatter:
		_shatter(source)
	if hp <= 0.0 and alive:
		_die(source)

func _apply_dmg_raw(amount: float, crit: bool) -> void:
	var shown := minf(amount, maxf(hp, 0.0))   # no overkill numbers (test kills showed "99999")
	hp -= amount
	if shown >= 1.0:
		var dn = preload("res://scripts/damage_number.gd").new()
		get_parent().add_child(dn)
		dn.show_num(shown, global_position + Vector3(0, float(NUM_BAR_H.get(kind, 1.9)), 0), crit, _hit_heavy, _dn_burst, self)
	if hp <= 0.0 and alive:
		_die(null)

func _shatter(source: Node) -> void:
	Save.bump("rime_shatter", 1)
	var bonus := Status.SHATTER_B6 if _has_passive("B6") else 1.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == self or not is_instance_valid(e): continue
		if e.global_position.distance_to(global_position) < Status.SHATTER_R:
			e._apply_dmg_raw(Status.SHATTER_DMG * bonus, false)
			if _has_passive("B6"): e.apply_status("boreas", 2)
	Juice.shake(0.06, 0.15)
	Audio.play_at("shatter", global_position)

func _die(source: Node) -> void:
	if not alive: return
	alive = false
	# Scorch death explosion
	if scorch_t > 0.0:
		var pct := Status.SCORCH_BURST_H6 if _has_passive("H6") else Status.SCORCH_BURST   # round 6: was (0.3 + 0.5 H6) x 0.5
		for e in get_tree().get_nodes_in_group("enemy"):
			if e == self or not is_instance_valid(e): continue
			if e.global_position.distance_to(global_position) < Status.SCORCH_BURST_R:
				e._apply_dmg_raw(maxhp * pct, false)
		Audio.play_at("explode", global_position)
		Juice.shake(0.05, 0.12)
	# Nyx refund dash on umbra kill
	if umbra and _has_passive("N6"):
		var pls := get_tree().get_nodes_in_group("player")
		if not pls.is_empty() and pls[0].has_method("refund_dash"):
			pls[0].refund_dash()
	# drops
	_drop_loot()
	Game.add_plea(4.0)
	remove_from_group("enemy")
	if model and model.has_method("die"): model.die()
	velocity = Vector3.ZERO
	_tele.visible = false
	FX.burst(get_parent(), global_position + Vector3(0, 0.6, 0), Color(0.75, 0.4, 0.25), 18)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(self, "scale", Vector3(1.15,0.05,1.15), 0.2)
	tw.tween_callback(queue_free)

func _drop_loot() -> void:
	var p = preload("res://scripts/pickup.gd")
	if randf() < 0.5:
		var pk = p.new(); get_parent().add_child(pk); pk.setup("obol", global_position, 3)
	if kind == "elite" or kind == "boss":
		var e = p.new(); get_parent().add_child(e); e.setup("ember", global_position, 5)
	if randf() < 0.25:
		var s = p.new(); get_parent().add_child(s); s.setup("shard", global_position, 2)

func _has_passive(id: String) -> bool:
	for pa in Game.passives:
		if pa.id == id: return true
	return false

func _flash(c: Color, _t: float) -> void:
	if not model: return
	Clay.flash(model, c, 1.5)
	get_tree().create_timer(0.1).timeout.connect(func(): _clear_flash())   # >= 0.08 s: a 60 fps capture catches it

func _clear_flash() -> void:
	if not model: return
	Clay.flash(model, Color.BLACK, 0.0)
	if kind == "lobber": _lobber_glow()

## round 5 (A1.3, QA 4 / eval 4: lobber vs floor dE 17.6 in 02b_fight, 27.6 in 02c_hit, under the >= 30 rule): the
## lobber kites into the unlit edges of the room, where its brown clay sank into the slate floor. A low self-glow in
## its own clay colour keeps it readable in shadow (an estimate: (79,62,53) -> about (134,89,61), dE ~39 vs (47,57,66));
## the hit flash borrows the same emission slot, so the glow is put back after every flash. clay.gd is not touched.
const LOBBER_GLOW := 0.55
func _lobber_glow() -> void:
	for mi in Clay.meshes(model):
		var m = mi.material_override
		if m is StandardMaterial3D and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = LOBBER_GLOW
