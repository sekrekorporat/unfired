extends CharacterBody3D
class_name Player
## Player — clay child. 3-hit combo, special spin, clay-shard cast, i-frame dash (2 charges),
## plea super, input buffering, dash-cancel. Feel targets from research_hades.md §1.

const SPEED := 6.0
const DASH_SPEED := 22.0
const DASH_TIME := 0.18
const DASH_RECHARGE := 0.6
const BUFFER := 0.14
const COMBO_WINDOW := 0.5

@export var test_mode := false

var face := Vector3(0, 0, 1)
var move_dir := Vector3.ZERO
var invuln := 0.0
var attack_lock := 0.0
var combo_step := 0
var combo_timer := 0.0
var dash_t := 0.0
var dash_charges := 2
var dash_cd := [0.0, 0.0]
var special_cd := 0.0
var cast_cd := 0.0
var buffer_action := ""
var buffer_t := 0.0
var shards_out := []     # dropped shards to reclaim
var shards_held := 3
var dashing := false
var dash_did_strike := false
var alive := true
var _mouse_recent := 0.0
var model: Node3D
var _swing: MeshInstance3D
var _swing_mat: StandardMaterial3D
var _swing_tw: Tween
var _swing_cache := {}            # "r|arc" -> ArrayMesh
## round 5 (A1.2): swing crescent. Outer edge = the swing reach r, band <= SWING_BAND m (18.8 px at 1080p; the
## inner radius stays >= 85 % of the outer), tapering to a point at both ends; warm white #ffe9c0; 0.11 s.
const SWING_COL := Color(1.0, 0.914, 0.753, 0.92)
const SWING_BAND := 0.27
const SWING_Y := 0.75             # blade height (m)
const SWING_HOLD := 0.06
const SWING_FADE := 0.05
## round 5 (A2.2, SOUND 4 item 2): footsteps. One step per STEP_DIST metres walked on the ground (6 m/s -> one every
## 0.15 s, so an 8 m walk gives 8-9 steps), alternating step1 / step2 at -14 dB, pitch 0.92-1.08 from an own RNG;
## none while dashing or slower than 1 m/s.
const STEP_DIST := 0.9
const STEP_DB := -14.0
var _steps_rng := RandomNumberGenerator.new()
var _step_acc := STEP_DIST - 0.35
var _step_alt := 0
var steps_played := 0             # count for the side checks

func _ready() -> void:
	add_child(FX.blob_shadow(0.95))   # round 4 (A2.4): ground shadow, about 1.2x the hero's width
	add_to_group("player")
	dash_charges = Game.dash_charges
	model = Clay.figure("player")
	add_child(model)
	# swing flash (hidden). Round 5 (A1.2, QA 3 bug 7 / QA 4 bug 3): a thin warm-white CRESCENT lying flat at blade
	# height along the outer edge of the swing (was a pale 1.8 m cone, a 150x190 px wedge over the hero).
	_swing = MeshInstance3D.new()
	_swing_mat = StandardMaterial3D.new()
	_swing_mat.albedo_color = SWING_COL
	_swing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_swing_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_swing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_swing_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_swing_mat.render_priority = 6
	_swing.material_override = _swing_mat
	_swing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swing.visible = false
	_swing.position.y = SWING_Y
	add_child(_swing)
	_steps_rng.seed = 5150
	# collider
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.2
	col.shape = cap; col.position.y = 0.6
	add_child(col)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_mouse_recent = 1.5

func _physics_process(delta: float) -> void:
	if not alive: return
	Game.run_time += delta
	invuln = max(0.0, invuln - delta)
	attack_lock = max(0.0, attack_lock - delta)
	special_cd = max(0.0, special_cd - delta)
	cast_cd = max(0.0, cast_cd - delta)
	combo_timer = max(0.0, combo_timer - delta)
	buffer_t = max(0.0, buffer_t - delta)
	_mouse_recent = max(0.0, _mouse_recent - delta)
	if combo_timer <= 0.0: combo_step = 0
	for i in dash_charges_total():
		if i < dash_cd.size():
			dash_cd[i] = max(0.0, dash_cd[i] - delta)

	# ---- aim / facing ----
	var mv := Vector3(Input.get_axis("move_left","move_right"), 0, Input.get_axis("move_up","move_down"))
	mv = mv.rotated(Vector3.UP, deg_to_rad(45.0))
	if mv.length() > 1.0: mv = mv.normalized()
	move_dir = mv
	var aim := _aim_dir()
	if aim != Vector3.ZERO:
		face = aim

	# ---- dash movement ----
	if dashing:
		dash_t -= delta
		velocity = face * DASH_SPEED
		if dash_t <= 0.0:
			dashing = false
	else:
		var sp := SPEED
		if attack_lock > 0.0: sp *= 0.25
		velocity = move_dir * sp

	move_and_slide()
	_footsteps(delta)
	if model and face != Vector3.ZERO:
		model.rotation.y = atan2(face.x, face.z)

	# ---- buffered input ----
	_read_inputs()
	_consume_buffer()

	# plea passive refill is tiny; mostly from hits
	Game.add_plea(delta * 1.5)

