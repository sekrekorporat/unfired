extends Node3D
## RunController — one descent through the Kiln-Under. Builds rooms, spawns telegraphed
## enemies, locks rooms until cleared, shows door previews (power-now vs meta-currency),
## runs shop/heal/Fate-gate/boss, then the surface choice + ending. In group "run".

signal state_changed(label)

const ROOM := 26.0   # v2.1: Hades-scale chamber (the floor overflows the screen, camera follows)

var ui                      # set by main (the UI layer)
var player: Player
var stops := []             # list of {type, enemies?}
var idx := -1
var world: Node3D
var active_enemies := 0
var awaiting := ""          # "", "doors", "boons", "receive", "shop", "surface"
## Round 5 (spec 5 M2.1): the boon-received moment plays in the CLEARED room for this long (game time: a pause
## holds it; Space / E skips it), and only then does the next room load.
const RECEIVE_S := 1.6
var _recv_tok := 0
var pending_doors := []
## Round 5 (spec 5 M3): the three reward doors of the current run room (scripts/door.gd), lit on clear
const DoorT := preload("res://scripts/door.gd")
const DOOR_SHORT := {"boon": "Boon", "heal": "+25 HP", "maxhp": "+15 Max HP", "grog": "Grog",
	"shards": "Shards ×15", "embers": "Embers ×5", "continue": "Onward"}
var doors := []
var _door_prompt := ""
var _door_was_talking := false
var pending_boons := []
var curse_left := 0
var boss: Kilnwarden = null
var _room_nodes := []
var finished := false
var fav_at_start := ""
## Round 6 (spec 6 M1.2): the short run (8 stops, one or two per plane) for tests and shots. Set `short_run` on the
## node before begin(), or `RunScript.default_short = true` once (the scripted test), or pass the user arg --short-run.
var short_run := false
static var default_short := false
## Round 6 (spec 6 M1.3): the plane card layer (scripts/plane_card.gd), made in begin()
const PlaneCardT := preload("res://scripts/plane_card.gd")
const Planes := preload("res://scripts/planes.gd")
var card = null
var _card_tok := 0

func _ready() -> void:
	add_to_group("run")

func begin(the_world: Node3D, the_ui) -> void:
	world = the_world
	ui = the_ui
	Game.new_run()
	Audio.music("run")
	if default_short or "--short-run" in OS.get_cmdline_user_args(): short_run = true
	card = PlaneCardT.new()
	card.ui = ui
	add_child(card)
	_build_plan()
	_spawn_player()
	idx = -1
	_next_stop()

func _build_plan() -> void:
	# round 6 (spec 6 M1.2, sean msg 38336): one run = one firing, four kiln planes (scripts/planes.gd):
	# 13 stops (I: 2 fights + shop · II: fight, elite, heal · III: 2 fights + Fate · IV: 2 fights + shop · boss);
	# the short run has 8 (one or two per plane)
	stops = Planes.plan(short_run)

func _spawn_player() -> void:
	player = preload("res://scripts/player.gd").new()
	world.add_child(player)
	player.global_position = Vector3(0, 0, 6)

