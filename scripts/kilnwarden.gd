extends CharacterBody3D
class_name Kilnwarden
## Final boss. 3 phases: slam sweeps, radial kiln-fire burst, summon adds + charge.
## Telegraphs every attack. Emits boss_hp for the HUD bar; drops to the surface on death.

signal boss_hp(hp, maxhp)
signal boss_defeated()

var hp := 900.0
var maxhp := 900.0
var alive := true
var model: Node3D
var player: Node = null
var state := "idle"
var timer := 0.0
var cd := 1.2
var phase := 1
var said_half := false
var _tele: MeshInstance3D
var killed_by_scorch := false
var _dn_burst := []          # round 4 (A1.3): numbers stack upward like the enemies'

func _ready() -> void:
	add_to_group("enemy")
	add_to_group("boss")
	maxhp *= Game.enemy_hp_mult
	hp = maxhp
	model = Clay.figure("boss")
	add_child(model)
	add_child(FX.blob_shadow(2.9, 0.55))   # round 4 (A2.4): ground shadow about 1.2x the Kilnwarden's width
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 1.4; cap.height = 3.0
	col.shape = cap; col.position.y = 1.6
	add_child(col)
	_tele = MeshInstance3D.new(); _tele.visible = false
	add_child(_tele)
	get_tree().call_group("run", "boss_line", "boss_intro")
	emit_signal("boss_hp", hp, maxhp)

func facing_dir() -> Vector3:
	return (model.transform.basis.z if model else Vector3.FORWARD)

func _physics_process(delta: float) -> void:
	if not alive: return
	var pls := get_tree().get_nodes_in_group("player")
	player = pls[0] if not pls.is_empty() else null
	if player == null or not is_instance_valid(player): return
	var to: Vector3 = player.global_position - global_position; to.y = 0
	var dist := to.length()
	if to.length() > 0.1 and model:
		model.rotation.y = atan2(to.x, to.z)
	cd = max(0.0, cd - delta)
	var _ph0 := phase
	if phase == 1 and hp < maxhp * 0.66: phase = 2
	if phase <= 2 and hp < maxhp * 0.5 and not said_half:
		said_half = true
		get_tree().call_group("run", "boss_line", "boss_half")
	if hp < maxhp * 0.33: phase = 3
	if phase != _ph0: Audio.play_at("bossphase", global_position)   # SOUND 3 item 1: only on the frame the phase changes
	if model and model.has_method("set_glow"): model.set_glow(1.0 + (phase - 1) * 0.7 + (0.6 if state == "wind" else 0.0))

	match state:
		"idle":
			if dist > 3.5:
				velocity = to.normalized() * 2.0
			else:
				velocity = Vector3.ZERO
			move_and_slide()
			if cd <= 0.0:
				_pick_attack(dist)
		"wind":
			timer -= delta
			if timer <= 0.0: _resolve()
		_:
			pass

func _pick_attack(dist: float) -> void:
	var opts := ["slam"]
	if phase >= 1: opts.append("burst")
	if phase >= 2: opts.append("adds")
	if phase >= 3: opts.append("charge")
	var a: String = opts[randi() % opts.size()]
	state = "wind"
	_pending = a
	match a:
		"slam": timer = 0.6; _tele_cone(4.0, 100)
		"burst": timer = 0.8; _tele_ring(6.0)
		"adds": timer = 0.5; _tele_ring(2.0)
		"charge": timer = 0.7; _tele_line()
	Audio.play_at("tell", global_position, 0.7)   # SOUND 3 item 1: audible wind-up
	_flash(Color(1,0.3,0.1))

var _pending := ""

func _resolve() -> void:
	_tele.visible = false
	state = "cd"
	cd = {"slam":1.4,"burst":1.8,"adds":2.4,"charge":1.6}.get(_pending, 1.5)
	if model and model.has_method("act"):
		model.act({"slam":"slam","burst":"roar","adds":"cast","charge":"lunge"}.get(_pending, "slam"), 1.5)
	if _pending == "adds": Audio.play_at("cast", global_position, 0.7)
	else: Audio.play_at("explode", global_position, 0.8)
	match _pending:
		"slam":
			Juice.shake(0.1, 0.2)
			if player and global_position.distance_to(player.global_position) < 4.2:
				player.hurt(18.0 * Game.enemy_dmg_mult, (player.global_position-global_position).normalized())
		"burst":
			Juice.shake(0.12, 0.25)
			if player and global_position.distance_to(player.global_position) < 6.0:
				player.hurt(22.0 * Game.enemy_dmg_mult, (player.global_position-global_position).normalized())
		"adds":
			get_tree().call_group("run", "spawn_adds", 2, global_position)
		"charge":
			if player:
				var dir: Vector3 = (player.global_position - global_position); dir.y = 0
				velocity = dir.normalized() * 16.0
				move_and_slide()
				if global_position.distance_to(player.global_position) < 2.0:
					player.hurt(20.0 * Game.enemy_dmg_mult, dir.normalized())
	get_tree().create_timer(0.4).timeout.connect(func(): if alive: state = "idle")