## round 5 (A2.2): a step every STEP_DIST metres actually travelled on foot (real velocity, so walls and the slow
## attack walk count right); nothing while dashing or below 1 m/s; the first step comes 0.35 m after a standstill
func _footsteps(delta: float) -> void:
	if dashing:
		_step_acc = 0.0
		return
	var v := get_real_velocity(); v.y = 0.0
	var sp := v.length()
	if sp <= 1.0:
		_step_acc = STEP_DIST - 0.35
		return
	_step_acc += sp * delta
	if _step_acc >= STEP_DIST:
		_step_acc -= STEP_DIST
		_step_alt = 1 - _step_alt
		steps_played += 1
		Audio.play("step%d" % (_step_alt + 1), _steps_rng.randf_range(0.92, 1.08), STEP_DB)

func dash_charges_total() -> int:
	return Game.dash_charges

func _aim_dir() -> Vector3:
	if not test_mode and _mouse_recent > 0.0:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var mp := get_viewport().get_mouse_position()
			var from := cam.project_ray_origin(mp)
			var dir := cam.project_ray_normal(mp)
			if abs(dir.y) > 0.001:
				var t := (global_position.y + 0.6 - from.y) / dir.y
				if t > 0.0:
					var hit := from + dir * t
					var d := hit - global_position
					d.y = 0
					if d.length() > 0.2: return d.normalized()
	if move_dir.length() > 0.1:
		return move_dir.normalized()
	return Vector3.ZERO

func _read_inputs() -> void:
	if Input.is_action_just_pressed("attack"): _buffer("attack")
	if Input.is_action_just_pressed("special"): _buffer("special")
	if Input.is_action_just_pressed("cast"): _buffer("cast")
	if Input.is_action_just_pressed("dash"): _buffer("dash")
	if Input.is_action_just_pressed("plea"): _buffer("plea")

func _buffer(a: String) -> void:
	buffer_action = a; buffer_t = BUFFER

# Test / external entry point (also used by the headless harness).
func press(a: String) -> void:
	_buffer(a); _consume_buffer()

func _consume_buffer() -> void:
	if buffer_t <= 0.0 or buffer_action == "": return
	var a := buffer_action
	match a:
		"dash":
			if _try_dash(): _clear_buffer()
		"attack":
			if dashing and not dash_did_strike:
				_dash_strike(); _clear_buffer()
			elif attack_lock <= 0.0:
				_attack(); _clear_buffer()
		"special":
			if special_cd <= 0.0 and attack_lock <= 0.0:
				_special(); _clear_buffer()
		"cast":
			if cast_cd <= 0.0:
				_cast(); _clear_buffer()
		"plea":
			_plea(); _clear_buffer()

func _clear_buffer() -> void:
	buffer_action = ""; buffer_t = 0.0

# ---------- moves ----------
func _try_dash() -> bool:
	var tot := dash_charges_total()
	for i in tot:
		if i < dash_cd.size() and dash_cd[i] <= 0.0:
			dash_cd[i] = DASH_RECHARGE * Game.dash_recharge_mult
			dashing = true
			dash_t = DASH_TIME
			dash_did_strike = false
			invuln = max(invuln, DASH_TIME + 0.02)   # full i-frames
			attack_lock = 0.0                         # dash-cancel
			Audio.play("dash")
			_anim("dash", 1.4)
			_dash_trail()
			return true
	return false

func _dash_trail() -> void:
	if Game.status_on("boreas") and Game.boons.get("dash",{}).get("id","")=="B4":
		_aoe_status("boreas", global_position, 1.3, 1)
	if Game.status_on("demeter") and Game.boons.get("dash",{}).get("id","")=="D4":
		_drop_bloom(global_position)
	if Game.status_on("nyx") and Game.boons.get("dash",{}).get("id","")=="N4":
		_spawn_decoy(global_position)

func _attack() -> void:
	combo_step = (combo_step % 3) + 1
	combo_timer = COMBO_WINDOW
	attack_lock = 0.22
	var base: float = [10.0, 10.0, 16.0][combo_step - 1]
	base = Game.damage(base)
	var heavy := combo_step == 3
	_swing_fx(1.9, 120.0)
	_anim(["attack","attack2","attack3"][combo_step - 1], 2.0)
	# round 4 (A3.3, SOUND 3 item 1): hit / heavy only when the swing connects, else an airy whiff (-6 dB);
	# the heavy third swing uses its own sound (audio/sfx/heavy.ogg was loaded but never played before)
	var connected := _hit_arc(global_position, face, 1.9, deg_to_rad(120), base, heavy, "attack")
	if not connected: Audio.play("whiff", 1.0 + combo_step*0.05, -6.0)
	elif heavy: Audio.play("heavy")
	else: Audio.play("hit", 1.0 + combo_step*0.05)

