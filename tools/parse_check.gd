extends Node
## Loads every script under res://scripts (with the autoloads up) so compile errors show without a full run.
## godot --headless --path . res://tools/parse_check.tscn
func _ready() -> void:
	var bad := 0
	for dir in ["res://scripts/", "res://tests/"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"): continue
			var s = load(dir + f)
			if s == null or not (s as GDScript).can_instantiate():
				print("PARSE FAIL ", dir + f); bad += 1
	print("PARSE_CHECK %d bad" % bad)
	get_tree().quit(bad)
