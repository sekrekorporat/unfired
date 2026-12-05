extends Node3D
## Clay-shard cast projectile. Flies, lodges in the first enemy, drops as reclaimable on death/timeout.
var vel := Vector3.ZERO
var speed := 18.0
var owner_p: Node = null
var lodged: Node = null
var life := 5.0
var flying := true
var _mesh: MeshInstance3D

func setup(p: Node, pos: Vector3, dir: Vector3) -> void:
	owner_p = p
	position = pos
	vel = dir.normalized() * speed
	_mesh = MeshInstance3D.new()
	var pm := PrismMesh.new(); pm.size = Vector3(0.18, 0.5, 0.18)
	_mesh.mesh = pm
	_mesh.material_override = Clay.mat(Color(0.8,0.5,0.35), 0.6, false)
	add_child(_mesh)

func _physics_process(delta: float) -> void:
	if flying:
		position += vel * delta
		_mesh.rotate_x(12.0 * delta)
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and e.global_position.distance_to(global_position) < 0.8:
				_lodge(e); break
		life -= delta
		if life <= 0.0 or position.length() > 40.0:
			_drop()
	elif lodged and is_instance_valid(lodged):
		global_position = lodged.global_position + Vector3(0, 0.8, 0)
		life -= delta
		# Emberlodge / Seedshard ticks
		if Game.status_on("hephaestus") and _cast_is("H3"):
			lodged.apply_status("hephaestus", 0)  # keep burn alive
		if life <= 0.0:
			_drop()
	else:
		_drop()

func _cast_is(id: String) -> bool:
	return Game.boons.has("cast") and Game.boons["cast"].id == id

func _lodge(e) -> void:
	flying = false
	lodged = e
	life = 5.0
	var dmg := Game.damage(8.0)
	var crit := false
	e.take_hit(dmg, vel.normalized(), false, crit, owner_p)
	# cast-slot god status
	if Game.boons.has("cast"):
		var b = Data.boon_by_id(Game.boons["cast"].id)
		if b and b.has("god"):
			e.apply_status(b.god, 2)
	Game.add_plea(3.0)

func _drop() -> void:
	flying = false
	lodged = null
	add_to_group("shard_drop")
	global_position.y = 0.3
	set_physics_process(true)

func reclaim() -> void:
	if owner_p and is_instance_valid(owner_p):
		owner_p.shards_held = min(3, owner_p.shards_held + 1)
	queue_free()
