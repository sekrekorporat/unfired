extends RefCounted
## Round 5 (spec 5 M3.2): one reward door of a run room. It points at one of the three gates env.gd builds on the
## north wall, carries the reward it leads to (an entry of RunController.pending_doors) and is lit or dark.
## The hero picks a lit door by standing within NEAR m of its threshold and pressing E (run.gd _process).

const NEAR := 2.2

var index := 0                # 0 = west (x -7), 1 = centre, 2 = east (x +7)
var gate: Node3D              # the gate frame env.gd built
var veil: MeshInstance3D
var light: OmniLight3D
var spill: MeshInstance3D      # round 6 (spec 6 M2): the threshold glow, visible only while lit
var reward := {}              # {"type", "label", "short"}; empty while dark
var pick := -1                # index into pending_doors
var lit := false

## the floor point the hero walks to (just in front of the veil)
func threshold() -> Vector3:
	return gate.global_position + Vector3(0, 0, 1.0) if is_instance_valid(gate) else Vector3.ZERO

## where the emblem hangs (above the lintel ornament)
func top() -> Vector3:
	return gate.global_position + Vector3(0, 5.7, 0.4) if is_instance_valid(gate) else Vector3.ZERO

func near(p: Vector3) -> bool:
	if not lit or not is_instance_valid(gate): return false
	var t := threshold()
	return Vector2(p.x - t.x, p.z - t.z).length() < NEAR

func set_lit(on: bool) -> void:
	lit = on
	if not on:
		reward = {}; pick = -1
	if is_instance_valid(veil):
		var m := veil.material_override as StandardMaterial3D
		if m:
			var g: Color = veil.get_meta("glow", Color(1.0, 0.7, 0.35))
			# round 6 (spec 6 M2): a dark door is a dark opening (emission 0.15 <= 0.3), a lit one a glowing doorway (3.2)
			m.albedo_color = g.lightened(0.45) if on else g * 0.10
			m.emission = g.lightened(0.3) if on else g * 0.2
			m.emission_energy_multiplier = 3.2 if on else 0.15
	if is_instance_valid(light):
		light.light_energy = 4.5 if on else 0.35
	if is_instance_valid(spill):
		spill.visible = on