func _next_stop() -> void:
	# round 5 (spec 5 M2.1): safety net, no receive card ever carries into the next room
	if ui and ui.has_method("clear_receive"): ui.clear_receive()
	idx += 1
	if idx >= stops.size():
		return
	if curse_left > 0:
		curse_left -= 1
	_clear_room()
	var s = stops[idx]
	_build_room(s.type)
	# round 4 (QA 3 late S2): the last room's talk card never carries into the next room
	if ui and ui.has_method("hide_dialogue"): ui.hide_dialogue()
	# round 6 (spec 6 M1.3): the first stop of a plane (and the Kiln Mouth) opens with the plane card; a fight's
	# enemies spawn when the card's hold ends (0.4 s fade-in + 2.5 s hold, game time), never under the full card
	var delay := 0.0
	if bool(s.get("first", false)) and card != null:
		card.show_card(idx, Planes.card_lines(s), Planes.of(s).glow)
		delay = card.FADE_IN + card.HOLD
	match s.type:
		"combat": _start_combat_after(s.enemies, delay)
		"elite": _start_combat_after(["elite"], delay)
		"shop": _open_shop()
		"heal": _open_heal()
		"fate": _open_fate()
		"boss": _start_boss_after(delay)
	emit_signal("state_changed", "%s (room %d/%d)" % [s.type, idx+1, stops.size()])
	# round 6 (spec 6 M1.4): the label names the plane and the room in it ("II · Smoke Chamber  1/3"; boss "Kiln Mouth")
	var lbl := room_label_for(s)
	if ui: ui.set_room_label(lbl)
	if card != null and ui != null and ui.get("room_lbl") != null:
		var rl: Label = ui.room_lbl
		card.set_cone(int(s.get("plane", 0)), String(s.type) == "boss", lbl, rl.get_theme_font("font"), rl.get_theme_font_size("font_size"))

## Round 6 (spec 6 M1.4): the full form when it fits the label box at 1920x1080 (1920 px wide, 24 px margin each
## side, cone 44 px), else the short form "II · Smoke  1/3".
func room_label_for(s: Dictionary) -> String:
	var full := Planes.room_label(s, "full")
	if ui == null or ui.get("room_lbl") == null: return full
	var rl: Label = ui.room_lbl
	var f: Font = rl.get_theme_font("font")
	if f == null: return full
	var w := f.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, rl.get_theme_font_size("font_size")).x
	return full if w <= 1920.0 - 48.0 - 2.0 * 44.0 else Planes.room_label(s, "tiny")

## Round 6 (spec 6 M1.3): start a fight after `delay` seconds of game time (a pause holds it); a stale timer from a
## room that was left in the meantime does nothing.
func _start_combat_after(types: Array, delay: float) -> void:
	if delay <= 0.0 or not is_inside_tree():
		_start_combat(types); return
	awaiting = "card"
	_set_exit(false)
	_card_tok += 1
	var tok := _card_tok
	var my_idx := idx
	get_tree().create_timer(delay, false).timeout.connect(func():
		if tok != _card_tok or my_idx != idx or finished: return
		_start_combat(types))

# ---------- room geometry ----------
func _clear_room() -> void:
	_card_tok += 1
	for n in _room_nodes:
		if is_instance_valid(n): n.queue_free()
	_room_nodes.clear()
	doors.clear()
	_set_door_prompt("")
	for grp in ["enemy","shard_drop","pickup","decoy"]:
		for n in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(n): n.queue_free()

func _build_room(type: String) -> void:
	var h := ROOM * 0.5
	var biome: String = Env.biome_for(idx, type, stops[idx] if idx >= 0 and idx < stops.size() else {})
	for n in Env.build(world, type, biome, ROOM, idx * 7 + randi() % 1000):
		_room_nodes.append(n)
		# round 5 (M3.2): a gate frame tagged by env.gd becomes a reward door (dark until the room offers it)
		if n is Node3D and n.has_meta("door"):
			var d = DoorT.new()
			d.index = int(n.get_meta("door")); d.gate = n
			for c in n.get_children():
				if c.is_in_group("exit_veil"): d.veil = c
				elif c.is_in_group("exit_spill"): d.spill = c
				elif c is OmniLight3D: d.light = c
			doors.append(d)
	doors.sort_custom(func(a, b): return a.index < b.index)
	for d in doors: d.set_lit(false)
	if player:
		player.global_position = Vector3(0, 0, h - 2.0)

func _rand_pos() -> Vector3:
	var h := ROOM * 0.5 - 2.0
	# iter-02: rooms grew to 26 m, so spawn the pack in the middle band (not on the far wall) —
	# it starts on screen with the hero, like a Hades encounter
	return Vector3(randf_range(-h * 0.6, h * 0.6), 0, randf_range(-6.0, 2.0))

