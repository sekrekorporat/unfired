class_name Clay
## Clay — UNFIRED art kit (v2). Toon-shaded clay/glaze materials with an ink outline,
## lathe-turned pottery meshes, rigged clay figures (CC0 Quaternius mannequin, see CREDITS)
## dressed per archetype, and the small procedural props used by Env.

const TERRACOTTA := Color(0.78, 0.38, 0.26)
const TERRA_DARK := Color(0.52, 0.24, 0.17)
const BONE := Color(0.86, 0.80, 0.68)
const INK := Color(0.045, 0.02, 0.025)

static var _noise_tex: Texture2D = null

static func _mottle() -> Texture2D:
	if _noise_tex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.035
		n.fractal_octaves = 4
		var t := NoiseTexture2D.new()
		t.width = 256; t.height = 256; t.seamless = true
		t.noise = n
		var g := Gradient.new()
		g.set_color(0, Color(0.80, 0.80, 0.80))
		g.set_color(1, Color(1.0, 1.0, 1.0))
		t.color_ramp = g
		_noise_tex = t
	return _noise_tex

## Toon clay material: banded (toon) diffuse, toon spec glint, coloured rim light,
## hand-mottled albedo and an inverted-hull ink outline pass.
static func mat(tint: Color, rim: float = 0.5, outline := true, out_w := 0.012) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _mottle()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.62
	m.metallic = 0.0
	m.metallic_specular = 0.35
	m.rim_enabled = true
	m.rim = clamp(rim + 0.25, 0.0, 1.0)
	m.rim_tint = 0.55
	if outline:
		m.next_pass = ink(out_w)
	return m

static func ink(w: float) -> StandardMaterial3D:
	var o := StandardMaterial3D.new()
	o.albedo_color = INK
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = w
	return o

## Round 4 (spec 4 M1.4): ink outline whose width drops on the head. The inverted hull traced the nose and cheek of a
## 3/4-turned face as a thick black line by the mouth (Ananke, Nyx portraits). Vertex colour R = 1 on the body,
## 0 on the head (set by ClayRig._face_mask from the rest-pose height): body keeps `w`, the face gets `w_face`.
## A mesh without vertex colours reads COLOR = white, so it gets the full body width.
static var _ink_face_sh: Shader = null
static func ink_face(w: float, w_face := 0.0022) -> ShaderMaterial:
	if _ink_face_sh == null:
		_ink_face_sh = Shader.new()
		_ink_face_sh.code = "shader_type spatial;\nrender_mode unshaded, cull_front;\nuniform vec4 ink_col : source_color = vec4(0.045, 0.02, 0.025, 1.0);\nuniform float w = 0.008;\nuniform float w_face = 0.0022;\nvoid vertex() { VERTEX += NORMAL * mix(w_face, w, COLOR.r); }\nvoid fragment() { if (COLOR.a < 0.5) discard; ALBEDO = ink_col.rgb; }\n"
	var m := ShaderMaterial.new()
	m.shader = _ink_face_sh
	m.set_shader_parameter("ink_col", INK)
	m.set_shader_parameter("w", w)
	m.set_shader_parameter("w_face", w_face)
	return m

## Round 5 (spec 5 M1.2): the sculpted body of a robed speaker with its legs cut away below mid-thigh (vertex
## alpha 0 there, written by ClayRig._face_mask), toon-shaded like the duplicated outfit materials.
static var _cut_sh: Shader = null
static func cut_body(tex: Texture2D, tint: Color, ink_pass: Material) -> ShaderMaterial:
	if _cut_sh == null:
		_cut_sh = Shader.new()
		_cut_sh.code = "shader_type spatial;\nrender_mode diffuse_toon, specular_toon;\nuniform vec4 tint : source_color = vec4(1.0);\nuniform sampler2D tex : source_color, hint_default_white;\nvoid fragment() { if (COLOR.a < 0.5) discard; ALBEDO = texture(tex, UV).rgb * tint.rgb; ROUGHNESS = 0.8; SPECULAR = 0.3; RIM = 0.45; RIM_TINT = 0.5; }\n"
	var m := ShaderMaterial.new()
	m.shader = _cut_sh
	m.set_shader_parameter("tint", tint)
	if tex: m.set_shader_parameter("tex", tex)
	m.next_pass = ink_pass
	return m

