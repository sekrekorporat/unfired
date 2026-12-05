extends Node
## Game — current-run state + boon/meta application (autoload). Emits signals for HUD.

signal hp_changed(hp, maxhp)
signal plea_changed(v, maxv)
signal currency_changed()
signal boons_changed()
signal run_ended(victory)

# ---- run state ----
var max_hp := 80.0
var hp := 80.0
var second_firings := 1
var obols := 0            # in-run gold (lost on death)
var run_shards := 0       # shards earned this run (kept on death)
var run_embers := 0
var plea := 0.0
var plea_max := 100.0
var run_time := 0.0
var rooms_cleared := 0
var healed_this_run := false
var gods_used := {}       # god -> count of boons taken
var boons := {}           # slot -> {id,rarity,level}
var passives := []        # [{id,rarity,level}]
var tools := []           # kiln-tool ids
var curse_rooms := 0      # Fate-gate curse remaining
var in_run := false

# ---- derived mods (recomputed on boon change) ----
var dmg_mult := 1.0
var resist := 0.0
var dash_charges := 2
var dash_recharge_mult := 1.0
var backstab_crit := false
var boon_choices := 3
var enemy_hp_mult := 1.0
var enemy_dmg_mult := 1.0
var enemies_extra := 0
var room_timer := 0.0     # >0 => Fated Haste active

func new_run() -> void:
	boons = {}
	passives = []
	tools = []
	gods_used = {}
	obols = 10
	run_shards = 0
	run_embers = 0
	plea = 0.0
	run_time = 0.0
	rooms_cleared = 0
	healed_this_run = false
	curse_rooms = 0
	in_run = true
	second_firings = 1
	_apply_meta()
	hp = max_hp
	recompute()
	emit_signal("hp_changed", hp, max_hp)
	emit_signal("currency_changed")
	emit_signal("boons_changed")

func _apply_meta() -> void:
	# base
	max_hp = 80.0
	dash_charges = 2
	dash_recharge_mult = 1.0
	dmg_mult = 1.0
	resist = 0.0
	backstab_crit = false
	boon_choices = 3
	# Potter's Wheel nodes (only unlocked ones apply)
	for node in Data.WHEEL:
		var n:int = node.n
		if not Save.wheel_unlocked(n): continue
		var a := Save.wheel_side(n) == "a"
		if n == 1:
			if a: max_hp *= 1.15
			else: second_firings += 1
		elif n == 2:
			if a: resist += 0.10
			else:
				dmg_mult *= 1.15; resist -= 0.05
		elif n == 3:
			if a: dash_charges += 1
			else: dash_recharge_mult *= 0.75
		elif n == 4:
			if a: backstab_crit = true
			else: dmg_mult *= 1.10
		elif n == 5:
			if a and randf() < 0.5: boon_choices = 4
		elif n == 7:
			if not a: run_shards += 25
	# Oaths (post-clear difficulty)
	enemy_hp_mult = 1.0; enemy_dmg_mult = 1.0; enemies_extra = 0; room_timer = 0.0
	enemy_hp_mult += 0.15 * Save.oath_rank("harder")
	enemy_dmg_mult += 0.15 * Save.oath_rank("sharper")
	enemies_extra += Save.oath_rank("tighter")
	boon_choices -= Save.oath_rank("jealous")
	if Save.oath_rank("cracked") > 0:
		max_hp *= (1.0 - 0.20 * Save.oath_rank("cracked"))
	if Save.oath_rank("haste") > 0:
		room_timer = 45.0 - 10.0 * Save.oath_rank("haste")
	boon_choices = max(1, boon_choices)
	# Soft Clay easy mode
	if Save.data.get("soft_clay", false):
		resist += min(0.40, 0.02 * int(Save.data.get("soft_clay_stacks",0)))

func add_boon(boon: Dictionary, rarity: String, level: int = 1) -> void:
	var g:String = boon.god
	gods_used[g] = int(gods_used.get(g,0)) + 1
	if boon.slot in Data.SLOTS:
		boons[boon.slot] = {"id":boon.id, "rarity":rarity, "level":level}
	else:
		passives.append({"id":boon.id, "rarity":rarity, "level":level})
	recompute()
	emit_signal("boons_changed")