# ---------- combat ----------
func _start_combat(types: Array) -> void:
	awaiting = ""
	_set_exit(false)
	var extra := Game.enemies_extra
	var list := types.duplicate()
	for i in extra: list.append("lunger")
	active_enemies = 0
	for t in list:
		var e := preload("res://scripts/enemy.gd").new()
		e.configure(t)
		# Fate curse: harder while active
		if curse_left > 0:
			e.dmg *= 1.3
		world.add_child(e)
		e.global_position = _rand_pos()
		active_enemies += 1
	if idx == stops.size()-1: pass
	_watch_clear()
	if types == ["elite"]:
		_say("Ananke", "elite", true)

func _watch_clear() -> void:
	# poll every 0.3s for room clear
	var t := get_tree().create_timer(0.3)
	t.timeout.connect(_check_clear)

func _check_clear() -> void:
	if finished: return
	var n := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e): n += 1
	if n <= 0 and awaiting == "" and idx < stops.size() and stops[idx].type in ["combat","elite"]:
		_room_cleared()
	else:
		_watch_clear()

## Round 3 P3: the exit gate is a dim ember while enemies stand, and flares up (veil emission 3.2,
## light 4.5) the moment the room is clear, like a Hades door lighting its reward.
func _set_exit(open: bool) -> void:
	for v in get_tree().get_nodes_in_group("exit_veil"):
		var mi := v as MeshInstance3D
		if mi == null: continue
		var m := mi.material_override as StandardMaterial3D
		if m == null: continue
		var g: Color = mi.get_meta("glow", Color(1.0, 0.7, 0.35))
		m.albedo_color = g.lightened(0.45) if open else g * 0.22
		m.emission = g.lightened(0.3) if open else g * 0.25
		m.emission_energy_multiplier = 3.2 if open else 0.3
	for l in get_tree().get_nodes_in_group("exit_light"):
		(l as OmniLight3D).light_energy = 4.5 if open else 0.5

func _room_cleared() -> void:
	if doors.size() < 3: _set_exit(true)   # round 5 (M3.2): with reward doors only the offered ones light up
	Game.rooms_cleared += 1
	Save.bump("rooms_lifetime", 1)
	Audio.play("clear")
	_offer_doors()

# ---------- door previews ----------
func _offer_doors() -> void:
	awaiting = "doors"
	var pool := []
	# power-now options
	pool.append({"type":"boon","label":"Boon (a god's gift)"})
	pool.append({"type":"heal","label":"Heal Fountain (+25 HP)"})
	pool.append({"type":"maxhp","label":"+15 Max HP"})
	pool.append({"type":"grog","label":"Grog (+1 boon level)"})
	# meta-currency options
	pool.append({"type":"shards","label":"Shards x15 (kept on death)"})
	pool.append({"type":"embers","label":"Embers x5 (unlocks)"})
	pool.shuffle()
	var k := Game.boon_choices
	k = clamp(k, 2, 3)
	pending_doors = pool.slice(0, k)
	for pd in pending_doors: pd["short"] = DOOR_SHORT.get(pd.type, pd.label)
	# round 5 (spec 5 M3.2): the choices are lit doors on the north wall, not a list; the hero walks to one
	if not _light_doors() and ui: ui.show_doors(pending_doors)

## Lights one door per pending choice (3 -> all, 2 -> the outer two, 1 -> the centre). False when the room has no
## reward doors (the caller then falls back to the list).
func _light_doors() -> bool:
	if doors.size() < 3 or pending_doors.is_empty() or pending_doors.size() > 3: return false
	var slots: Array = [[1], [0, 2], [0, 1, 2]][pending_doors.size() - 1]
	for d in doors: d.set_lit(false)
	for j in slots.size():
		var d = doors[slots[j]]
		d.reward = pending_doors[j]; d.pick = j
		d.set_lit(true)
		# round 6 (spec 6 M3 / SOUND 5 package): a soft chime per lit door (SIDE A's audio.gd provides it)
		if Audio.has_method("reward_door"): Audio.reward_door(d.index, d.threshold())
	if ui and ui.has_method("hide_dialogue"):
		ui.hide_dialogue()   # as the list did (round 4, QA 3 late S2): no stale talk card over the doors
	_door_was_talking = false
	return true

