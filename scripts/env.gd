class_name Env
## Env — builds a framed chamber for a room in a biome: painted flagstone floor island over a
## glowing abyss, colonnaded back walls (the camera looks from the south-east), a low broken
## balustrade + dark foreground pillars on the near side, set dressing (braziers, urns,
## broken columns, rubble, biome props), an exit gate, background silhouettes, biome
## lighting/fog and weather. Everything returned in an Array so the caller can free it.

## Round 3 palette (every room one maroon hue: 02_combat mean RGB 75,28,26). Kept so round 4 is one swap away:
## set USE_R3 = true to go back (spec A2.7).
const BIOMES_R3 := {
	"kiln":  {"name":"Kiln-Under", "floor":Color(0.32,0.27,0.29), "grout":Color(0.05,0.02,0.04), "glow":Color(1.0,0.40,0.12), "wall":Color(0.24,0.15,0.22), "trim":Color(0.80,0.46,0.24), "abyss":Color(0.9,0.22,0.08), "amb":Color(0.30,0.25,0.38), "sun":Color(1.0,0.74,0.58), "fog":Color(0.15,0.05,0.11), "weather":"embers", "glow_amt":0.55},
	"ash":   {"name":"Ash Terraces", "floor":Color(0.34,0.33,0.28), "grout":Color(0.08,0.07,0.06), "glow":Color(1.0,0.48,0.10), "wall":Color(0.30,0.29,0.25), "trim":Color(0.50,0.58,0.30), "abyss":Color(1.0,0.38,0.05), "amb":Color(0.42,0.40,0.32), "sun":Color(1.0,0.80,0.55), "fog":Color(0.30,0.20,0.12), "weather":"ash", "glow_amt":0.35},
	"frost": {"name":"Rime Gardens", "floor":Color(0.17,0.32,0.38), "grout":Color(0.03,0.07,0.11), "glow":Color(0.45,0.88,1.0), "wall":Color(0.24,0.31,0.42), "trim":Color(0.92,0.76,0.36), "abyss":Color(0.15,0.42,0.85), "amb":Color(0.38,0.48,0.62), "sun":Color(0.86,0.95,1.0), "fog":Color(0.07,0.14,0.26), "weather":"frost", "glow_amt":0.30},
	"heart": {"name":"Heart of the Kiln", "floor":Color(0.13,0.10,0.10), "grout":Color(0.03,0.01,0.01), "glow":Color(1.0,0.52,0.10), "wall":Color(0.18,0.10,0.09), "trim":Color(0.92,0.62,0.22), "abyss":Color(1.0,0.32,0.04), "amb":Color(0.42,0.20,0.16), "sun":Color(1.0,0.58,0.36), "fog":Color(0.32,0.08,0.03), "weather":"embers", "glow_amt":1.0},
	# round 3 P3 (palette: mean red of 01_hub <= 80; pass 1 measured 86): hub floor and ambient a little less red
	"hub":   {"name":"The Potter's Workshop", "floor":Color(0.26,0.22,0.22), "grout":Color(0.10,0.05,0.05), "glow":Color(1.0,0.72,0.35), "wall":Color(0.30,0.19,0.24), "trim":Color(0.92,0.74,0.38), "abyss":Color(0.42,0.20,0.62), "amb":Color(0.46,0.36,0.42), "sun":Color(1.0,0.78,0.55), "fog":Color(0.16,0.08,0.18), "weather":"motes", "glow_amt":0.15},
}