func grog(slot: String) -> void:
	if boons.has(slot):
		boons[slot].level += 1
		recompute(); emit_signal("boons_changed")

func recompute() -> void:
	# passive mods that affect base stats
	resist = resist  # (kept; per-run recompute of simple passives is cheap)

func status_on(god: String) -> bool:
	return int(gods_used.get(god,0)) > 0

func favoured_god() -> String:
	var best := ""; var bn := -1
	for g in gods_used.keys():
		if int(gods_used[g]) > bn:
			bn = int(gods_used[g]); best = g
	return best

func gods_count() -> int:
	return gods_used.size()

func active_duos() -> Array:
	var out := []
	for d in Data.DUOS:
		if status_on(d.req[0]) and status_on(d.req[1]):
			out.append(d)
	return out

func boon_val(slot: String, base: float) -> float:
	if not boons.has(slot): return 0.0
	var b = boons[slot]
	var r = Data.RARITY[b.rarity].mult
	return base * r * (1.0 + 0.25 * (b.level - 1))

func damage(base: float) -> float:
	return base * dmg_mult

# ---- health ----
func hurt(amount: float) -> bool:
	# returns true if death (after second firings consumed)
	amount *= (1.0 - clamp(resist, -0.5, 0.9))
	hp -= amount
	if Save.data.get("soft_clay", false):
		pass
	if hp <= 0.0:
		if second_firings > 0:
			second_firings -= 1
			hp = max_hp * 0.5
			emit_signal("hp_changed", hp, max_hp)
			return false
		hp = 0.0
		emit_signal("hp_changed", hp, max_hp)
		return true
	emit_signal("hp_changed", hp, max_hp)
	return false

func heal(amount: float) -> void:
	hp = min(max_hp, hp + amount)
	healed_this_run = true
	emit_signal("hp_changed", hp, max_hp)

func add_plea(v: float) -> void:
	plea = clamp(plea + v, 0.0, plea_max)
	emit_signal("plea_changed", plea, plea_max)

func spend_plea() -> bool:
	if plea >= plea_max:
		plea = 0.0
		emit_signal("plea_changed", plea, plea_max)
		return true
	return false

func add_shards(n:int) -> void:
	run_shards += n; emit_signal("currency_changed")
func add_embers(n:int) -> void:
	run_embers += n; emit_signal("currency_changed")
func add_obols(n:int) -> void:
	obols += n; emit_signal("currency_changed")

# ---- end of run ----
func end_run(victory: bool) -> void:
	in_run = false
	Save.data.shards += run_shards
	Save.data.embers += run_embers
	Save.data.runs += 1
	if victory:
		Save.data.clears += 1
	else:
		Save.data.deaths += 1
		if Save.data.get("soft_clay", false):
			Save.data.soft_clay_stacks = int(Save.data.get("soft_clay_stacks",0)) + 1
	if victory and (Save.data.best_time == 0.0 or run_time < Save.data.best_time):
		Save.data.best_time = run_time
	Save.save_game()
	emit_signal("run_ended", victory)

func resolve_ending(choice: String) -> Dictionary:
	# choice in {"let","take","break"}; record for ledger L10.
	var sc:Dictionary = Save.data.ledger_prog.get("surface_choices", {})
	sc[choice] = true
	Save.data.ledger_prog["surface_choices"] = sc
	var fav := favoured_god()
	for e in Data.ENDINGS:
		if e.type == "true":
			if choice == "break" and gods_count() >= 4:
				return e
	for e in Data.ENDINGS:
		if e.type == "variant":
			if e.get("god","") == fav:
				if e.need_choice == choice or (e.need_choice == "any" and choice in ["let","break"]):
					return e
	# core by choice, with the broken-wheel 3-god gate
	if choice == "break" and gods_count() >= 3:
		return _ending("C")
	if choice == "let": return _ending("A")
	if choice == "take": return _ending("B")
	return _ending("A")

func _ending(id:String) -> Dictionary:
	for e in Data.ENDINGS:
		if e.id == id: return e
	return Data.ENDINGS[0]