func lit_doors() -> Array:
	return doors.filter(func(d): return d.lit)

func _unlight_doors() -> void:
	for d in doors: d.set_lit(false)
	_set_door_prompt("")

func _set_door_prompt(t: String) -> void:
	if t == _door_prompt: return
	_door_prompt = t
	if ui and ui.has_method("set_prompt"): ui.set_prompt(t)

## Round 5 (spec 5 M3.4): near a lit door the prompt reads "E — <label>"; E (the hub's interact action) picks it.
func _process(_dt: float) -> void:
	if awaiting != "doors" or doors.is_empty() or player == null or not is_instance_valid(player):
		if _door_prompt != "": _set_door_prompt("")
		return
	var near = null
	for d in doors:
		if d.near(player.global_position): near = d; break
	_set_door_prompt("" if near == null else "E — %s" % String(near.reward.get("label", "")))
	var talking: bool = ui != null and ui.get("dlg_box") != null and ui.dlg_box.visible
	if near != null and Input.is_action_just_pressed("interact") and not talking and not _door_was_talking:
		var j: int = near.pick
		if String(near.reward.get("type", "")) == "continue": take_continue()
		else: choose_door(j)
	_door_was_talking = talking

func choose_door(i: int) -> void:
	if awaiting != "doors": return
	if i < 0 or i >= pending_doors.size(): i = 0
	var d = pending_doors[i]
	awaiting = ""
	if Audio.has_method("reward_choose"): Audio.reward_choose()   # round 6 (M3)
	_unlight_doors()
	if ui: ui.hide_doors()
	match d.type:
		"boon": _offer_boons()
		"heal": Game.heal(25); _advance()
		"maxhp": Game.max_hp += 15; Game.hp += 15; Game.emit_signal("hp_changed", Game.hp, Game.max_hp); _advance()
		"grog":
			if Game.boons.size() > 0:
				var slot: String = Game.boons.keys()[0]
				Game.grog(slot)
				# round 3 (sean msg 37934, "boon upgrade"): the god whose boon grew answers in a pleased pose
				var b: Dictionary = Data.boon_by_id(String(Game.boons[slot].id))
				if b.has("god") and Data.GODS.has(b.god):
					_say(Data.GODS[b.god].name, "upgrade")
			# round 5 (spec 5 M2.1): the next room loads only after the upgrade line is closed (E / Space, or its timer)
			_after_line(_advance)
		"shards": Game.add_shards(15); _advance()
		"embers": Game.add_embers(5); _advance()
		_: _advance()

# ---------- boons ----------
func _offer_boons() -> void:
	awaiting = "boons"
	var god_keys := Data.GODS.keys()
	var g: String = god_keys[randi() % god_keys.size()]
	var choices := Data.boons_of(g).filter(func(b): return not _owned(b.id))
	choices.shuffle()
	var k: int = min(3, choices.size())
	# duo offer sometimes
	pending_boons = []
	for j in k:
		var b = choices[j]
		var rarity := _roll_rarity()
		pending_boons.append({"boon":b, "rarity":rarity})
	# god offer line
	_say(Data.GODS[g].name, "offer")
	if ui: ui.show_boons(pending_boons, Data.GODS[g].name)

func _owned(id: String) -> bool:
	for slot in Game.boons:
		if Game.boons[slot].id == id: return true
	for p in Game.passives:
		if p.id == id: return true
	return false

func _roll_rarity() -> String:
	var r := randf()
	if Save.wheel_unlocked(8) and Save.wheel_side(8)=="a" and idx <= 1:
		return "rare"
	if r < 0.60: return "common"
	elif r < 0.85: return "rare"
	elif r < 0.96: return "epic"
	return "heroic"