## Round 4 (spec A2, SHOULD 1; brief iter_04/visual/room_palette.jpg): cool desaturated slate floors and walls,
## warm light kept only where it belongs (braziers with a narrower radius, kiln mouth, banners, trims, the abyss
## rim). Extra keys (all optional, defaults = round 3): amb_e ambient energy, sun_e sun energy, fog_d fog density,
## braz_r / braz_e brazier light range / energy, stone pillar + stand colour, plinth set-piece base colour.
const BIOMES_R4 := {
	"kiln":  {"name":"Kiln-Under", "floor":Color(0.18,0.22,0.25), "grout":Color(0.03,0.04,0.06), "glow":Color(1.0,0.40,0.12), "wall":Color(0.15,0.17,0.22), "trim":Color(0.80,0.46,0.24), "abyss":Color(0.9,0.22,0.08), "amb":Color(0.32,0.40,0.55), "sun":Color(1.0,0.88,0.78), "fog":Color(0.05,0.07,0.11), "weather":"embers", "glow_amt":0.55, "stone":Color(0.15,0.17,0.21), "plinth":Color(0.16,0.18,0.22), "braz_r":4.0},
	"ash":   {"name":"Ash Terraces", "floor":Color(0.30,0.32,0.31), "grout":Color(0.06,0.06,0.06), "glow":Color(1.0,0.48,0.10), "wall":Color(0.24,0.25,0.25), "trim":Color(0.50,0.58,0.30), "abyss":Color(1.0,0.38,0.05), "amb":Color(0.40,0.42,0.44), "sun":Color(1.0,0.86,0.70), "fog":Color(0.12,0.11,0.10), "weather":"ash", "glow_amt":0.35, "braz_r":4.0},
	"frost": {"name":"Rime Gardens", "floor":Color(0.17,0.32,0.38), "grout":Color(0.03,0.07,0.11), "glow":Color(0.45,0.88,1.0), "wall":Color(0.24,0.31,0.42), "trim":Color(0.92,0.76,0.36), "abyss":Color(0.15,0.42,0.85), "amb":Color(0.38,0.48,0.62), "sun":Color(0.86,0.95,1.0), "fog":Color(0.07,0.14,0.26), "weather":"frost", "glow_amt":0.30, "braz_r":4.0},
	"heart": {"name":"Heart of the Kiln", "floor":Color(0.12,0.13,0.16), "grout":Color(0.02,0.02,0.03), "glow":Color(1.0,0.52,0.10), "wall":Color(0.13,0.11,0.12), "trim":Color(0.92,0.62,0.22), "abyss":Color(1.0,0.32,0.04), "amb":Color(0.30,0.27,0.34), "sun":Color(1.0,0.82,0.68), "fog":Color(0.09,0.05,0.04), "weather":"embers", "glow_amt":0.7, "stone":Color(0.16,0.15,0.17), "plinth":Color(0.17,0.16,0.18), "braz_r":4.5},
	"hub":   {"name":"The Potter's Workshop", "floor":Color(0.24,0.27,0.30), "grout":Color(0.05,0.05,0.07), "glow":Color(1.0,0.72,0.35), "wall":Color(0.17,0.17,0.22), "trim":Color(0.92,0.74,0.38), "abyss":Color(0.42,0.20,0.62), "amb":Color(0.36,0.40,0.52), "sun":Color(1.0,0.86,0.72), "fog":Color(0.06,0.06,0.10), "weather":"motes", "glow_amt":0.15, "stone":Color(0.21,0.22,0.26), "plinth":Color(0.22,0.23,0.27), "braz_r":4.0},
	# round 6 (spec 6 M1.5, sean msg 38336): the four kiln planes. I greenware = pale dry clay, pale hairline cracks
	# (grout lighter than the floor), daylight through vents, drying racks, steam; II burnout = soot-black chamber,
	# orange glow, smoke, soot streaks + quartz-crack lines; III bisque / IV glaze = palette only this round (round 7
	# dresses them). The contrast rule (figures dE >= 30 against the floor) wins over these hex targets.
	# Plane I floor (0.16,0.155,0.145) instead of the spec target #57544D (0.34,0.33,0.30): the ship run on 4b29177 rendered
	# the (0.33,0.33,0.34) floor as rgb ~(130,122,115) under plane I's light + steam, and the pale lungers fell to figcheck
	# dE 15 in 02_combat (do-not-break: 35). The contrast rule wins: dark leather-hard clay floor, pale grout hairlines,
	# pale walls / trim / racks / pots / steam keep the dry-clay read. Steam alpha 0.22 -> 0.12 (it veiled the floor).
	"greenware": {"name":"The Drying Racks", "floor":Color(0.16,0.155,0.145), "grout":Color(0.459,0.439,0.40), "glow":Color(1.0,0.859,0.62), "wall":Color(0.302,0.29,0.271), "trim":Color(0.722,0.62,0.459), "abyss":Color(0.75,0.42,0.18), "amb":Color(0.439,0.459,0.498), "sun":Color(1.0,0.93,0.84), "fog":Color(0.102,0.102,0.102), "weather":"steam", "glow_amt":0.15, "stone":Color(0.27,0.26,0.245), "plinth":Color(0.29,0.28,0.26), "braz_r":4.0, "biome_props":"racks"},
	"burnout":   {"name":"The Smoke Chamber", "floor":Color(0.13,0.12,0.14), "grout":Color(0.039,0.035,0.043), "glow":Color(1.0,0.451,0.149), "wall":Color(0.102,0.09,0.11), "trim":Color(0.361,0.259,0.20), "abyss":Color(1.0,0.32,0.06), "amb":Color(0.302,0.278,0.361), "sun":Color(1.0,0.80,0.66), "fog":Color(0.071,0.063,0.078), "fog_d":0.0075, "weather":"smoke", "glow_amt":0.45, "stone":Color(0.12,0.11,0.13), "plinth":Color(0.13,0.12,0.14), "braz_r":4.0, "biome_props":"soot"},
	"bisque":    {"name":"The Bisque Terraces", "floor":Color(0.30,0.32,0.31), "grout":Color(0.06,0.06,0.06), "glow":Color(1.0,0.48,0.10), "wall":Color(0.24,0.25,0.25), "trim":Color(0.851,0.549,0.451), "abyss":Color(1.0,0.38,0.05), "amb":Color(0.40,0.42,0.44), "sun":Color(1.0,0.86,0.70), "fog":Color(0.12,0.11,0.10), "weather":"ash", "glow_amt":0.35, "braz_r":4.0},
	"glaze":     {"name":"The Glaze Fire", "floor":Color(0.18,0.22,0.25), "grout":Color(0.03,0.04,0.06), "glow":Color(1.0,0.40,0.12), "wall":Color(0.15,0.17,0.22), "trim":Color(0.80,0.46,0.24), "abyss":Color(0.9,0.22,0.08), "amb":Color(0.32,0.40,0.55), "sun":Color(1.0,0.88,0.78), "fog":Color(0.05,0.07,0.11), "weather":"embers", "glow_amt":0.55, "stone":Color(0.15,0.17,0.21), "plinth":Color(0.16,0.18,0.22), "braz_r":4.0},
}
## MAIN 4 pass 2: kiln floor/stone/plinth x0.72. The first renders (iter_04/shots/dev_a) put the 02_combat floor at
## (92,111,129) = value 0.51 (spec A2 target 0.20-0.35) and the pale lungers at dE 27-29 against it (do-not-break >= 30).
const USE_R3 := false
const BIOMES := BIOMES_R3 if USE_R3 else BIOMES_R4
## tools/tests can try a palette without editing the consts (tests/palette_probe.gd): biome name -> dictionary
static var palette_override := {}
## Round 5 (spec 5 M3.1): x of the three reward gates on the north wall of a run room
const DOOR_X := [-7.0, 0.0, 7.0]

static func pal(biome: String) -> Dictionary:
	if palette_override.has(biome): return palette_override[biome]
	return BIOMES.get(biome, BIOMES["kiln"])

## Round 6 (spec 6 M1.5): a run stop carries its plane's biome (scripts/planes.gd); the old room-index split stays as
## the fallback for callers without a stop.
static func biome_for(idx: int, type: String, stop := {}) -> String:
	if type == "boss": return "heart"
	if stop.has("biome"): return String(stop.biome)
	if idx <= 2: return "kiln"
	if idx <= 5: return "ash"
	return "frost"

static var _floor_shader: Shader
static var _abyss_shader: Shader

