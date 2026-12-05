extends Node3D
## Hub — the Potter's workshop between runs. Ananke (the Potter) at her wheel, the kiln
## door that starts a descent, and interact points for the Potter's Wheel tree, Oaths and
## the Fate's Ledger. In group "hub".

signal start_run_requested
signal focus_changed(node)

const ROOM := 28.0   # v2.1: Hades-scale workshop

var ui
var player: Player
var ananke: Node3D
var door_pos := Vector3(0, 0, -12.2)
var wheel_pos := Vector3(-7, 0, -3)
var oath_pos := Vector3(7, 0, -3)
var _nodes := []
var _prompt := ""

func _ready() -> void:
	add_to_group("hub")

func enter(the_ui) -> void:
	ui = the_ui
	_build()
	_spawn_player()
	Audio.music("hub")
	if ui:
		ui.set_room_label("The Potter's Workshop")
		ui.hub_banner(Save.data.shards, Save.data.embers, Save.data.clears, Save.data.deaths)
	# Ananke greets by run count
	_say("Ananke", "hub_greet")

func _build() -> void:
	for n in _nodes:
		if is_instance_valid(n): n.queue_free()
	_nodes.clear()
	for n in Env.build(self, "hub", "hub", ROOM, 1):
		_nodes.append(n)
	var B: Dictionary = Env.BIOMES["hub"]
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.45); lamp.light_energy = 1.4; lamp.omni_range = 18
	lamp.position = Vector3(0, 6, 1); world_add(lamp)
	# Ananke, the Potter, at her wheel
	ananke = Clay.figure("ananke")
	ananke.position = Vector3(0, 0, 2)
	world_add(ananke)
	world_add(_potters_wheel(Vector3(0, 0, 3.1), 1.0))
	# Potter's Wheel station (upgrade tree): a great wheel with glowing spokes
	world_add(_potters_wheel(wheel_pos, 1.7, true))
	# Oath altar: stone plinth with an ember bowl and floating tablet
	var alt := Node3D.new()
	var sm := Clay.mat(Color(0.36, 0.24, 0.26), 0.4, true, 0.025)
	alt.add_child(Clay._mi(Clay._box(Vector3(1.4, 0.9, 1.0)), sm, Vector3(0, 0.45, 0)))
	alt.add_child(Clay._mi(Clay._box(Vector3(1.6, 0.15, 1.2)), Clay.mat(B.trim, 0.6, true, 0.02), Vector3(0, 0.95, 0)))
	alt.add_child(Clay._mi(Clay._box(Vector3(0.8, 1.1, 0.12)), Clay.mat(Color(0.2, 0.12, 0.18), 0.5, true, 0.02), Vector3(0, 1.9, 0)))
	alt.add_child(Clay._mi(Clay._box(Vector3(0.5, 0.06, 0.02)), Clay.glow(Color(0.8, 0.5, 1.0), 3.0), Vector3(0, 2.1, 0.07)))
	alt.add_child(Clay._mi(Clay._box(Vector3(0.5, 0.06, 0.02)), Clay.glow(Color(0.8, 0.5, 1.0), 3.0), Vector3(0, 1.85, 0.07)))
	alt.add_child(Clay._mi(Clay._box(Vector3(0.36, 0.06, 0.02)), Clay.glow(Color(0.8, 0.5, 1.0), 3.0), Vector3(0, 1.6, 0.07)))
	var ol := OmniLight3D.new(); ol.light_color = Color(0.75, 0.45, 1.0); ol.light_energy = 1.5; ol.omni_range = 5
	ol.position = Vector3(0, 2.0, 0.8); alt.add_child(ol)
	alt.position = oath_pos; world_add(alt)
	# rune circles marking the interact points
	for p in [door_pos, wheel_pos, oath_pos]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 1.25; tm.outer_radius = 1.4; tm.rings = 32
		ring.mesh = tm; ring.material_override = FX.tele_mat(B.glow)
		ring.position = Vector3(p.x, 0.03, p.z + (1.4 if p == door_pos else 1.3))
		ring.scale = Vector3(1, 0.05, 1)
		world_add(ring)

