extends Node3D
## Lobbed enemy projectile — arcs to a fixed target, AoE on landing (telegraph shown at wind-up).
var src: Node = null
var start := Vector3.ZERO
var target := Vector3.ZERO
var t := 0.0
var dur := 0.9
var dmg := 10.0
var radius := 1.3
var _mi: MeshInstance3D

func setup(s: Node, from: Vector3, to: Vector3, d: float) -> void:
	src = s; start = from; target = to; target.y = 0; dmg = d
	position = from
	_mi = MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.22; sm.height = 0.44
	_mi.mesh = sm
	var m := Clay.mat(Color(0.7,0.4,0.25), 0.6, false)
	m.emission_enabled = true; m.emission = Color(1,0.4,0.2); m.emission_energy_multiplier = 1.0
	_mi.material_override = m
	add_child(_mi)

func _physics_process(delta: float) -> void:
	t += delta / dur
	if t >= 1.0:
		_land(); return
	var p := start.lerp(target, t)
	p.y = start.y + sin(t * PI) * 3.0
	position = p

func _land() -> void:
	Juice.shake(0.03, 0.08)
	var pls := get_tree().get_nodes_in_group("player")
	if not pls.is_empty() and is_instance_valid(pls[0]):
		if pls[0].global_position.distance_to(target) < radius:
			pls[0].hurt(dmg, (pls[0].global_position - target).normalized())
	Audio.play("explode", 1.3)
	queue_free()
