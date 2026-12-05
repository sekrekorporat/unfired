extends Node
## Save — persistent meta state (autoload). user:// JSON.
const PATH := "user://unfired_save.json"

var data := {
	"shards": 0,
	"embers": 0,
	"wheel": {},        # node n -> "a"/"b" (chosen side), and "n_lvl" -> level
	"wheel_unlocked": {},
	"oaths": {},        # oath id -> rank
	"ledger_done": {},  # ledger id -> true
	"ledger_prog": {},  # counters: rime_shatter, bloom_motes, duos_seen(dict), surface_choices(dict)
	"clears": 0,
	"deaths": 0,
	"runs": 0,
	"best_time": 0.0,
	"seen_lines": [],   # dialogue text already shown (no-repeat)
	"soft_clay": false,
	"soft_clay_stacks": 0,
	"second_weapon": false,
}

func _ready() -> void:
	load_game()

func load_game() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	var txt := f.get_as_text()
	f.close()
	var j = JSON.parse_string(txt)
	if typeof(j) == TYPE_DICTIONARY:
		for k in j.keys():
			data[k] = j[k]

func save_game() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

func wheel_side(n:int) -> String:
	return data.wheel.get(str(n), "a")

func set_wheel_side(n:int, side:String) -> void:
	data.wheel[str(n)] = side
	save_game()

func wheel_unlocked(n:int) -> bool:
	return data.wheel_unlocked.get(str(n), false)

func unlock_wheel(n:int) -> void:
	data.wheel_unlocked[str(n)] = true
	save_game()

func oath_rank(id:String) -> int:
	return int(data.oaths.get(id, 0))

func total_weight() -> int:
	var w := 0
	for o in Data.OATHS:
		w += oath_rank(o.id) * int(o.weight)
	return w

func line_seen(text:String) -> bool:
	return text in data.seen_lines

func mark_line(text:String) -> void:
	if not line_seen(text):
		data.seen_lines.append(text)

func add_shards(n:int) -> void:
	data.shards += n
func add_embers(n:int) -> void:
	data.embers += n

func bump(counter:String, n:int=1) -> void:
	data.ledger_prog[counter] = int(data.ledger_prog.get(counter,0)) + n