## Round 6 (spec 6 M0.1, QA 5 bug 2): a REAL click on a boon card crashed Godot (signal 11) because the pick tore the
## card down (hide_boons -> modal freed, receive card built) inside the card's own `pressed` signal, while the GUI was
## still delivering the mouse release. The pick now only claims the choice here and does the rest one frame later.
func choose_boon(i: int) -> void:
	if awaiting != "boons": return
	awaiting = "boon_pick"
	_choose_boon_now.call_deferred(i)

func _choose_boon_now(i: int) -> void:
	if awaiting != "boon_pick": return
	awaiting = ""
	if i < 0 or i >= pending_boons.size(): i = 0
	var c = pending_boons[i]
	Game.add_boon(c.boon, c.rarity, 1)
	if ui: ui.hide_boons()
	# round 5 (spec 5 M2.1, QA 4 bug 1): the receive moment plays HERE, in the cleared room, before the next room
	# exists (round 4 showed it and loaded the next room in the same frame, so the portrait stood over a live fight)
	var duo := Game.active_duos().size() > 0
	if duo:
		var sc:Dictionary = Save.data.ledger_prog.get("duos_seen", {})
		for d in Game.active_duos(): sc[d.id] = true
		Save.data.ledger_prog["duos_seen"] = sc
	var then := func():
		if duo:
			_say("Boreas", "duo")
			_after_line(_advance)
		else:
			_advance()
	if ui and ui.has_method("show_receive") and Data.GODS.has(String(c.boon.get("god", ""))):
		_receive(String(c.boon.name), Data.GODS[c.boon.god].name, String(c.rarity), then)
	else:
		awaiting = ""
		then.call()

## Round 5 (spec 5 M2.1): show the receive card, hold it RECEIVE_S of game time (paused = held), let Space / E skip
## it, close it, then call `then` (the next room, or the duo line first).
func _receive(boon_name: String, god: String, rarity: String, then: Callable) -> void:
	awaiting = "receive"
	if Audio.has_method("reward_boon"): Audio.reward_boon(rarity)   # round 6 (M3)
	_recv_tok += 1
	var tok := _recv_tok
	ui.show_receive(boon_name, god, rarity)
	var done := func():
		if tok != _recv_tok or awaiting != "receive": return
		awaiting = ""
		if ui.has_method("clear_receive"): ui.clear_receive()
		then.call()
	if "receive_skip" in ui: ui.receive_skip = done
	if is_inside_tree(): get_tree().create_timer(RECEIVE_S, false).timeout.connect(done)
	else: done.call()

## Round 5 (spec 5 M2.1): run cb once the current talk line is closed (by key or its own timer, at most 10 s).
func _after_line(cb: Callable) -> void:
	awaiting = "line"
	var go := func():
		if awaiting == "line": awaiting = ""
		cb.call()
	if ui and ui.has_method("when_line_done"): ui.when_line_done(go, 10.0)
	else: go.call()

# ---------- shop / heal / fate ----------
func _open_shop() -> void:
	awaiting = "shop"
	_say("Charon", "shop")
	var items := [
		{"label":"Heal +30 HP", "cost":40, "act":"heal"},
		{"label":"Random Boon", "cost":60, "act":"boon"},
		{"label":"Second Firing (+1 life)", "cost":80, "act":"life"},
	]
	if ui: ui.show_shop(items, Game.obols)

func shop_buy(i: int) -> void:
	if awaiting != "shop": return
	var items := [
		{"label":"Heal +30 HP", "cost":40, "act":"heal"},
		{"label":"Random Boon", "cost":60, "act":"boon"},
		{"label":"Second Firing", "cost":80, "act":"life"},
	]
	if i >= 0 and i < items.size() and Game.obols >= items[i].cost:
		Game.add_obols(-items[i].cost)
		if Audio.has_method("reward_buy"): Audio.reward_buy()   # round 6 (M3)
		match items[i].act:
			"heal": Game.heal(30)
			"life": Game.second_firings += 1
			"boon":
				var g = Data.GODS.keys()[randi()%4]
				var bs = Data.boons_of(g).filter(func(b): return not _owned(b.id))
				if bs.size() > 0: Game.add_boon(bs[randi()%bs.size()], "rare", 1)
		if ui: ui.show_shop(items, Game.obols)

