class_name FX
## FX — small reusable effects: clay-shard bursts, biome weather (embers / ash / frost),
## brazier flames, and the pulsing attack-telegraph material.

static var _soft: GradientTexture2D
static func _soft_tex() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.75))
		_soft = GradientTexture2D.new(); _soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5); _soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 64; _soft.height = 64
	return _soft

static func _quad_mat(c: Color, energy := 2.0, additive := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _soft_tex()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

## One-shot burst of clay chips (death / shatter).
static func burst(parent: Node, pos: Vector3, c: Color, n := 16) -> void:
	if parent == null: return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.7
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 3.0; p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.4
	var mesh := BoxMesh.new(); mesh.size = Vector3(0.12, 0.08, 0.1)
	var m := Clay.mat(c, 0.5, false)
	mesh.material = m
	p.mesh = mesh
	p.angular_velocity_min = -400; p.angular_velocity_max = 400
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	# hot sparks on top
	var s := CPUParticles3D.new()
	s.one_shot = true; s.amount = int(n * 0.8); s.lifetime = 0.5; s.explosiveness = 1.0
	s.spread = 180.0; s.initial_velocity_min = 2.0; s.initial_velocity_max = 6.0
	s.gravity = Vector3(0, -4, 0)
	var q := QuadMesh.new(); q.size = Vector2(0.09, 0.09)
	q.material = _quad_mat(Color(1.0, 0.6, 0.2), 3.0)
	s.mesh = q
	parent.add_child(s)
	s.global_position = pos
	s.emitting = true
	parent.get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(p): p.queue_free()
		if is_instance_valid(s): s.queue_free())

## Ambient weather for a biome over an area of half-size `ext`.
static func weather(kind: String, ext: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var q := QuadMesh.new()
	match kind:
		"embers":
			p.amount = 90; p.lifetime = 6.0
			p.emission_box_extents = Vector3(ext, 0.5, ext)
			p.position = Vector3(0, 0.2, 0)
			p.direction = Vector3(0.2, 1, 0); p.spread = 25
			p.gravity = Vector3(0.3, 0.8, 0)
			p.initial_velocity_min = 0.4; p.initial_velocity_max = 1.4
			q.size = Vector2(0.07, 0.07)
			q.material = _quad_mat(Color(1.0, 0.5, 0.15), 3.0)
			p.scale_amount_min = 0.5; p.scale_amount_max = 1.6
		"ash":
			p.amount = 120; p.lifetime = 8.0
			p.emission_box_extents = Vector3(ext, 0.5, ext)
			p.position = Vector3(0, 7.0, 0)
			p.direction = Vector3(0.3, -1, 0.1); p.spread = 20
			p.gravity = Vector3(0.2, -0.4, 0)
			p.initial_velocity_min = 0.3; p.initial_velocity_max = 0.8
			q.size = Vector2(0.08, 0.08)
			q.material = _quad_mat(Color(0.75, 0.72, 0.7, 0.8), 0.3, false)
			p.scale_amount_min = 0.5; p.scale_amount_max = 1.5
		"frost":
			p.amount = 140; p.lifetime = 7.0
			p.emission_box_extents = Vector3(ext, 0.5, ext)
			p.position = Vector3(0, 7.0, 0)
			p.direction = Vector3(-0.3, -1, 0); p.spread = 30
			p.gravity = Vector3(-0.3, -0.6, 0)
			p.initial_velocity_min = 0.4; p.initial_velocity_max = 1.0
			q.size = Vector2(0.07, 0.07)
			q.material = _quad_mat(Color(0.7, 0.92, 1.0, 0.9), 1.5)
			p.scale_amount_min = 0.5; p.scale_amount_max = 1.3
		# round 6 (spec 6 M1.5): plane I steam = 24 pale wisps (#E6E6E0, alpha <= 0.22) rising 0.5 m/s, 3 s life, from
		# the floor; plane II smoke = 30 dark wisps (#2B272E, alpha <= 0.30) rising 0.35 m/s, drifting +x 0.2 m/s, 4 s
		"steam":
			p.amount = 24; p.lifetime = 3.0
			p.emission_box_extents = Vector3(ext * 0.8, 0.1, ext * 0.8)
			p.position = Vector3(0, 0.15, 0)
			p.direction = Vector3(0, 1, 0); p.spread = 8
			p.gravity = Vector3.ZERO
			p.initial_velocity_min = 0.45; p.initial_velocity_max = 0.55
			q.size = Vector2(0.9, 1.3)
			q.material = _wisp_mat(Color(0.902, 0.902, 0.878, 0.12))
			p.scale_amount_min = 0.7; p.scale_amount_max = 1.3
			p.color_ramp = _fade_ramp()
		"smoke":
			p.amount = 30; p.lifetime = 4.0
			p.emission_box_extents = Vector3(ext * 0.8, 0.1, ext * 0.8)
			p.position = Vector3(0, 0.2, 0)
			p.direction = Vector3(0.5, 0.875, 0); p.spread = 6
			p.gravity = Vector3.ZERO
			p.initial_velocity_min = 0.38; p.initial_velocity_max = 0.42   # 0.35 m/s up + 0.2 m/s +x
			q.size = Vector2(1.2, 1.6)
			q.material = _wisp_mat(Color(0.169, 0.153, 0.18, 0.30))
			p.scale_amount_min = 0.8; p.scale_amount_max = 1.4
			p.color_ramp = _fade_ramp()
		_:
			p.amount = 60; p.lifetime = 6.0
			p.emission_box_extents = Vector3(ext, 2.0, ext)
			p.position = Vector3(0, 2.0, 0)
			p.gravity = Vector3(0, 0.15, 0)
			p.initial_velocity_min = 0.05; p.initial_velocity_max = 0.2
			q.size = Vector2(0.06, 0.06)
			q.material = _quad_mat(Color(1.0, 0.85, 0.5), 2.0)
	p.mesh = q
	p.emitting = true
	p.preprocess = p.lifetime
	return p

## Round 6: a soft round wisp (billboard, alpha blended, unshaded) for steam / smoke; alpha = the colour's alpha.
static func _wisp_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0)); gt.gradient = gr
	m.albedo_texture = gt
	m.albedo_color = c
	return m

