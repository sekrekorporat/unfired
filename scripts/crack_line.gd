extends Node3D
## Round 6 (spec 6 M1.5, plane II "Smoke Chamber" = burnout): a quartz-crack line in the floor. Clay passing ~573 °C
## goes through quartz inversion and can crack; here the floor shows it. A jagged strip 3-6 m long, 0.08 m wide, its
## emission in the plane's glow colour idles at 0.3, every 6-9 s (own clock) ramps to 2.0 over 1.2 s, then flashes
## white for 0.1 s ("the snap"). Visual only this round (no damage, no sound): hazards come in round 7.

const IDLE := 0.3
const PEAK := 2.0
const RAMP := 1.2
const SNAP := 0.1

var glow := Color(1.0, 0.45, 0.15)
var length_m := 4.0
var wait := 7.0            # seconds at idle before the next ramp
var t := 0.0               # time in the current cycle
var energy := IDLE         # current emission energy (tests read it)
var _mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()

func setup(c: Color, len_m: float, seed_v: int) -> void:
	glow = c; length_m = len_m
	_rng.seed = seed_v
	wait = _rng.randf_range(6.0, 9.0)
	t = _rng.randf_range(0.0, wait)   # each line on its own clock
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = glow.darkened(0.35)
	_mat.emission_enabled = true
	_mat.emission = glow
	_mat.emission_energy_multiplier = IDLE
	# jagged: 5-8 segments, each turned up to +-28 deg from the line's heading
	var n := _rng.randi_range(5, 8)
	var seg := length_m / n
	var p := Vector3.ZERO
	var head := 0.0
	for i in n:
		var a := head + _rng.randf_range(-0.5, 0.5)
		var dir := Vector3(cos(a), 0, sin(a))
		var m := MeshInstance3D.new()
		var b := BoxMesh.new(); b.size = Vector3(seg + 0.06, 0.02, 0.08)
		m.mesh = b; m.material_override = _mat
		m.position = p + dir * seg * 0.5 + Vector3(0, 0.012, 0)
		m.rotation.y = -a
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		p += dir * seg
	_apply()

## For a fixed shot: jump to `s` seconds into the ramp (RAMP = the peak, just before the snap).
func set_phase_ramp(s: float) -> void:
	t = wait + clampf(s, 0.0, RAMP + SNAP)
	_apply()

func _process(dt: float) -> void:
	t += dt
	if t >= wait + RAMP + SNAP:
		t = 0.0
		wait = _rng.randf_range(6.0, 9.0)
	_apply()

func _apply() -> void:
	if _mat == null: return
	if t < wait:
		energy = IDLE; _mat.emission = glow
	elif t < wait + RAMP:
		var k := (t - wait) / RAMP
		energy = lerpf(IDLE, PEAK, k * k); _mat.emission = glow
	else:
		energy = 3.0; _mat.emission = Color(1, 1, 1)   # the snap
	_mat.emission_energy_multiplier = energy