func shop_leave() -> void:
	if awaiting != "shop": return
	awaiting = ""
	if ui: ui.hide_shop()   # round 6 (M0.2): closes the shop modal whether the button or code asked
	if ui and String(ui.get("_modal_name")) == "shop": ui._close_modal()
	_offer_continue()   # round 5 (M3.6): leave by the centre door ("Onward")

func _open_heal() -> void:
	awaiting = ""
	_say("Ananke", "heal")
	Game.heal(Game.max_hp * 0.4)
	# the door waits until her line is read (E / Space / J closes it sooner), at most 3 s; then the doors hide it
	if ui and ui.has_method("when_line_done"): ui.when_line_done(_offer_continue, 3.0)
	else: _offer_continue()

func _open_fate() -> void:
	awaiting = "fate"
	_say("Ananke", "fate_gate")
	if ui: ui.show_fate(self)

func decide_fate(accept: bool) -> void:
	if awaiting != "fate": return
	awaiting = ""
	# round 6 (spec 6 M0.2, QA 5 bug 5): a call from code closes the Fate Gate too (only its buttons did)
	if ui and String(ui.get("_modal_name")) == "fate": ui._close_modal()
	if accept:
		Game.hurt(Game.max_hp * 0.2)
		curse_left = 3
		var g = Data.GODS.keys()[randi()%4]
		var bs = Data.boons_of(g).filter(func(b): return not _owned(b.id))
		if bs.size() > 0: Game.add_boon(bs[randi()%bs.size()], "epic", 1)
	_offer_continue()   # round 5 (M3.6): leave by the centre door ("Onward")

func _offer_continue() -> void:
	awaiting = "doors"
	pending_doors = [{"type":"continue","label":"Onward","short":"Onward"}]
	# round 6 (spec 6 M1.6): the last stop of planes I-III names the chamber ahead ("To the Smoke Chamber")
	var nxt := next_plane_name()
	if nxt != "": pending_doors = [{"type":"continue","label":"To the " + nxt,"short":"To the " + nxt}]
	# round 5 (spec 5 M3.6): the centre door lights with an "Onward" mark; rooms without reward doors keep the list
	if not _light_doors() and ui: ui.show_doors(pending_doors)

## The next plane's short name when the current stop is the last of its plane and a new plane follows ("" otherwise;
## the boss is not a plane).
func next_plane_name() -> String:
	if idx < 0 or idx + 1 >= stops.size(): return ""
	var a: Dictionary = stops[idx]; var b: Dictionary = stops[idx + 1]
	if String(b.get("type", "")) == "boss" or int(b.get("plane", 0)) == int(a.get("plane", 0)): return ""
	return String(Planes.of(b).short)

func take_continue() -> void:
	if awaiting != "doors": return
	awaiting = ""
	_unlight_doors()
	if ui: ui.hide_doors()
	_advance()

# ---------- boss ----------
## Round 6 (spec 6 M1.3): the Kiln Mouth card holds first; the Kilnwarden steps in when its hold ends.
func _start_boss_after(delay: float) -> void:
	if delay <= 0.0 or not is_inside_tree():
		_start_boss(); return
	awaiting = "card"
	_card_tok += 1
	var tok := _card_tok
	var my_idx := idx
	get_tree().create_timer(delay, false).timeout.connect(func():
		if tok != _card_tok or my_idx != idx or finished: return
		_start_boss())

func _start_boss() -> void:
	awaiting = ""
	Audio.music("boss")
	boss = preload("res://scripts/kilnwarden.gd").new()
	world.add_child(boss)
	boss.global_position = Vector3(0, 0, -5)
	boss.boss_defeated.connect(_on_boss_dead)
	boss.boss_hp.connect(func(h, m): if ui: ui.set_boss_hp(h, m))
	if ui: ui.set_boss_hp(boss.hp, boss.maxhp)   # iter-01 eval: no boss bar until the first hit

