class_name Clay
## Clay — procedural low-poly terracotta/glaze art kit. No external assets needed.
## Builds glaze materials (rim sheen + inverted-hull outline) and simple clay figures.

const TERRACOTTA := Color(0.78, 0.38, 0.26)
const TERRA_DARK := Color(0.52, 0.24, 0.17)
const BONE := Color(0.86, 0.80, 0.68)

static func mat(tint: Color, rim: float = 0.5, outline := true, out_w := 0.012) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.55
	m.metallic = 0.0
	m.rim_enabled = true
	m.rim = rim
	m.rim_tint = 0.3
	if outline:
		var o := StandardMaterial3D.new()
		o.albedo_color = Color(0.08, 0.04, 0.03)
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = out_w
		m.next_pass = o
	return m

static func _mi(mesh: Mesh, m: Material, pos := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	return mi

static func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = sz; return b
static func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 10; s.rings = 6; return s
static func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = h; c.radial_segments = 10; c.rings = 4; return c
static func _cyl(rt: float, rb: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = 10; return c

# Returns a Node3D model centred at feet (y=0 ground), facing +Z.
static func figure(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"player":
			var body := Clay.mat(TERRACOTTA, 0.6)
			var trim := Clay.mat(Color(0.33, 0.55, 0.62), 0.7)  # glaze sash
			root.add_child(_mi(_cap(0.26, 0.7), body, Vector3(0, 0.62, 0)))
			root.add_child(_mi(_sph(0.22), body, Vector3(0, 1.12, 0)))
			root.add_child(_mi(_box(Vector3(0.5, 0.12, 0.08)), trim, Vector3(0, 0.78, 0)))
			# little forward nose to read facing
			root.add_child(_mi(_box(Vector3(0.08, 0.08, 0.14)), trim, Vector3(0, 1.12, 0.2)))
		"lunger":  # lean, sharp, fast — cracked spear-child
			var m := Clay.mat(Color(0.80, 0.33, 0.22), 0.5)
			root.add_child(_mi(_cap(0.18, 0.8), m, Vector3(0, 0.6, 0)))
			root.add_child(_mi(_cyl(0.0, 0.18, 0.4), m, Vector3(0, 1.15, 0)))  # spike head
			root.add_child(_mi(_box(Vector3(0.1, 0.1, 0.5)), m, Vector3(0, 0.75, 0.3)))  # lunge arm
		"lobber":  # round pot thrower
			var m := Clay.mat(Color(0.70, 0.45, 0.30), 0.5)
			root.add_child(_mi(_sph(0.42), m, Vector3(0, 0.5, 0)))
			root.add_child(_mi(_cyl(0.18, 0.26, 0.2), m, Vector3(0, 0.95, 0)))  # neck/mouth
			root.add_child(_mi(_sph(0.12), m, Vector3(0.44, 0.55, 0)))
			root.add_child(_mi(_sph(0.12), m, Vector3(-0.44, 0.55, 0)))
		"brute":   # big blocky slammer
			var m := Clay.mat(Color(0.60, 0.30, 0.22), 0.4)
			root.add_child(_mi(_box(Vector3(0.9, 1.0, 0.7)), m, Vector3(0, 0.6, 0)))
			root.add_child(_mi(_box(Vector3(0.5, 0.4, 0.5)), m, Vector3(0, 1.3, 0)))
			root.add_child(_mi(_box(Vector3(0.3, 0.7, 0.3)), m, Vector3(0.7, 0.7, 0.2)))  # club arm
		"exploder":  # round, swells
			var m := Clay.mat(Color(0.85, 0.52, 0.20), 0.6)
			root.add_child(_mi(_sph(0.5), m, Vector3(0, 0.55, 0)))
			root.add_child(_mi(_sph(0.1), m, Vector3(0, 1.05, 0)))
		"elite":   # twice-fired, armoured brute variant
			var m := Clay.mat(Color(0.45, 0.33, 0.55), 0.6)
			root.add_child(_mi(_box(Vector3(1.0, 1.1, 0.8)), m, Vector3(0, 0.7, 0)))
			root.add_child(_mi(_box(Vector3(0.6, 0.45, 0.6)), m, Vector3(0, 1.45, 0)))
			root.add_child(_mi(_box(Vector3(1.1, 0.2, 0.9)), Clay.mat(Color(0.3,0.22,0.4),0.8), Vector3(0, 1.1, 0)))  # pauldron shell
		"boss":    # Kilnwarden — giant cracked urn-golem
			var m := Clay.mat(Color(0.72, 0.30, 0.20), 0.5, true, 0.02)
			var glow := Clay.mat(Color(1.0, 0.55, 0.2), 1.0, false)
			glow.emission_enabled = true
			glow.emission = Color(1.0, 0.45, 0.1)
			glow.emission_energy_multiplier = 2.0
			root.add_child(_mi(_cyl(0.9, 1.6, 2.4), m, Vector3(0, 1.3, 0)))   # urn body
			root.add_child(_mi(_cyl(1.2, 0.8, 0.5), m, Vector3(0, 2.7, 0)))   # rim/shoulders
			root.add_child(_mi(_sph(0.5), m, Vector3(0, 3.1, 0)))             # head
			root.add_child(_mi(_box(Vector3(0.3, 0.3, 0.3)), glow, Vector3(0, 1.3, 1.55)))  # kiln-crack core
			root.add_child(_mi(_cap(0.25, 1.6), m, Vector3(1.7, 1.4, 0)))     # arm
			root.add_child(_mi(_cap(0.25, 1.6), m, Vector3(-1.7, 1.4, 0)))
		_:
			root.add_child(_mi(_cap(0.26, 0.7), Clay.mat(TERRACOTTA), Vector3(0, 0.6, 0)))
	return root

# Flat ground tile + low walls for a room; room is sz x sz centred at origin.
static func room_floor(sz: float) -> MeshInstance3D:
	var m := Clay.mat(Color(0.40, 0.25, 0.20), 0.1, false)
	m.roughness = 0.9
	var mi := _mi(_box(Vector3(sz, 0.4, sz)), m, Vector3(0, -0.2, 0))
	return mi

static func wall_seg(len: float, pos: Vector3, yaw: float) -> MeshInstance3D:
	var m := Clay.mat(Color(0.34, 0.20, 0.16), 0.2, true, 0.02)
	var mi := _mi(_box(Vector3(len, 1.6, 0.5)), m, pos + Vector3(0, 0.8, 0))
	mi.rotation.y = yaw
	return mi