## alpha 0 -> 1 -> 0 over a particle's life (wisps fade in and out)
static func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 1)); g.add_point(0.7, Color(1, 1, 1, 1))
	return g

## Brazier / torch flame at local origin.
static func flame(c := Color(1.0, 0.5, 0.15), size := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 26; p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12 * size
	p.direction = Vector3(0, 1, 0); p.spread = 12
	p.gravity = Vector3(0, 2.5, 0)
	p.initial_velocity_min = 0.6 * size; p.initial_velocity_max = 1.4 * size
	var curve := Curve.new(); curve.add_point(Vector2(0, 1.0)); curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	p.scale_amount_min = 0.8; p.scale_amount_max = 1.4
	var q := QuadMesh.new(); q.size = Vector2(0.34, 0.34) * size
	q.material = _quad_mat(c, 2.2)
	p.mesh = q
	p.emitting = true
	return p

## Pulsing additive telegraph material (attack warnings on the floor).
## Round 4 (spec A2.6): optional pale rim (#ffe9b0) along the shape's edge so the boss's telegraph reads against an
## orange boss: shape 1 = box / prism footprint (half = half-extents x, z in metres), shape 2 = disc (half.x =
## radius). rim_w 0.14 m = 9.8 px across, 4.9 px on edges that run away from the camera (>= 4 px).
## round 5 (A1.4): `fill_a` is the alpha of the striped fill only (the rim stays at 1.0); the boss passes 0.35 so the
## floor pattern shows through its slam disc. Default 1.0 keeps every other telegraph as it was.
static func tele_mat(c := Color(1.0, 0.25, 0.1), shape := 0, half := Vector2.ONE, rim_w := 0.14, fill_a := 1.0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.25, 0.1, 1.0);
uniform vec4 rim_col : source_color = vec4(1.0, 0.914, 0.69, 1.0);
uniform int shape = 0;
uniform vec2 half_ext = vec2(1.0, 1.0);
uniform float rim_w = 0.14;
uniform float fill_a = 1.0;
varying vec3 wp;
varying vec2 lp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lp = VERTEX.xz; }
void fragment() {
	float pulse = 0.5 + 0.5 * sin(TIME * 14.0);
	float stripe = step(0.5, fract((wp.x + wp.z) * 1.6 - TIME * 2.5));
	vec3 c = col.rgb * (0.20 + 0.30 * stripe) * (0.75 + 0.45 * pulse);
	float d = 1e3;
	if (shape == 1) d = min(half_ext.x - abs(lp.x), half_ext.y - abs(lp.y));
	else if (shape == 2) d = half_ext.x - length(lp);
	float a = fill_a;
	if (shape > 0 && d < rim_w) { c = rim_col.rgb * 0.85; a = 1.0; }
	ALBEDO = c;
	ALPHA = a;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("half_ext", half)
	m.set_shader_parameter("rim_w", rim_w)
	m.set_shader_parameter("fill_a", fill_a)
	return m

## Round 4 (spec A1.4): hit spark: a 4-point star with diagonal glints, drawn over everything, billboarded.
## `width` is the spark's width in metres (enemy.gd passes 1.5-1.9x the enemy's on-screen box width: 69.7 px per
## metre). Holds full size for 0.08 s, fades by 0.13 s, gone at 0.14 s (real time: hitstop does not stretch it).
static var _spark_shader: Shader
static func hit_spark(parent: Node, pos: Vector3, width: float, heavy := false) -> void:
	if parent == null or not parent.is_inside_tree(): return
	if _spark_shader == null:
		_spark_shader = Shader.new()
		_spark_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.92, 0.70, 1.0);