func spawn_adds(n: int, at: Vector3) -> void:
	for i in n:
		var e := preload("res://scripts/enemy.gd").new()
		e.configure("exploder")
		world.add_child(e)
		e.global_position = at + Vector3(randf_range(-3,3),0,randf_range(-3,3))

func boss_line(cond: String) -> void:
	# round 4 (M2 "HUD stays visible"): the half-health line comes mid-fight, so it is a subtitle, not a conversation
	_say("Kilnwarden", cond, cond == "boss_half")

func _on_boss_dead() -> void:
	if ui: ui.set_boss_hp(0, 1)
	_check_ledger_victory()
	awaiting = "surface"
	_say("Hades", "surface")
	if ui: ui.show_surface(self)

func surface_choice(choice: String) -> void:
	if awaiting != "surface": return
	awaiting = ""
	_say("Hades", "ending_" + choice)
	var e := Game.resolve_ending(choice)
	Game.run_time = Game.run_time
	Save.data["last_cause"] = "clear"
	Game.end_run(true)
	finished = true
	Audio.music("hub")   # round 5 (SOUND 4 item 3 / spec 5 M2.5): the ending plays under the hub cue
	if ui: ui.show_ending(e, _run_stats(true))

# ---------- death ----------
func on_player_death() -> void:
	if finished: return
	finished = true
	Audio.play("death")
	Audio.music("")   # round 5 (SOUND 4 item 3 / spec 5 M2.5): the run music stops on death
	Save.data["last_cause"] = _cause_of_death()   # Ananke greets you with it in the workshop
	Game.end_run(false)
	if ui: ui.show_run_over(_cause_of_death(), _run_stats(false), self)

func _cause_of_death() -> String:
	# approximate: use last stop type
	if idx >= 0 and idx < stops.size():
		var t = stops[idx].type
		if t == "boss": return "death_boss"
		if t == "elite": return "death_brute"
	return "death_lunger"

func _run_stats(victory: bool) -> Dictionary:
	return {
		"victory": victory,
		"rooms": Game.rooms_cleared,
		"time": Game.run_time,
		"shards": Game.run_shards,
		"embers": Game.run_embers,
		"fav": Game.favoured_god(),
		"next_unlock": _next_unlock_hint(),
	}

func _next_unlock_hint() -> String:
	for node in Data.WHEEL:
		if not Save.wheel_unlocked(node.n):
			return "Potter's Wheel node %d (%d Shards)" % [node.n, 40 + node.n*20]
	return "all Wheel nodes unlocked"

func _advance() -> void:
	if finished: return
	# clear old shard/pickups between rooms
	_next_stop()

# ---------- ledger ----------
func _check_ledger_victory() -> void:
	if Game.rooms_cleared >= 6: Save.data.ledger_done["L1"] = true
	if not Game.healed_this_run: Save.data.ledger_done["L3"] = true
	if Game.gods_count() == 1: Save.data.ledger_done["L6"] = true
	if Game.gods_count() >= 4: Save.data.ledger_done["L7"] = true
	if Game.run_time < 14*60: Save.data.ledger_done["L9"] = true
	if Save.data.ledger_prog.get("L4_done", false): Save.data.ledger_done["L4"] = true
	Save.save_game()

# ---------- dialogue ----------
func _say(who: String, cond: String, bark := false) -> void:
	var pool := Data.LINES.filter(func(l): return l.who == who and l.cond == cond and not Save.line_seen(l.text))
	if pool.is_empty():
		pool = Data.LINES.filter(func(l): return l.who == who and l.cond == cond)
	if pool.is_empty(): return
	var line = pool[randi() % pool.size()]
	Save.mark_line(line.text)
	if bark and ui and ui.has_method("bark"):
		ui.bark(who, line.text)
		return
	if ui: ui.say(who, line.text, Poses.ctx_for(cond))