static func _fshader() -> Shader:
	if _floor_shader == null:
		_floor_shader = Shader.new()
		_floor_shader.code = """
shader_type spatial;
render_mode diffuse_toon, specular_toon;
uniform vec3 base_col : source_color;
uniform vec3 grout_col : source_color;
uniform vec3 glow_col : source_color;
uniform vec3 trim_col : source_color;
uniform float tile = 1.5;
uniform float glow_amt = 0.5;
uniform float half_size = 9.0;
uniform float ring_r = 3.6;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	vec2 p = wp.xz;
	if (abs(wn.y) < 0.5) {
		// cliff side of the floor island: dark strata fading into the abyss glow
		float n = noise(vec2(p.x + p.y, wp.y) * vec2(1.5, 6.0));
		vec3 c = base_col * (0.22 + 0.16 * n);
		ALBEDO = c;
		EMISSION = glow_col * smoothstep(-1.2, -2.9, wp.y) * 0.12;   // iter-01 eval: cliff face was a glowing orange band
		ROUGHNESS = 0.9;
	} else {
		vec2 g = p / tile;
		float row = floor(g.y);
		g.x += mod(row, 2.0) * 0.5;
		vec2 id = floor(g);
		vec2 f = fract(g);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float grout = 1.0 - smoothstep(0.025, 0.055, edge);
		float v = hash(id) * 0.28 - 0.14;
		float n = noise(p * 1.3) * 0.5 + noise(p * 4.1) * 0.25 + noise(p * 9.0) * 0.12;
		vec3 c = base_col * (1.0 + v + (n - 0.45) * 0.45);
		// v2.1 iter 2: big soot / wear stains so the floor reads as old stone, not a clean grid (Hades floors)
		float stain = smoothstep(0.42, 0.72, noise(p * 0.16 + 3.1) * 0.7 + noise(p * 0.55) * 0.3);
		c *= mix(1.0, 0.62, stain);
		c = mix(c, c * vec3(1.12, 1.06, 0.98), smoothstep(0.6, 0.85, noise(p * 0.33 + 11.0)) * 0.6);
		// chipped tile corners
		float chip = step(0.86, hash(id + 3.7)) * (1.0 - smoothstep(0.0, 0.22, length(f - vec2(step(0.5, hash(id + 1.1)), step(0.5, hash(id + 2.2))))));
		c = mix(c, grout_col * 1.2, chip * 0.8);
		c *= 1.0 + 0.22 * smoothstep(0.055, 0.09, edge) * (1.0 - smoothstep(0.09, 0.16, edge));
		float d = half_size - max(abs(p.x), abs(p.y));
		// centre mosaic: double ring + spokes
		float r = length(p);
		float ring = smoothstep(0.07, 0.0, abs(r - ring_r)) + smoothstep(0.05, 0.0, abs(r - ring_r + 0.5));
		float ang = atan(p.y, p.x);
		float spokes = step(0.82, abs(cos(ang * 6.0))) * step(r, ring_r - 0.5) * step(ring_r - 1.6, r) * 0.5;
		c = mix(c, trim_col, clamp(ring + spokes, 0.0, 1.0) * 0.8);
		// meander border band
		float band = step(d, 1.2) * step(0.45, d);
		float t = fract((abs(p.x) > abs(p.y) ? p.y : p.x) * 0.9);
		float mea = step(0.5, t) * step(0.7, d) * step(d, 0.95) + step(0.85, d) * step(d, 0.95) * step(t, 0.5) + step(0.7, d) * step(d, 0.8) * step(t, 0.5);
		c = mix(c, base_col * 0.45, band * 0.65);
		c = mix(c, trim_col * 0.9, clamp(mea, 0.0, 1.0) * band * 0.8);
		c = mix(c, grout_col, grout);
		// painted vignette toward the edge
		c *= mix(0.5, 1.0, smoothstep(0.0, 3.0, d));
		float crack = smoothstep(0.012, 0.0, abs(noise(p * 0.7) - 0.5)) * smoothstep(0.55, 0.75, noise(p * 0.21 + 7.3)) * (1.0 - band);
		ALBEDO = c;
		EMISSION = glow_col * glow_amt * (grout * 0.12 * (0.6 + 0.4 * noise(p * 0.5 + TIME * 0.15)) + crack * 1.4);
		ROUGHNESS = 0.82;
	}
}
"""
	return _floor_shader

static func _ashader() -> Shader:
	if _abyss_shader == null:
		_abyss_shader = Shader.new()
		_abyss_shader.code = """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 glow_col : source_color;
uniform vec3 deep_col : source_color;
uniform float rim_r = 13.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	vec2 p = wp.xz * 0.16;
	float n = noise(p + vec2(TIME * 0.03, TIME * 0.02)) * 0.6 + noise(p * 2.7 - vec2(TIME * 0.05, 0.0)) * 0.3 + noise(p * 7.0) * 0.1;
	// v2.1 (sean msg 37670 "change the background"): Hades-style dark void under the chamber —
	// near-black depth with slow, faint mist and a dim glow only right under the floor's rim,
	// instead of the bright lava veins (they fought the floor and the HUD for attention).
	float r = length(wp.xz);
	float nearfade = smoothstep(rim_r + 14.0, rim_r - 2.0, r);
	float mist = pow(n, 2.2);
	vec3 c = deep_col * (0.55 + 0.45 * mist);
	c += glow_col * (pow(n, 3.0) * 0.22 * nearfade + 0.05 * nearfade);
	ALBEDO = c;
}
"""
	return _abyss_shader