uniform float fade = 1.0;
uniform float rot = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float c = cos(rot); float s = sin(rot);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	float r = length(p);
	float core = smoothstep(0.30, 0.0, r);
	float rays = max(smoothstep(0.075, 0.0, abs(p.x)) * smoothstep(1.0, 0.15, abs(p.y)),
	                 smoothstep(0.075, 0.0, abs(p.y)) * smoothstep(1.0, 0.15, abs(p.x)));
	float diag = max(smoothstep(0.05, 0.0, abs(p.x - p.y)), smoothstep(0.05, 0.0, abs(p.x + p.y))) * smoothstep(0.62, 0.1, r);
	float a = clamp(core + rays + diag * 0.7, 0.0, 1.0) * fade;
	ALBEDO = mix(col.rgb, vec3(1.0), core) * a * 1.6;
	ALPHA = a;
}
"""
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(width, width)
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = _spark_shader
	m.set_shader_parameter("col", Color(1.0, 0.80, 0.45) if heavy else Color(1.0, 0.93, 0.72))
	m.set_shader_parameter("rot", randf_range(-0.35, 0.35))
	m.render_priority = 8
	mi.material_override = m
	mi.add_to_group("hit_spark")
	mi.set_meta("width_m", width)
	parent.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(v: float): m.set_shader_parameter("fade", v), 1.0, 1.0, 0.08)
	tw.tween_method(func(v: float): m.set_shader_parameter("fade", v), 1.0, 0.0, 0.05)
	tw.tween_callback(mi.queue_free).set_delay(0.01)

## Round 4 (spec A2.4): flat dark blob shadow under a figure: an ellipse on the floor (the camera's 30-degree pitch
## squashes the disc to about 2:1), `width` metres across (about 1.2x the figure), core `dark` (0.40-0.55 darker
## than the floor under it), soft edge, y +0.02 so it never z-fights the floor. A child of the figure's body, so
## it follows it; portraits draw the rig alone and never get one.
static var _blob_tex: GradientTexture2D
static func blob_shadow(width: float, dark := 0.5) -> MeshInstance3D:
	if _blob_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 1)); g.set_color(1, Color(0, 0, 0, 0))
		g.add_point(0.62, Color(0, 0, 0, 0.92))
		_blob_tex = GradientTexture2D.new(); _blob_tex.gradient = g
		_blob_tex.fill = GradientTexture2D.FILL_RADIAL
		_blob_tex.fill_from = Vector2(0.5, 0.5); _blob_tex.fill_to = Vector2(1.0, 0.5)
		_blob_tex.width = 64; _blob_tex.height = 64
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(width, width)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _blob_tex
	m.albedo_color = Color(0.02, 0.02, 0.04, dark)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.render_priority = -1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.02, 0)
	mi.name = "BlobShadow"
	mi.add_to_group("blob_shadow")
	return mi
