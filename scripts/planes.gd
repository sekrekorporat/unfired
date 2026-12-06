## Round 6 kiln planes (load with preload("res://scripts/planes.gd"); no class_name so the parse never needs the class cache)
## Round 6 (spec 6 M1.1, sean msg 38336 "make the different planes/stages based on the stages of kiln firing"):
## a run is one firing. The hero climbs a climbing kiln (noborigama): four chambers, each a real firing stage,
## then the Kilnwarden at the kiln mouth. Temperatures are standard ceramics figures (approximate).

const PLANES := [
	{"num":"I",   "name":"The Drying Racks",    "short":"Drying Racks",    "tiny":"Racks",   "stage":"Greenware", "temp":"up to 100 °C",    "biome":"greenware", "glow":Color(1.0, 0.86, 0.62)},
	{"num":"II",  "name":"The Smoke Chamber",   "short":"Smoke Chamber",   "tiny":"Smoke",   "stage":"Burnout",   "temp":"300 to 800 °C",   "biome":"burnout",   "glow":Color(1.0, 0.45, 0.15)},
	{"num":"III", "name":"The Bisque Terraces", "short":"Bisque Terraces", "tiny":"Bisque",  "stage":"Bisque",    "temp":"1000 °C",         "biome":"bisque",    "glow":Color(1.0, 0.55, 0.42)},
	{"num":"IV",  "name":"The Glaze Fire",      "short":"Glaze Fire",      "tiny":"Glaze",   "stage":"Glaze",     "temp":"1200 to 1300 °C", "biome":"glaze",     "glow":Color(1.0, 0.40, 0.12)},
]
## the boss stop: plane index 3 for counting, but its own card and label
const MOUTH := {"num":"", "name":"The Kiln Mouth", "short":"Kiln Mouth", "tiny":"Mouth", "stage":"Peak fire", "temp":"", "biome":"heart", "glow":Color(1.0, 0.52, 0.10)}

## The stops of one run. Each stop: {"type", "enemies"?, "plane" 0-3, "biome", "room" (1-based in its plane),
## "rooms" (stops in its plane), "first" (first stop of its plane)}. The boss stop has plane 3, biome "heart".
static func plan(short := false) -> Array:
	var raw: Array
	if short:
		raw = [
			[0, {"type":"combat","enemies":["lunger","lunger","lobber"]}], [0, {"type":"shop"}],
			[1, {"type":"combat","enemies":["lobber","lobber","exploder","lunger"]}], [1, {"type":"elite"}],
			[2, {"type":"heal"}], [2, {"type":"fate"}],
			[3, {"type":"combat","enemies":["brute","lobber","lobber","exploder"]}],
			[3, {"type":"boss"}],
		]
	else:
		raw = [
			[0, {"type":"combat","enemies":["lunger","lunger","lobber"]}],
			[0, {"type":"combat","enemies":["lunger","brute","lobber"]}],
			[0, {"type":"shop"}],
			[1, {"type":"combat","enemies":["lobber","lobber","exploder","lunger"]}],
			[1, {"type":"elite"}],
			[1, {"type":"heal"}],
			[2, {"type":"combat","enemies":["brute","exploder","lunger","lobber"]}],
			[2, {"type":"combat","enemies":["lunger","lunger","brute","exploder"]}],
			[2, {"type":"fate"}],
			[3, {"type":"combat","enemies":["brute","lobber","lobber","exploder"]}],
			[3, {"type":"combat","enemies":["brute","brute","lunger","lobber"]}],
			[3, {"type":"shop"}],
			[3, {"type":"boss"}],
		]
	var out := []
	var counts := {}
	for r in raw:
		if String(r[1].type) != "boss": counts[r[0]] = int(counts.get(r[0], 0)) + 1
	var seen := {}
	for r in raw:
		var s: Dictionary = r[1].duplicate(true)
		var p: int = r[0]
		s["plane"] = p
		if String(s.type) == "boss":
			s["biome"] = "heart"; s["room"] = 1; s["rooms"] = 1; s["first"] = true
		else:
			seen[p] = int(seen.get(p, 0)) + 1
			s["biome"] = String(PLANES[p].biome)
			s["room"] = seen[p]; s["rooms"] = counts[p]; s["first"] = seen[p] == 1
		out.append(s)
	return out

## The plane dictionary of a stop (the Kiln Mouth for the boss).
static func of(stop: Dictionary) -> Dictionary:
	if String(stop.get("type", "")) == "boss": return MOUTH
	return PLANES[clampi(int(stop.get("plane", 0)), 0, PLANES.size() - 1)]

## Card lines: ("II · THE SMOKE CHAMBER", "Burnout — 300 to 800 °C"); the boss: ("THE KILN MOUTH", "Peak fire").
static func card_lines(stop: Dictionary) -> Array:
	var p := of(stop)
	if String(stop.get("type", "")) == "boss": return [String(p.name).to_upper(), String(p.stage)]
	return ["%s · %s" % [p.num, String(p.name).to_upper()], "%s — %s" % [p.stage, p.temp]]

## HUD room label: "II · Smoke Chamber  1/3" (form "full"), "II · Smoke  1/3" (form "tiny"); the boss: "Kiln Mouth".
static func room_label(stop: Dictionary, form := "full") -> String:
	var p := of(stop)
	if String(stop.get("type", "")) == "boss": return String(p.short)
	var nm: String = p.short if form == "full" else p.tiny
	return "%s · %s  %d/%d" % [p.num, nm, int(stop.get("room", 1)), int(stop.get("rooms", 1))]