# ------------------------------------------------------------------------------------------
static func build(parent: Node3D, type: String, biome: String, size: float, seed_v: int = 0) -> Array:
	var B: Dictionary = pal(biome)
	var nodes: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(seed_v) + type + biome)
	var h := size * 0.5
	# round 5 (spec 5 M3.1): run rooms carry three reward gates on the north wall (x = -7, 0, +7); the hub and the
	# boss room keep the single centre gate
	var gates: Array = DOOR_X if not (type in ["hub", "boss"]) else [0.0]
	var near_gate := func(t: float, r: float) -> bool:
		for gx in gates:
			if abs(t - float(gx)) < r: return true
		return false
	var add := func(n: Node3D, pos := Vector3.ZERO) -> Node3D:
		parent.add_child(n); n.position = pos; nodes.append(n); return n
	parent.get_tree().call_group("main", "apply_biome", B)

	# --- floor island + abyss ---
	var fm := ShaderMaterial.new(); fm.shader = _fshader()
	fm.set_shader_parameter("base_col", B.floor); fm.set_shader_parameter("grout_col", B.grout)
	fm.set_shader_parameter("glow_col", B.glow); fm.set_shader_parameter("trim_col", B.trim)
	fm.set_shader_parameter("glow_amt", B.glow_amt); fm.set_shader_parameter("half_size", h)
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(size + 1.0, 3.0, size + 1.0)
	slab.mesh = bm; slab.material_override = fm
	add.call(slab, Vector3(0, -1.5, 0))
	var am := ShaderMaterial.new(); am.shader = _ashader()
	am.set_shader_parameter("glow_col", B.abyss * 0.8); am.set_shader_parameter("deep_col", B.fog * 0.22)
	am.set_shader_parameter("rim_r", h * 1.2)
	var ab := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(140, 140)
	ab.mesh = pm; ab.material_override = am
	add.call(ab, Vector3(0, -6.0, 0))
	# abyss up-light so the island rim catches the glow
	var ul := OmniLight3D.new(); ul.light_color = B.abyss; ul.light_energy = 0.35; ul.omni_range = size * 0.7
	add.call(ul, Vector3(h * 0.6, -3.0, h * 0.6))

	# --- collision ring ---
	var sb := StaticBody3D.new()
	for e in [[Vector3(0, 1, -h - 0.4), Vector3(size + 2, 2, 0.8)], [Vector3(0, 1, h + 0.4), Vector3(size + 2, 2, 0.8)],
			[Vector3(-h - 0.4, 1, 0), Vector3(0.8, 2, size + 2)], [Vector3(h + 0.4, 1, 0), Vector3(0.8, 2, size + 2)]]:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = e[1]
		cs.shape = bs; cs.position = e[0]; sb.add_child(cs)
	add.call(sb)

	var wall_m := Clay.mat(B.wall, 0.35, true, 0.03)
	var wall_dark := Clay.mat(B.wall * 0.6, 0.3, true, 0.03)
	var trim_m := Clay.mat(B.trim, 0.6, true, 0.02)
	var stone_m := Clay.mat(B.get("stone", B.wall.lerp(Color(0.5, 0.45, 0.4), 0.3)), 0.4, true, 0.025)
	# round 4 (A2.5): the big set-piece plinths were bright trim orange and out-shouted the figures
	var plinth_m := Clay.mat(B.plinth, 0.4, true, 0.02) if B.has("plinth") else trim_m

	# --- back walls (north z=-h, west x=-h): colonnade ---
	var props_kind := String(B.get("biome_props", ""))
	for side in ["n", "w"]:
		var wp := Vector3(0, 2.1, -h - 0.9) if side == "n" else Vector3(-h - 0.9, 2.1, 0)
		# round 6 (spec 6 M2, QA 5 bug 3): the north wall is built in segments with a 2.6 m gap behind each reward gate
		# (the veil used to sit INSIDE the wall box, so a lit door read as a dark wall under a floating emblem), and the
		# frieze stops 0.3 m short of each gate's 4.2 m lintel. Behind each gap: a backdrop 1.5 m deeper (wall x 0.5)
		# with side cheeks, so a dark door reads as a dark opening and a lit one as a glowing doorway.
		var cuts: Array = []
		var fcuts: Array = []
		if side == "n" and gates.size() > 1:
			for gx in gates:
				cuts.append([float(gx) - 1.3, float(gx) + 1.3]); fcuts.append([float(gx) - 2.4, float(gx) + 2.4])
		for seg in _segments(-(size + 1.6) * 0.5, (size + 1.6) * 0.5, cuts):
			var wall := MeshInstance3D.new()
			var wb := BoxMesh.new(); wb.size = Vector3(seg[1] - seg[0], 4.2, 0.8)
			wall.mesh = wb; wall.material_override = wall_dark
			wall.add_to_group("wall_mesh")
			add.call(wall, wp + (Vector3((seg[0] + seg[1]) * 0.5, 0, 0) if side == "n" else Vector3(0, 0, (seg[0] + seg[1]) * 0.5)))
			if side == "w": wall.rotation.y = PI / 2
		for seg in _segments(-(size + 1.8) * 0.5, (size + 1.8) * 0.5, fcuts):
			var fr := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = Vector3(seg[1] - seg[0], 0.45, 1.0)
			fr.mesh = fb; fr.material_override = trim_m
			fr.add_to_group("wall_mesh")
			add.call(fr, wp + Vector3(0, 1.9, 0) + (Vector3((seg[0] + seg[1]) * 0.5, 0, 0) if side == "n" else Vector3(0, 0, (seg[0] + seg[1]) * 0.5)))
			if side == "w": fr.rotation.y = PI / 2
		if side == "n":
			var back_m := Clay.mat(B.wall * 0.5, 0.3, true, 0.02)
			for c in cuts:
				var gx: float = (c[0] + c[1]) * 0.5
				var bd := Clay._mi(Clay._box(Vector3(2.9, 4.4, 0.2)), back_m)
				add.call(bd, Vector3(gx, 2.2, -h - 2.4))
				for sx in [-1.0, 1.0]:
					var ck := Clay._mi(Clay._box(Vector3(0.2, 4.4, 1.3)), back_m)
					add.call(ck, Vector3(gx + sx * 1.4, 2.2, -h - 1.8))
				var top := Clay._mi(Clay._box(Vector3(2.9, 0.3, 1.3)), back_m)
				add.call(top, Vector3(gx, 4.35, -h - 1.8))
		# columns every 3 m
		var n := int(size / 3.0)
		for i in n + 1:
			var t := -h + i * (size / n)
			var cp := Vector3(t, 0, -h - 0.35) if side == "n" else Vector3(-h - 0.35, 0, t)
			if side == "n" and (abs(t) < 1.6 or near_gate.call(t, 2.0)): continue   # gate openings (round 5: 2.0 m around each gate)
			add.call(_column(stone_m, trim_m, 4.6, rng.randf() < 0.18, rng), cp)
		# niches with glowing urns / banners between columns
		for i in n:
			var t := -h + (i + 0.5) * (size / n)
			if side == "n" and (abs(t) < 2.0 or near_gate.call(t, 2.2)): continue
			var np := Vector3(t, 0, -h - 0.45) if side == "n" else Vector3(-h - 0.45, 0, t)
			if props_kind == "racks":
				# round 6 (spec 6 M1.5, plane I): drying racks of unfired pots in place of banners / urn niches
				var rk := _drying_rack(rng)
				rk.add_to_group("drying_rack")
				if side == "w": rk.rotation.y = PI / 2
				add.call(rk, np + (Vector3(0, 0, 0.32) if side == "n" else Vector3(0.32, 0, 0)))
				continue
			if props_kind == "soot":
				# round 6 (spec 6 M1.5, plane II): a soot streak climbs the wall above every niche
				var st := _soot_streak(B, rng)
				if side == "w": st.rotation.y = PI / 2
				add.call(st, np + (Vector3(0, 0, -0.03) if side == "n" else Vector3(-0.03, 0, 0)))
			if rng.randf() < 0.5:
				var ban := _banner(B, rng)
				if side == "w": ban.rotation.y = PI / 2
				add.call(ban, np + Vector3(0, 2.0, 0))
			else:
				add.call(_urn_cluster(B, rng, 1), np + (Vector3(0, 0, 0.2) if side == "n" else Vector3(0.2, 0, 0)))
	# exit gates (north wall): round 5 M3.1, three in a run room, each veil tagged with its index
	for gi in gates.size():
		var gn: Node3D = add.call(_gate(B, stone_m, trim_m), Vector3(float(gates[gi]), 0, -h - 0.5))
		if gates.size() > 1:
			gn.set_meta("door", gi)
			for c in gn.get_children():
				if c.is_in_group("exit_veil") or c.is_in_group("exit_light"): c.set_meta("door", gi)
	# corner tower
	add.call(_column(stone_m, trim_m, 6.5, false, rng, 0.75), Vector3(-h - 0.6, 0, -h - 0.6))

	# --- near side: low broken balustrade + foreground pillars ---
	for side in ["s", "e"]:
		var n2 := int(size / 1.5)
		for i in n2:
			if rng.randf() < 0.22: continue
			var t := -h + (i + 0.5) * (size / n2)
			var bp := Vector3(t, 0, h + 0.25) if side == "s" else Vector3(h + 0.25, 0, t)
			var post := Clay._mi(Clay._cyl(0.1, 0.13, 0.55 + rng.randf() * 0.15, 8), stone_m)
			add.call(post, bp + Vector3(0, 0.3, 0))
		var rail := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(size * 0.42, 0.14, 0.3)
		rail.mesh = rb; rail.material_override = stone_m
		add.call(rail, (Vector3(-h * 0.45, 0.66, h + 0.25) if side == "s" else Vector3(h + 0.25, 0.66, h * 0.4)))
		if side == "e": rail.rotation.y = PI / 2
	# dark rock spires rising from the abyss beyond the near edge (frame the bottom of the screen)
	var fg_m := Clay.mat(B.fog * 0.6, 0.6, true, 0.03)
	for fp in [Vector3(h + 4.0, 0, -h * 0.3), Vector3(h + 3.5, 0, h + 3.5)]:   # (bottom-left spire sat behind the HP bar)
		var sp := Clay._mi(Clay._cyl(0.15, 1.1, 6.0, 6), fg_m)
		add.call(sp, fp + Vector3(0, -6.2, 0))
	# --- v2.1: interior set pieces so the bigger Hades-scale floor isn't an empty plaza ---
	# (south half only: enemies spawn in the north half; the player enters at z = h - 2)
	if type in ["combat", "elite", "hub"] and size >= 24.0:
		var spots := [Vector3(-h * 0.5, 0, h * 0.32), Vector3(h * 0.5, 0, h * 0.32)]
		if type == "hub": spots = [Vector3(-h * 0.62, 0, -h * 0.55), Vector3(h * 0.62, 0, h * 0.62)]
		for sp in spots:
			var piece := Node3D.new()
			piece.add_child(Clay._mi(Clay._box(Vector3(2.2, 0.35, 2.2)), plinth_m, Vector3(0, 0.17, 0)))
			piece.add_child(Clay._mi(Clay._box(Vector3(1.8, 0.5, 1.8)), stone_m, Vector3(0, 0.6, 0)))
			var col := _column(stone_m, trim_m, 3.4, rng.randf() < 0.5, rng, 0.5); col.position.y = 0.85
			piece.add_child(col)
			add.call(piece, sp)
			var ps := StaticBody3D.new(); var pc := CollisionShape3D.new(); var pb := BoxShape3D.new()
			pb.size = Vector3(2.2, 2.0, 2.2); pc.shape = pb; pc.position = Vector3(0, 1.0, 0); ps.add_child(pc)
			add.call(ps, sp)
	# --- braziers in the four corners ---
	for c in [Vector3(-h + 1.0, 0, -h + 1.0), Vector3(h - 1.0, 0, -h + 1.0), Vector3(-h + 1.0, 0, h - 1.0), Vector3(h - 1.0, 0, h - 1.0)]:
		add.call(_brazier(B, stone_m, trim_m), c)
		if props_kind == "soot":
			if c.z < 0.0: add.call(_soot_streak(B, rng), Vector3(c.x, 0, -h - 0.48))   # north wall above the brazier
			if c.x < 0.0:
				var sw := _soot_streak(B, rng); sw.rotation.y = PI / 2
				add.call(sw, Vector3(-h - 0.48, 0, c.z))                            # west wall above the brazier
	if props_kind == "soot" and type in ["combat", "elite"]:
		# round 6 (spec 6 M1.5, plane II): 3-5 quartz-crack lines in the floor, each pulsing on its own clock
		var CrackT := load("res://scripts/crack_line.gd")
		var nc := rng.randi_range(3, 5)
		var spots := [Vector3(-5.5, 0, -3.0), Vector3(4.0, 0, -5.0), Vector3(-2.0, 0, 3.5), Vector3(6.5, 0, 2.0), Vector3(-8.0, 0, 6.0)]
		for i in nc:
			var cl: Node3D = CrackT.new()
			cl.setup(B.glow, rng.randf_range(3.0, 6.0), seed_v * 31 + i)
			cl.rotation.y = rng.randf() * TAU
			cl.add_to_group("crack_line")
			add.call(cl, spots[i] + Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)))

	# --- set dressing along the edges ---
	var props := 12 if type != "boss" else 8
	for i in props:
		var edge := rng.randi() % 4
		var t := rng.randf_range(-h + 1.6, h - 1.6)
		var inset := rng.randf_range(0.5, 1.3)
		var pos: Vector3 = [Vector3(t, 0, -h + inset), Vector3(-h + inset, 0, t), Vector3(t, 0, h - inset), Vector3(h - inset, 0, t)][edge]
		if edge == 0 and (abs(t) < 2.2 or near_gate.call(t, 2.4)): continue
		var r := rng.randf()
		if r < 0.4: add.call(_urn_cluster(B, rng, rng.randi_range(1, 3)), pos)
		elif r < 0.62: add.call(_broken_column(stone_m, trim_m, rng), pos)
		elif r < 0.82: add.call(_rubble(stone_m, rng), pos)
		else: add.call(_biome_prop(biome, B, rng), pos)
	# v2.1 iter 2: carved floor plates / grates (flat, walkable) like the inset panels on Hades floors
	if type != "hub":
		for i in 3:
			var gp := Vector3(rng.randf_range(-h + 4, h - 4), 0.015, rng.randf_range(-h + 4, h - 4))
			if gp.length() < 4.5: continue
			var plate := Node3D.new()
			var w2 := rng.randf_range(1.6, 2.6)
			plate.add_child(Clay._mi(Clay._box(Vector3(w2, 0.03, w2)), trim_m))
			plate.add_child(Clay._mi(Clay._box(Vector3(w2 - 0.25, 0.04, w2 - 0.25)), wall_dark))
			for k in 4:
				plate.add_child(Clay._mi(Clay._box(Vector3(w2 - 0.5, 0.05, 0.07)), trim_m, Vector3(0, 0, -w2 * 0.3 + k * w2 * 0.2)))
			add.call(plate, gp)
	# floor shards / scorch decals in the play area (flat, walkable)
	for i in 10:
		var dp := Vector3(rng.randf_range(-h + 2, h - 2), 0.02, rng.randf_range(-h + 2, h - 2))
		var sh := Clay._mi(Clay._box(Vector3(rng.randf_range(0.1, 0.3), 0.03, rng.randf_range(0.08, 0.2))), Clay.mat(B.floor * 1.4, 0.3, false))
		sh.rotation.y = rng.randf() * TAU
		add.call(sh, dp)

	# --- background silhouettes beyond the back walls ---
	var bg_m := Clay.mat(B.fog * 1.4, 0.6, false)
	for i in 7:
		var bx := rng.randf_range(-h - 14, h + 4)
		var bz := -h - rng.randf_range(6, 16)
		var tall := rng.randf_range(6, 16)
		var tw := Clay._mi(Clay._cyl(rng.randf_range(0.6, 1.4), rng.randf_range(1.2, 2.2), tall, 8), bg_m)
		add.call(tw, Vector3(bx, tall * 0.5 - 6.0, bz))
		if rng.randf() < 0.5:
			var gl := Clay._mi(Clay._sph(0.25), Clay.glow(B.glow, 3.0))
			add.call(gl, Vector3(bx, tall - 6.0 + 0.2, bz))
	for i in 5:
		var bz2 := rng.randf_range(-h - 4, h + 4)
		var tall2 := rng.randf_range(6, 14)
		var tw2 := Clay._mi(Clay._cyl(rng.randf_range(0.6, 1.2), rng.randf_range(1.2, 2.0), tall2, 8), bg_m)
		add.call(tw2, Vector3(-h - rng.randf_range(7, 15), tall2 * 0.5 - 6.0, bz2))

	# --- boss arena extras: a great kiln mouth behind the gate ---
	if type == "boss":
		var kiln := Clay.pot(Clay.URN, Clay.mat(B.wall * 1.3, 0.5, true, 0.04), Vector3(3.2, 3.0, 2.0))
		add.call(kiln, Vector3(-h * 0.55, -0.2, -h - 3.2))
		var mouth := Clay._mi(Clay._sph(1.0), Clay.glow(Color(1.0, 0.55, 0.12), 4.0), Vector3.ZERO, Vector3(1.6, 1.3, 0.4))
		add.call(mouth, Vector3(-h * 0.55, 2.2, -h - 1.4))
		var kl := OmniLight3D.new(); kl.light_color = Color(1.0, 0.5, 0.18); kl.light_energy = 3.0; kl.omni_range = 16
		add.call(kl, Vector3(-h * 0.4, 3.0, -h + 1.0))

	# --- weather ---
	var w := FX.weather(B.weather, h + 2.0)
	add.call(w, w.position)
	return nodes

