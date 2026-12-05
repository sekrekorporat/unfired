class_name ClayPot
extends Node3D
## ClayPot — the swell exploder: a pot-bellied kiln-jar on stubby clay legs, its glaze cracked
## over a molten core. Waddles while moving, swells and glows hotter while winding up.

var body: MeshInstance3D
var core_mats: Array = []
var glows: Array = []
var dead := false
var _t := 0.0
var _base := Vector3(0.95, 0.95, 0.95)

func build() -> void:
	var clay := Clay.mat(Color(0.74, 0.46, 0.20), 0.6, true, 0.02)
	var dark := Clay.mat(Color(0.18, 0.10, 0.07), 0.4, true, 0.012)
	body = Clay.pot(Clay.BELLY, clay, _base, Vector3(0, 0.2, 0))
	add_child(body)
	# painted dark meander band + lip
	body.add_child(Clay._mi(Clay._cyl(0.505, 0.505, 0.08, 20), dark, Vector3(0, 0.45, 0)))
	# glowing cracks (thin emissive slivers on the belly)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		var c := Clay._mi(Clay._box(Vector3(0.03, 0.34, 0.02)), Clay.glow(Color(1.0, 0.55, 0.12), 3.0),
			Vector3(sin(a) * 0.49, 0.52 + 0.06 * (i % 2), cos(a) * 0.49))
		c.rotation = Vector3(0, a, 0.35 * (1 if i % 2 == 0 else -1))
		body.add_child(c); glows.append(c)
	# fuse-wick glow at the mouth
	var w := Clay._mi(Clay._sph(0.11), Clay.glow(Color(1.0, 0.75, 0.25), 4.0), Vector3(0, 1.02, 0))
	body.add_child(w); glows.append(w)
	# handles
	for s in [-1, 1]:
		var h := Clay._mi(TorusMesh.new(), clay, Vector3(0.42 * s, 0.75, 0), Vector3(0.18, 0.18, 0.18))
		h.rotation_degrees = Vector3(90, 0, 0)
		(h.mesh as TorusMesh).inner_radius = 0.6; (h.mesh as TorusMesh).outer_radius = 1.0
		body.add_child(h)
	# stubby legs
	for s in [-1, 1]:
		add_child(Clay._mi(Clay._cap(0.09, 0.32), dark, Vector3(0.18 * s, 0.14, 0)))

func act(_what: String, _spd := 1.0) -> void:
	pass

func die() -> void:
	dead = true

func busy() -> bool:
	return false

func set_glow(mult: float) -> void:
	for g in glows:
		if is_instance_valid(g): (g.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 * mult

func _process(dt: float) -> void:
	if dead: return
	_t += dt
	var p := get_parent()
	var winding: bool = p != null and "state" in p and p.state == "wind"
	var v := Vector3.ZERO
	if p is CharacterBody3D: v = (p as CharacterBody3D).velocity
	var moving := Vector2(v.x, v.z).length() > 0.5
	if winding:
		var s := 1.0 + 0.12 * sin(_t * 30.0) + 0.15
		body.scale = _base * Vector3(s, 1.0 + (s - 1.0) * 0.6, s)
		set_glow(2.0 + sin(_t * 30.0))
	else:
		body.scale = body.scale.lerp(_base, clamp(dt * 8.0, 0, 1))
		set_glow(1.0 + 0.3 * sin(_t * 4.0))
	if moving:
		body.rotation.z = sin(_t * 14.0) * 0.14
		body.position.y = 0.2 + abs(sin(_t * 14.0)) * 0.06
	else:
		body.rotation.z = lerp(body.rotation.z, 0.0, clamp(dt * 6.0, 0, 1))
		body.position.y = 0.2 + sin(_t * 2.0) * 0.015