## Glowing glaze / kiln-crack material (emissive, no outline).
static func glow(c: Color, energy := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

## Every MeshInstance3D under n (recursive) — used for hit-flash / tint.
static func meshes(n: Node) -> Array:
	var out := []
	if n == null: return out
	for c in n.get_children():
		if c is MeshInstance3D: out.append(c)
		out.append_array(meshes(c))
	return out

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
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 16; s.rings = 10; return s
static func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = h; c.radial_segments = 14; c.rings = 6; return c
static func _cyl(rt: float, rb: float, h: float, seg := 14) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = seg; return c

## Lathe-turned mesh from a profile of Vector2(radius, height) points, bottom→top.
static func lathe(profile: PackedVector2Array, seg := 20) -> ArrayMesh:
	if profile.size() > 1 and profile[profile.size() - 1].y < profile[0].y:
		profile.reverse()   # profiles are walked bottom→top so faces point outward
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in profile.size() - 1:
		var a := profile[i]; var b := profile[i + 1]
		for s in seg:
			var t0 := TAU * float(s) / seg
			var t1 := TAU * float(s + 1) / seg
			var p00 := Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x)
			var p01 := Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x)
			var p10 := Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)
			var p11 := Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x)
			st.set_uv(Vector2(float(s) / seg, a.y)); st.add_vertex(p00)
			st.set_uv(Vector2(float(s + 1) / seg, a.y)); st.add_vertex(p01)
			st.set_uv(Vector2(float(s) / seg, b.y)); st.add_vertex(p10)
			st.set_uv(Vector2(float(s + 1) / seg, a.y)); st.add_vertex(p01)
			st.set_uv(Vector2(float(s + 1) / seg, b.y)); st.add_vertex(p11)
			st.set_uv(Vector2(float(s) / seg, b.y)); st.add_vertex(p10)
	st.generate_normals()
	return st.commit()

# Pottery profiles (radius, height), unit-ish scale.
const AMPHORA := [Vector2(0.0,0.0), Vector2(0.12,0.0), Vector2(0.2,0.08), Vector2(0.34,0.35), Vector2(0.36,0.55), Vector2(0.28,0.8), Vector2(0.12,0.95), Vector2(0.1,1.1), Vector2(0.16,1.16), Vector2(0.0,1.16)]
const BELLY := [Vector2(0.0,0.0), Vector2(0.2,0.0), Vector2(0.42,0.18), Vector2(0.5,0.45), Vector2(0.44,0.72), Vector2(0.24,0.88), Vector2(0.2,0.96), Vector2(0.26,1.02), Vector2(0.0,1.02)]
const URN := [Vector2(0.0,0.0), Vector2(0.55,0.0), Vector2(0.48,0.15), Vector2(0.8,0.6), Vector2(0.9,1.1), Vector2(0.75,1.6), Vector2(0.5,1.85), Vector2(0.62,2.0), Vector2(0.0,2.0)]
const BOWL := [Vector2(0.0,0.0), Vector2(0.2,0.0), Vector2(0.45,0.15), Vector2(0.55,0.32), Vector2(0.5,0.34), Vector2(0.0,0.2)]

static func pot(profile: Array, m: Material, scale := Vector3.ONE, pos := Vector3.ZERO) -> MeshInstance3D:
	return _mi(lathe(PackedVector2Array(profile)), m, pos, scale)

# ---------------------------------------------------------------- figures
## Returns a Node3D model centred at feet (y=0), facing +Z. Humanoids are ClayRig
## (animated); the exploder is a ClayPot.
static func figure(kind: String) -> Node3D:
	match kind:
		"exploder":
			var p := ClayPot.new()
			p.build()
			return p
		_:
			var r := ClayRig.new()
			r.build(kind)
			return r

# ---------------------------------------------------------------- legacy room bits (hub fallback)
static func room_floor(sz: float) -> MeshInstance3D:
	var m := Clay.mat(Color(0.40, 0.25, 0.20), 0.1, false)
	m.roughness = 0.9
	return _mi(_box(Vector3(sz, 0.4, sz)), m, Vector3(0, -0.2, 0))

static func wall_seg(len: float, pos: Vector3, yaw: float) -> MeshInstance3D:
	var m := Clay.mat(Color(0.34, 0.20, 0.16), 0.2, true, 0.02)
	var mi := _mi(_box(Vector3(len, 1.6, 0.5)), m, pos + Vector3(0, 0.8, 0))
	mi.rotation.y = yaw
	return mi

## Hit-flash: set emission on the shaded clay parts only (glow parts and ink keep theirs).
static func flash(model: Node, c: Color, energy: float) -> void:
	for mi in meshes(model):
		var m = mi.material_override
		if m is StandardMaterial3D and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			m.emission_enabled = energy > 0.0
			m.emission = c
			m.emission_energy_multiplier = energy