# ------------------------------------------------------------------------------------------
## [a, b] minus the cut intervals, as a list of [from, to] pieces (pieces shorter than 0.05 m dropped)
static func _segments(a: float, b: float, cuts: Array) -> Array:
	var out := []
	var x := a
	var cs := cuts.duplicate(); cs.sort_custom(func(p, q): return p[0] < q[0])
	for c in cs:
		if c[0] - x > 0.05: out.append([x, c[0]])
		x = max(x, c[1])
	if b - x > 0.05: out.append([x, b])
	return out

## Round 6 (spec 6 M1.5, plane I): a drying rack, 2.4 m wide x 2.6 m high, 3 shelves, 4-6 unfired pots per shelf
## (pale #C9BFAE, no glaze, no glow). Local x = along the wall, +z = into the room.
static func _drying_rack(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var wood := Clay.mat(Color(0.30, 0.22, 0.15), 0.25, true, 0.01)
	var pale := Clay.mat(Color(0.788, 0.749, 0.682), 0.15, true, 0.02)
	for sx in [-1.15, 1.15]:
		for sz in [0.0, 0.42]:
			n.add_child(Clay._mi(Clay._box(Vector3(0.08, 2.6, 0.08)), wood, Vector3(sx, 1.3, sz)))
	for k in 3:
		var y := 0.45 + k * 0.8
		n.add_child(Clay._mi(Clay._box(Vector3(2.4, 0.06, 0.5)), wood, Vector3(0, y, 0.21)))
		var cnt := rng.randi_range(4, 6)
		for j in cnt:
			var x: float = -0.95 + (1.9 / maxf(1.0, cnt - 1.0)) * j + rng.randf_range(-0.05, 0.05)
			var prof = [Clay.AMPHORA, Clay.BELLY, Clay.BOWL][rng.randi() % 3]
			var s := rng.randf_range(0.32, 0.46)
			n.add_child(Clay.pot(prof, pale, Vector3(s, s, s), Vector3(x, y + 0.03, 0.21)))
	return n

## Round 6 (spec 6 M1.5, plane II): a dark vertical soot smear on a wall face, 0.6-1.2 m wide (wall colour x 0.5).
static func _soot_streak(B: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(0.6, 1.2)
	var m := Clay.mat(B.wall * 0.5, 0.05, false)
	n.add_child(Clay._mi(Clay._box(Vector3(w, 2.4, 0.03)), m, Vector3(0, 2.6, 0.0)))
	n.add_child(Clay._mi(Clay._box(Vector3(w * 0.55, 0.9, 0.03)), m, Vector3(rng.randf_range(-0.15, 0.15), 1.25, 0.0)))
	return n

static func _column(m: Material, trim: Material, tall: float, broken: bool, rng: RandomNumberGenerator, r := 0.38) -> Node3D:
	var n := Node3D.new()
	var ht := tall * (rng.randf_range(0.35, 0.6) if broken else 1.0)
	n.add_child(Clay._mi(Clay._box(Vector3(r * 2.6, 0.3, r * 2.6)), trim, Vector3(0, 0.15, 0)))
	n.add_child(Clay._mi(Clay._cyl(r * 0.9, r, ht, 12), m, Vector3(0, ht * 0.5 + 0.3, 0)))
	# flutes (painted grooves) – thin dark slats
	for k in 6:
		var a := k * TAU / 6.0
		var fl := Clay._mi(Clay._box(Vector3(0.04, ht * 0.85, 0.04)), Clay.mat(Color(0.05, 0.03, 0.03), 0.0, false), Vector3(sin(a) * r * 0.93, ht * 0.5 + 0.3, cos(a) * r * 0.93))
		n.add_child(fl)
	if broken:
		var cap := Clay._mi(Clay._cyl(r * 0.6, r * 0.9, 0.25, 7), m, Vector3(0, ht + 0.4, 0))
		cap.rotation = Vector3(rng.randf() * 0.4, 0, rng.randf() * 0.4)
		n.add_child(cap)
	else:
		n.add_child(Clay._mi(Clay._cyl(r * 1.4, r * 0.95, 0.3, 12), trim, Vector3(0, ht + 0.45, 0)))
		n.add_child(Clay._mi(Clay._box(Vector3(r * 3.0, 0.25, r * 3.0)), trim, Vector3(0, ht + 0.72, 0)))
	return n

static func _broken_column(m: Material, trim: Material, rng: RandomNumberGenerator) -> Node3D:
	var n := _column(m, trim, 3.0, true, rng, 0.3)
	# toppled drum beside it
	var drum := Clay._mi(Clay._cyl(0.28, 0.28, 0.6, 12), m, Vector3(0.6, 0.28, 0.2))
	drum.rotation = Vector3(0, rng.randf() * TAU, PI / 2)
	n.add_child(drum)
	return n

static func _rubble(m: Material, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	for i in rng.randi_range(3, 6):
		var s := rng.randf_range(0.15, 0.45)
		var b := Clay._mi(Clay._box(Vector3(s, s * 0.7, s * 0.9)), m, Vector3(rng.randf_range(-0.6, 0.6), s * 0.3, rng.randf_range(-0.6, 0.6)))
		b.rotation = Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6)
		n.add_child(b)
	return n

static func _urn_cluster(B: Dictionary, rng: RandomNumberGenerator, count: int) -> Node3D:
	var n := Node3D.new()
	var tints := [Color(0.72, 0.38, 0.22), Color(0.62, 0.42, 0.26), B.trim * 0.85, B.wall * 1.5]
	var unfired: bool = B.get("biome_props", "") == "racks"   # round 6 plane I: floor pots in the same pale unfired clay
	if unfired: tints = [Color(0.788, 0.749, 0.682), Color(0.75, 0.71, 0.645), Color(0.82, 0.78, 0.71)]
	for i in count:
		var prof = [Clay.AMPHORA, Clay.BELLY, Clay.BELLY][rng.randi() % 3]
		var s := rng.randf_range(0.55, 1.0)
		var u := Clay.pot(prof, Clay.mat(tints[rng.randi() % tints.size()], 0.6, true, 0.02), Vector3(s, s, s) * 0.85,
			Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45)))
		if rng.randf() < 0.25: u.rotation.z = rng.randf_range(0.3, 1.2)
		n.add_child(u)
		# painted band
		var band := Clay._mi(Clay._cyl(0.36 * s * 0.85, 0.36 * s * 0.85, 0.06, 16), Clay.mat(Color(0.08, 0.05, 0.04), 0.2, false), u.position + Vector3(0, 0.5 * s * 0.85, 0))
		if u.rotation.z == 0.0 and not unfired: n.add_child(band)
	return n

