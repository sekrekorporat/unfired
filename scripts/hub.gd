extends Node3D
## Hub — the Potter's workshop between runs. Ananke (the Potter) at her wheel, the kiln
## door that starts a descent, and interact points for the Potter's Wheel tree, Oaths and
## the Fate's Ledger. In group "hub".

signal start_run_requested
signal focus_changed(node)

const ROOM := 20.0

var ui
var player: Player
var ananke: Node3D
var door_pos := Vector3(0, 0, -8)
var wheel_pos := Vector3(-6, 0, -2)
var oath_pos := Vector3(6, 0, -2)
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
	var floor := Clay.room_floor(ROOM)
	world_add(floor)
	var h := ROOM * 0.5
	for seg in [[Vector3(0,0,-h),0.0],[Vector3(0,0,h),0.0],[Vector3(-h,0,0),PI/2],[Vector3(h,0,0),PI/2]]:
		world_add(Clay.wall_seg(ROOM, seg[0], seg[1]))
	# warm workshop light
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.7, 0.4); lamp.light_energy = 2.5; lamp.omni_range = 26
	lamp.position = Vector3(0, 6, 0); world_add(lamp)
	# Ananke figure at her wheel
	ananke = Clay.figure("elite")
	ananke.scale = Vector3(0.9,0.9,0.9)
	ananke.position = Vector3(0, 0, 2)
	world_add(ananke)
	# the kiln door (glowing)
	var door := Clay.wall_seg(4.0, door_pos, 0.0)
	var dl := OmniLight3D.new(); dl.light_color = Color(1.0,0.45,0.15); dl.light_energy=4.0; dl.omni_range=8
	dl.position = door_pos + Vector3(0,2,0.5); world_add(dl)
	world_add(door)

func world_add(n: Node) -> void:
	add_child(n); _nodes.append(n)

func _spawn_player() -> void:
	player = preload("res://scripts/player.gd").new()
	add_child(player)
	player.global_position = Vector3(0, 0, 7)

func _process(_dt: float) -> void:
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