func _potters_wheel(pos: Vector3, s: float, station := false) -> Node3D:
	var n := Node3D.new()
	var wood := Clay.mat(Color(0.32, 0.18, 0.12), 0.4, true, 0.02)
	n.add_child(Clay._mi(Clay._cyl(0.35 * s, 0.5 * s, 0.5 * s, 12), wood, Vector3(0, 0.25 * s, 0)))
	n.add_child(Clay._mi(Clay._cyl(0.75 * s, 0.75 * s, 0.12 * s, 24), Clay.mat(Color(0.55, 0.36, 0.24), 0.5, true, 0.02), Vector3(0, 0.56 * s, 0)))
	var lump := Clay.pot(Clay.BOWL if station else Clay.AMPHORA, Clay.mat(Clay.TERRACOTTA, 0.6, true, 0.015), Vector3.ONE * 0.45 * s, Vector3(0, 0.62 * s, 0))
	n.add_child(lump)
	if station:
		for k in 8:
			var a := k * TAU / 8.0
			n.add_child(Clay._mi(Clay._box(Vector3(0.06, 0.02, 0.6 * s)), Clay.glow(Color(1.0, 0.75, 0.35), 2.5), Vector3(sin(a) * 0.35 * s, 0.63 * s, cos(a) * 0.35 * s)))
			n.get_child(n.get_child_count() - 1).rotation.y = a
	n.set_meta("spin", true)
	n.position = pos
	return n

func world_add(n: Node) -> void:
	add_child(n); _nodes.append(n)

func _spawn_player() -> void:
	player = preload("res://scripts/player.gd").new()
	add_child(player)
	player.global_position = Vector3(0, 0, 9)

func _process(_dt: float) -> void:
	for n in _nodes:
		if is_instance_valid(n) and n.has_meta("spin"): n.rotation.y += _dt * 0.8
	if player == null or not is_instance_valid(player): return
	var p := player.global_position
	var np := ""
	if p.distance_to(door_pos) < 2.2: np = "door"
	elif p.distance_to(wheel_pos) < 2.2: np = "wheel"
	elif p.distance_to(oath_pos) < 2.2: np = "oath"
	if np != _prompt:
		_prompt = np
		if ui: ui.set_prompt(_prompt_text(np))
	if np != "" and Input.is_action_just_pressed("interact"):
		_activate(np)

func _prompt_text(np: String) -> String:
	match np:
		"door": return "[E] Enter the Kiln — begin a descent"
		"wheel": return "[E] Potter's Wheel (spend Shards)"
		"oath": return "[E] Fate's Ledger & Oaths"
		_: return ""

func _activate(np: String) -> void:
	match np:
		"door":
			emit_signal("start_run_requested")
		"wheel":
			if ui: ui.show_wheel(self)
		"oath":
			if ui: ui.show_ledger(self)

# called by UI/test
func begin_descent() -> void:
	emit_signal("start_run_requested")

func wheel_unlock(n: int) -> bool:
	var cost := 40 + n*20
	if Save.wheel_unlocked(n): return false
	if Save.data.shards < cost: return false
	Save.data.shards -= cost
	Save.unlock_wheel(n)
	Save.save_game()
	return true

func wheel_swap(n: int, side: String) -> void:
	if Save.wheel_unlocked(n):
		Save.set_wheel_side(n, side)

func oath_set(id: String, rank: int) -> void:
	Save.data.oaths[id] = max(0, rank)
	Save.save_game()

func _say(who: String, cond: String) -> void:
	var pool := Data.LINES.filter(func(l): return l.who == who and l.cond == cond and not Save.line_seen(l.text))
	if pool.is_empty():
		pool = Data.LINES.filter(func(l): return l.who == who and l.cond == cond)
	if pool.is_empty(): return
	var line = pool[randi() % pool.size()]
	Save.mark_line(line.text)
	if ui: ui.say(who, line.text)