static func _banner(B: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var cloth := Clay.mat(B.trim.lerp(B.glow, 0.25) * 0.75, 0.5, true, 0.015)
	n.add_child(Clay._mi(Clay._cyl(0.04, 0.04, 1.3, 6), Clay.mat(Color(0.1, 0.06, 0.05)), Vector3(0, 0.9, 0.05), Vector3.ONE))
	n.get_child(0).rotation.z = PI / 2
	n.add_child(Clay._mi(Clay._box(Vector3(1.0, 1.8, 0.05)), cloth, Vector3(0, 0.0, 0.06)))
	n.add_child(Clay._mi(Clay._sph(0.18), Clay.glow(B.glow, 2.0), Vector3(0, 0.1, 0.1), Vector3(1, 1, 0.3)))
	n.add_child(Clay._mi(Clay._cyl(0.0, 0.5, 0.45, 3), cloth, Vector3(0, -1.0, 0.06), Vector3(1, 1, 0.1), ))
	n.get_child(3).rotation.z = PI
	return n

static func _brazier(B: Dictionary, m: Material, trim: Material) -> Node3D:
	var n := Node3D.new()
	n.add_child(Clay._mi(Clay._cyl(0.14, 0.22, 1.0, 8), m, Vector3(0, 0.5, 0)))
	n.add_child(Clay.pot(Clay.BOWL, trim, Vector3(1.0, 1.0, 1.0), Vector3(0, 1.0, 0)))
	n.add_child(Clay._mi(Clay._sph(0.3), Clay.glow(B.glow, 3.5), Vector3(0, 1.2, 0), Vector3(1, 0.4, 1)))
	var f := FX.flame(B.glow, 1.3)
	f.position = Vector3(0, 1.3, 0)
	n.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = B.glow; l.light_energy = float(B.get("braz_e", 1.1)); l.omni_range = float(B.get("braz_r", 5.5))   # round 4: narrower warm pools
	l.position = Vector3(0, 1.8, 0)
	n.add_child(l)
	return n

static func _gate(B: Dictionary, m: Material, trim: Material) -> Node3D:
	var n := Node3D.new()
	for s in [-1, 1]:
		n.add_child(Clay._mi(Clay._box(Vector3(0.7, 4.2, 0.9)), m, Vector3(1.6 * s, 2.1, 0)))
	n.add_child(Clay._mi(Clay._box(Vector3(4.2, 0.7, 1.0)), trim, Vector3(0, 4.4, 0)))
	n.add_child(Clay._mi(Clay._cyl(0.0, 1.2, 0.9, 3), trim, Vector3(0, 5.1, 0), Vector3(1.6, 1, 0.5)))
	# glowing doorway veil
	var veil := Clay._mi(Clay._box(Vector3(2.5, 4.0, 0.1)), Clay.glow(B.glow * 0.8, 1.6), Vector3(0, 2.0, -0.3))
	veil.add_to_group("exit_veil")   # round 3 P3: RunController dims it in a fight and lights it when the room is clear
	veil.set_meta("glow", B.glow)
	n.add_child(veil)
	n.add_child(Clay._mi(Clay._sph(0.32), Clay.glow(Color(1.0, 0.9, 0.6), 4.0), Vector3(0, 4.4, 0.55)))
	var l := OmniLight3D.new(); l.light_color = B.glow; l.light_energy = 2.0; l.omni_range = 6
	l.position = Vector3(0, 2.0, 1.2)
	l.add_to_group("exit_light")
	n.add_child(l)
	# round 6 (spec 6 M2): a 2.4 x 2.0 m additive glow on the threshold, shown only while the door is lit (door.gd)
	var sp := MeshInstance3D.new(); var spm := PlaneMesh.new(); spm.size = Vector2(2.4, 2.0)
	sp.mesh = spm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.0); gt.fill_to = Vector2(0.5, 1.0)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 0.85)); gr.set_color(1, Color(1, 1, 1, 0.0)); gt.gradient = gr
	sm.albedo_texture = gt
	sm.albedo_color = B.glow.lightened(0.2)
	sp.material_override = sm
	sp.position = Vector3(0, 0.03, 1.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.add_to_group("exit_spill")
	sp.visible = false
	n.add_child(sp)
	return n

static func _biome_prop(biome: String, B: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	match biome:
		"frost":
			for i in rng.randi_range(3, 6):
				var hgt := rng.randf_range(0.4, 1.4)
				var c := Clay._mi(Clay._cyl(0.0, rng.randf_range(0.1, 0.22), hgt, 5), Clay.glow(Color(0.55, 0.9, 1.0), 1.2), Vector3(rng.randf_range(-0.4, 0.4), hgt * 0.5, rng.randf_range(-0.4, 0.4)))
				c.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				n.add_child(c)
		"ash":
			n.add_child(Clay._mi(Clay._sph(0.6), Clay.mat(Color(0.42, 0.41, 0.38), 0.2, true, 0.02), Vector3(0, 0, 0), Vector3(1.3, 0.45, 1.0)))
			var post := Clay._mi(Clay._cyl(0.08, 0.12, 1.6, 6), Clay.mat(Color(0.1, 0.08, 0.07), 0.3), Vector3(0.2, 0.8, 0))
			post.rotation.z = 0.25
			n.add_child(post)
			n.add_child(Clay._mi(Clay._sph(0.06), Clay.glow(B.glow, 3.0), Vector3(0.38, 1.55, 0)))
		"hub":
			n.add_child(_urn_cluster(B, rng, 2))
		_:
			# little kiln chimney with a live coal
			n.add_child(Clay.pot([Vector2(0.0,0.0), Vector2(0.45,0.0), Vector2(0.4,0.6), Vector2(0.25,1.3), Vector2(0.22,1.5), Vector2(0.0,1.5)], Clay.mat(B.wall * 1.4, 0.5, true, 0.02)))
			n.add_child(Clay._mi(Clay._sph(0.16), Clay.glow(B.glow, 4.0), Vector3(0, 0.3, 0.36), Vector3(1, 1, 0.4)))
	return n