func apply_status(_g: String, _s: int) -> void:
	pass  # boss ignores statuses in v1 (takes raw damage + scorch handled on death)

func take_hit(amount: float, dir: Vector3, heavy: bool, crit: bool, _src: Node) -> void:
	if not alive: return
	var shown := minf(amount, maxf(hp, 0.0))   # no overkill numbers
	hp -= amount
	if Game.boons.get("attack",{}).get("id","")=="H1" or Game.boons.get("cast",{}).get("id","")=="H3":
		killed_by_scorch = true  # player had a scorch source equipped at kill-time
	var dn = preload("res://scripts/damage_number.gd").new()
	get_parent().add_child(dn)
	dn.show_num(shown, global_position + Vector3(0,3.0,0), crit, heavy, _dn_burst)   # round 5: +0.5-0.7 m glyph gap added by damage_number.gd
	_flash(Color(1,1,1))
	# round 4 (A1.4): hit spark 3.8 m wide (265 px; the boss's widest box was 168 px)
	if is_inside_tree(): FX.hit_spark(get_parent(), global_position + Vector3(0, 2.0, 0), 3.8 * (1.2 if heavy or crit else 1.0), heavy or crit)
	emit_signal("boss_hp", hp, maxhp)
	if hp <= 0.0:
		_die()

func _die() -> void:
	alive = false
	remove_from_group("enemy")
	if killed_by_scorch:
		Save.data.ledger_prog["L4_done"] = true
	get_tree().call_group("run", "boss_line", "boss_die")
	emit_signal("boss_defeated")
	Juice.shake(0.15, 0.5)
	Audio.play_at("shatter", global_position, 0.6)   # SOUND 3 item 1
	Audio.play_at("death", global_position, 0.8)
	var e = preload("res://scripts/pickup.gd").new()
	get_parent().add_child(e); e.setup("ember", global_position, 15)
	if model and model.has_method("die"): model.die()
	FX.burst(get_parent(), global_position + Vector3(0, 2.0, 0), Color(1.0, 0.5, 0.15), 60)
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(self, "scale", Vector3(1.3,0.05,1.3), 0.5)
	tw.tween_callback(queue_free)

# ---- telegraphs ----
# round 4 (A2.6): the boss's telegraphs get a pale rim and a deep crimson fill (the orange fill vanished under the
# orange Kilnwarden: boss dE vs telegraph fill >= 30)
const TELE_FILL := Color(0.85, 0.10, 0.22)
## round 5 (A1.4, eval 4: 05b red / orange share 14 %, slam disc ~830 px of solid stripes): fill alpha 0.35 so the
## floor shows through; the pale 0.14 m rim stays at full strength.
const TELE_FILL_A := 0.35
func _mk_tele(_c: Color, shape := 0, half := Vector2.ONE) -> Material:
	return FX.tele_mat(TELE_FILL, shape, half, 0.14, TELE_FILL_A)
func _tele_cone(reach: float, _deg: int) -> void:
	var pm := PrismMesh.new(); pm.size = Vector3(4.0, 0.05, reach)
	_tele.mesh = pm; _tele.material_override = _mk_tele(Color(1,0.3,0.1), 1, Vector2(2.0, reach * 0.5))
	_tele.position = (player.global_position-global_position).normalized()*reach*0.5 + Vector3(0,0.06,0)
	_tele.rotation.y = model.rotation.y
	_tele.visible = true
func _tele_ring(r: float) -> void:
	var cy := CylinderMesh.new(); cy.top_radius=r; cy.bottom_radius=r; cy.height=0.05
	_tele.mesh = cy; _tele.material_override = _mk_tele(Color(1,0.5,0.1), 2, Vector2(r, r))
	_tele.position = Vector3(0,0.06,0); _tele.rotation.y = 0
	_tele.visible = true
func _tele_line() -> void:
	var bm := BoxMesh.new(); bm.size = Vector3(1.2, 0.05, 12.0)
	_tele.mesh = bm; _tele.material_override = _mk_tele(Color(1,0.2,0.1), 1, Vector2(0.6, 6.0))
	var d: Vector3 = (player.global_position-global_position); d.y=0
	_tele.position = d.normalized()*6.0 + Vector3(0,0.06,0)
	_tele.rotation.y = atan2(d.x, d.z)
	_tele.visible = true

func _flash(c: Color) -> void:
	Clay.flash(model, c, 1.0)
	get_tree().create_timer(0.08).timeout.connect(func(): _clear())
func _clear() -> void:
	Clay.flash(model, Color.BLACK, 0.0)
