extends Node3D
## Pickup — Bloom mote (heal) or Shard/Ember/Obol currency drop. Collected by walking over.
var kind := "bloom"
var value := 4.0
var _t := 0.0

func setup(k: String, pos: Vector3, v: float = 4.0) -> void:
	kind = k; value = v; position = pos; position.y = 0.4
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.18; sm.height = 0.36
	mi.mesh = sm
	var col: Color = {
		"bloom": Color(0.5,0.9,0.4), "shard": Color(0.8,0.8,0.9),
		"ember": Color(1.0,0.5,0.2), "obol": Color(0.9,0.8,0.3)}.get(kind, Color.WHITE)
	var m := Clay.mat(col, 1.0, false)
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 1.5
	mi.material_override = m
	add_child(mi)
	add_to_group("pickup")

func _physics_process(delta: float) -> void:
	_t += delta
	position.y = 0.4 + sin(_t * 3.0) * 0.08
	rotate_y(delta * 2.0)
	var pls := get_tree().get_nodes_in_group("player")
	if pls.is_empty(): return
	var p = pls[0]
	if not is_instance_valid(p): return
	var d: float = p.global_position.distance_to(global_position)
	if d < 4.0 and kind != "bloom":
		# magnet currency
		position = position.lerp(p.global_position + Vector3(0,0.4,0), delta * 6.0)
	if d < 0.8:
		_collect(p)

func _collect(p) -> void:
	match kind:
		"bloom":
			var heal := value
			if _has_passive("D6"): heal *= 1.5
			Game.heal(heal)
			Save.bump("bloom_motes", 1)
			if _has_passive("D6") and randf() < 0.2: Game.add_shards(1)
		"shard": Game.add_shards(int(value))
		"ember": Game.add_embers(int(value))
		"obol": Game.add_obols(int(value))
	Audio.play("pickup")
	queue_free()

func _has_passive(id: String) -> bool:
	for pa in Game.passives:
		if pa.id == id: return true
	return false