func _dash_strike() -> void:
	dash_did_strike = true
	attack_lock = 0.18
	var base := Game.damage(18.0)
	_swing_fx(2.1, 130.0)
	_anim("attack3", 2.2)
	if _hit_arc(global_position, face, 2.1, deg_to_rad(130), base, true, "attack"): Audio.play("heavy")
	else: Audio.play("whiff", 1.1, -6.0)

func _special() -> void:
	special_cd = 0.9
	attack_lock = 0.3
	_swing_fx(2.4, 180.0)
	_anim("attack3", 1.8)
	Audio.play("special")
	Juice.shake(0.04, 0.12)
	var base := Game.damage(18.0)
	_hit_arc(global_position, face, 2.4, PI, base, true, "special")

func _cast() -> void:
	_anim("cast", 1.8)
	if shards_held <= 0:
		_reclaim_nearest(); return
	cast_cd = 0.25
	var n := 1
	if "twin_firing" in Game.tools: n = 2
	for i in n:
		if shards_held <= 0: break
		shards_held -= 1
		var sh = preload("res://scripts/shard.gd").new()
		get_parent().add_child(sh)
		sh.setup(self, global_position + Vector3(0,0.7,0), face.rotated(Vector3.UP, deg_to_rad((i-0.5*(n-1))*8)))
	Audio.play("cast")

func _plea() -> void:
	if not Game.spend_plea(): return
	var g := Game.favoured_god()
	if g == "": return
	Audio.play("plea")
	Juice.shake(0.12, 0.3)
	# room-wide signature super
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e): continue
		var d: float = e.global_position.distance_to(global_position)
		if d < 7.0:
			e.take_hit(Game.damage(40.0), (e.global_position-global_position).normalized(), true, false, self)
			e.apply_status(g, 3)
	get_tree().call_group("hud", "flash_plea")

# ---------- hit resolution ----------
func _hit_arc(origin: Vector3, dir: Vector3, reach: float, arc: float, dmg: float, heavy: bool, kind: String) -> bool:
	var hit_any := false
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e): continue
		var to: Vector3 = e.global_position - origin
		to.y = 0
		var dist := to.length()
		if dist > reach + 0.6: continue
		if dist > 0.05 and dir.angle_to(to.normalized()) > arc * 0.5: continue
		var crit := false
		# backstab crit (Nyx N1 or wheel Sharp Edge)
		if (Game.backstab_crit or _has_boon("attack","N1")) and _is_behind(e, origin):
			crit = true
		var out := dmg * (1.5 if crit else 1.0)
		e.take_hit(out, (to.normalized() if dist>0.05 else dir), heavy, crit, self)
		_apply_on_hit(e, kind)
		hit_any = true
	if hit_any:
		Game.add_plea(6.0)
		Juice.hitstop(140.0 if heavy else 50.0)
	return hit_any

func _apply_on_hit(e, kind: String) -> void:
	# god statuses from the equipped boon in the matching slot
	var slotmap := {"attack":"attack","special":"special"}
	var slot: String = slotmap.get(kind, "")
	if slot != "" and Game.boons.has(slot):
		var b = Data.boon_by_id(Game.boons[slot].id)
		if b and b.has("god"):
			var stacks := 2 if slot=="special" else 1
			e.apply_status(b.god, stacks)
	# Cinderdash: dash-strike scorch handled via attack kind when hephaestus
	if kind == "attack" and Game.status_on("hephaestus") and _has_boon("attack","H1"):
		e.apply_status("hephaestus", 1)

func _dash_strike_statuses(e) -> void:
	if Game.status_on("hephaestus") and _has_boon("dash","H4"):
		e.apply_status("hephaestus", 2)

func _is_behind(e, origin: Vector3) -> bool:
	if not e.has_method("facing_dir"): return false
	var ef: Vector3 = e.facing_dir()
	var to: Vector3 = (e.global_position - origin).normalized()
	return ef.dot(to) > 0.3

func _has_boon(slot: String, id: String) -> bool:
	return Game.boons.has(slot) and Game.boons[slot].id == id

func _aoe_status(god: String, pos: Vector3, radius: float, stacks: int) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.global_position.distance_to(pos) < radius:
			e.apply_status(god, stacks)

func _drop_bloom(pos: Vector3) -> void:
	var m = preload("res://scripts/pickup.gd").new()
	get_parent().add_child(m)
	m.setup("bloom", pos)

func _spawn_decoy(pos: Vector3) -> void:
	var d := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius=0.3; sm.height=0.6
	d.mesh = sm
	d.material_override = Clay.mat(Color(0.3,0.25,0.4), 0.8, false)
	d.position = pos
	d.add_to_group("decoy")
	get_parent().add_child(d)
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_instance_valid(d): d.queue_free())

# ---------- shards reclaim ----------
func note_shard_dropped(pos: Vector3) -> void:
	shards_out.append(pos)

func _reclaim_nearest() -> void:
	for sh in get_tree().get_nodes_in_group("shard_drop"):
		if is_instance_valid(sh) and sh.global_position.distance_to(global_position) < 2.5:
			sh.reclaim()

func _physics_reclaim() -> void:
	for sh in get_tree().get_nodes_in_group("shard_drop"):
		if is_instance_valid(sh) and sh.global_position.distance_to(global_position) < 1.0:
			sh.reclaim()

# ---------- damage in ----------
func hurt(dmg: float, from: Vector3) -> void:
	if invuln > 0.0 or not alive: return
	# Shadeborn evasion passive (Nyx N7) if standing still
	if _has_passive("N7") and velocity.length() < 0.3 and randf() < 0.4:
		return
	var dead := Game.hurt(dmg)
	invuln = 0.5
	_flash_white()
	_anim("hit", 1.0)
	Juice.shake(0.08, 0.18)
	Audio.play("hurt")
	if dead:
		_die()

func _has_passive(id: String) -> bool:
	for p in Game.passives:
		if p.id == id: return true
	return false

func _anim(a: String, spd := 1.0) -> void:
	if model and model.has_method("act"): model.act(a, spd)

func _die() -> void:
	alive = false
	velocity = Vector3.ZERO
	if model and model.has_method("die"): model.die()
	get_tree().call_group("run", "on_player_death")

func _flash_white() -> void:
	if not model: return
	_set_flash(model, 1.0)
	get_tree().create_timer(0.08).timeout.connect(func(): if is_instance_valid(model): _set_flash(model, 0.0))

func _set_flash(n: Node, v: float) -> void:
	Clay.flash(n, Color(1,1,1), 2.0 * v if v > 0.5 else 0.0)

func _swing_fx(r: float, arc_deg := 120.0) -> void:
	if not _swing: return
	var key := "%.2f|%d" % [r, int(arc_deg)]
	if not _swing_cache.has(key): _swing_cache[key] = swing_mesh(r, arc_deg)
	_swing.mesh = _swing_cache[key]
	_swing.visible = true
	_swing.rotation = Vector3(0, atan2(face.x, face.z), 0)
	_swing_mat.albedo_color = SWING_COL
	if _swing_tw: _swing_tw.kill()
	_swing_tw = create_tween().set_ignore_time_scale(true)   # hitstop must not stretch the flash
	_swing_tw.tween_interval(SWING_HOLD)
	_swing_tw.tween_property(_swing_mat, "albedo_color:a", 0.0, SWING_FADE)
	_swing_tw.tween_callback(func(): if is_instance_valid(_swing): _swing.visible = false)

## flat crescent in the XZ plane, centred on +Z (the facing after rotation.y = atan2(face.x, face.z)): outer radius r,
## inner radius r - band at the middle, meeting the outer edge at both ends (a crescent, not a wedge)
static func swing_mesh(r: float, arc_deg: float) -> ArrayMesh:
	var band := minf(SWING_BAND, r * 0.15)
	var segs := 28
	var half := deg_to_rad(arc_deg) * 0.5
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in segs + 1:
		var u := float(i) / segs
		var a := -half + u * 2.0 * half
		var w := band * sin(PI * u)            # 0 at both tips, full band at the middle
		var dir := Vector3(sin(a), 0, cos(a))
		verts.append(dir * r)
		verts.append(dir * (r - w))
		if i > 0:
			var b := (i - 1) * 2
			idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## world-space triangles of the crescent that is showing (empty when hidden): the side checks project them
func swing_tris() -> Array:
	var out := []
	if not _swing or not _swing.visible or _swing.mesh == null: return out
	var a: Array = _swing.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var xf := _swing.global_transform
	for i in range(0, ix.size(), 3):
		out.append([xf * v[ix[i]], xf * v[ix[i + 1]], xf * v[ix[i + 2]]])
	return out

func _process(_d: float) -> void:
	_physics_reclaim()

func refund_dash() -> void:
	# called by enemy.gd on kill (Shadeborn / N6) — ready one dash charge again
	for i in dash_cd.size():
		if dash_cd[i] > 0.0:
			dash_cd[i] = 0.0
			return
