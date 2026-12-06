class_name Status
extends RefCounted
## Round 6 (spec A1.0, sean msg 38290 / 38302 "yea"): ONE source of truth for the four god statuses (+ Blind).
## enemy.gd reads its numbers from here, and every line of explain text is built FROM these numbers, so the
## icons, the first-time strip, the boon-card keyword boxes and the pause-menu Status page can never drift from
## what the game does. No hand-typed figures in strings. The Kilnwarden ignores all statuses (kilnwarden.gd).

# --- Rime (Boreas) ---
const RIME_PER_HIT := 1          # an attack-slot Boreas boon adds 1 stack per hit (special: 2)
const RIME_SLOW_PER_STACK := 0.08
const RIME_SLOW_FLOOR := 0.4     # never slower than 40 % speed from stacks
const RIME_HIT_SLOW := 0.5       # a Rime hit also halves speed ...
const RIME_HIT_SLOW_T := 2.0     # ... for 2 s
const RIME_CAP := 5              # stacks to freeze
const RIME_CAP_BIG := 6          # brutes and elites
const RIME_CAP_DEEP := 8         # with the Deep Winter passive (B8)
const SHATTER_DMG := 20.0        # heavy hit or crit on a frozen foe
const SHATTER_R := 2.4
const SHATTER_B6 := 1.4          # Killing Frost (B6) multiplier
# --- Scorch (Hephaestus) ---
const SCORCH_DPS := 6.0          # Forgestrike (H1) raises it
const SCORCH_T := 3.0
const SCORCH_BURST := 0.15       # a foe that dies burning bursts for 15 % of its max HP ...
const SCORCH_BURST_H6 := 0.40    # ... 40 % with Firedamp (H6)
const SCORCH_BURST_R := 2.2
# --- Bloom (Demeter) ---
const BLOOM_CHANCE := 0.9
const BLOOM_ROOT_T := 0.6        # Thornstrike (D1) raises it
# --- Umbra (Nyx) ---
const UMBRA_N6_CRIT := 0.3       # Backstabber's Due (N6): crits on a marked foe +30 %, its death refunds a dash
# --- Blind (Nyx cast N3 only) ---
const BLIND_T := 3.0

const ORDER := ["rime", "scorch", "bloom", "umbra", "blind"]
const INFO := {
	"rime":   {"name": "Rime",   "god": "boreas",     "word": "Rimed"},
	"scorch": {"name": "Scorch", "god": "hephaestus", "word": "Scorched"},
	"bloom":  {"name": "Bloom",  "god": "demeter",    "word": "Rooted"},
	"umbra":  {"name": "Umbra",  "god": "nyx",        "word": "Marked"},
	"blind":  {"name": "Blind",  "god": "nyx",        "word": "Blinded"},
}
const BLIND_COL := Color(0.72, 0.72, 0.74)
## words that get the god colour in boon text (A1.3) -> status id
const KEYWORDS := {
	"rime": "rime", "rimed": "rime", "frozen": "rime", "freeze": "rime", "freezes": "rime",
	"scorch": "scorch", "scorched": "scorch", "scorches": "scorch",
	"bloom": "bloom", "bloomed": "bloom", "blooms": "bloom", "rooted": "bloom", "root": "bloom", "roots": "bloom",
	"umbra": "umbra", "umbra'd": "umbra",
	"blind": "blind", "blinded": "blind", "blinds": "blind",
}
## matched case-insensitively ("Roots all enemies", "rooted kills"); a possessive "'s" is not part of the word
static func keyword_id(w: String) -> String:
	var k := w.to_lower()
	if k.ends_with("'s"): k = k.substr(0, k.length() - 2)
	return String(KEYWORDS.get(k, ""))

static func color(id: String) -> Color:
	if id == "blind": return BLIND_COL
	var g: String = String(INFO.get(id, {}).get("god", ""))
	if g != "" and Data.GODS.has(g): return Data.GODS[g].tint
	return Color(1, 1, 1)

static func status_name(id: String) -> String:
	return String(INFO.get(id, {}).get("name", id.capitalize()))

static func _pct(x: float) -> String:
	return "%d%%" % int(round(x * 100.0))

static func _num(x: float) -> String:
	if absf(x - round(x)) < 0.001: return str(int(round(x)))
	return ("%.1f" % x)

static func _boon(id: String) -> String:
	var b = Data.boon_by_id(id)
	return String(b.get("name", id)) if b is Dictionary else id

## one short line (<= 90 characters) for the first-time strip and the keyword boxes
static func short_line(id: String) -> String:
	match id:
		"rime":
			return "Each hit adds a stack, -%s\u00a0speed each. %d stacks freeze; a heavy hit or crit shatters." % [
				_pct(RIME_SLOW_PER_STACK), RIME_CAP]
		"scorch":
			return "Burns %s damage per second for %s\u00a0s. A foe that dies burning bursts." % [
				_num(SCORCH_DPS), _num(SCORCH_T)]
		"bloom":
			return "%s chance to root the foe for %s\u00a0s. Rooted foes cannot move." % [
				_pct(BLOOM_CHANCE), _num(BLOOM_ROOT_T)]
		"umbra":
			return "Marks the foe for your Nyx boons."
		"blind":
			return "Blinded foes cannot turn to face you for %s\u00a0s: free backstabs." % _num(BLIND_T)
	return ""

## the full 1-2 lines for the pause-menu Status page (each <= 90 characters)
static func full_lines(id: String) -> Array:
	match id:
		"rime":
			return [
				"+%d stack per hit, each slowing %s (never below %s\u00a0speed); a hit also halves speed for %s\u00a0s." % [
					RIME_PER_HIT, _pct(RIME_SLOW_PER_STACK), _pct(RIME_SLOW_FLOOR), _num(RIME_HIT_SLOW_T)],
				"Freezes at %d stacks (%d on brutes and elites, %d with %s); a heavy hit or crit on a frozen foe shatters it for %s damage within %s\u00a0m." % [
					RIME_CAP, RIME_CAP_BIG, RIME_CAP_DEEP, _boon("B8"), _num(SHATTER_DMG), _num(SHATTER_R)],
			]
		"scorch":
			return [
				"Burns %s damage per second for %s\u00a0s (%s raises it)." % [_num(SCORCH_DPS), _num(SCORCH_T), _boon("H1")],
				"A foe that dies burning bursts for %s of its max HP within %s\u00a0m (%s with %s)." % [
					_pct(SCORCH_BURST), _num(SCORCH_BURST_R), _pct(SCORCH_BURST_H6), _boon("H6")],
			]
		"bloom":
			return [
				"%s chance to root the foe for %s\u00a0s (%s raises it)." % [_pct(BLOOM_CHANCE), _num(BLOOM_ROOT_T), _boon("D1")],
				"Rooted foes cannot move.",
			]
		"umbra":
			return [
				"Marks the foe for your Nyx boons. Alone it does nothing.",
				"With %s: crits on a marked foe deal %s more; its death refunds a dash." % [
					_boon("N6"), _pct(UMBRA_N6_CRIT)],
			]
		"blind":
			return ["With %s: shards blind the foe %s\u00a0s. It cannot turn to face you: free backstabs." % [
				_boon("N3"), _num(BLIND_T)]]
	return []

const BOSS_LINE := "The Kilnwarden shrugs off all of these."

## freeze threshold for this enemy (B8 passive, brutes / elites)
static func rime_cap_for(kind: String, passives: Array) -> int:
	for p in passives:
		if String(p.get("id", "")) == "B8": return RIME_CAP_DEEP
	return RIME_CAP_BIG if (kind == "brute" or kind == "elite") else RIME_CAP

## the statuses active on an enemy right now, in ORDER: [{id, stacks, frozen, frac}] (frac = time left / full,
## 1.0 for the steady ones). The Kilnwarden (no status vars) gives [].
static func active_on(e) -> Array:
	var out := []
	if e == null or not is_instance_valid(e) or e.get("rime") == null: return out
	var rime := int(e.get("rime"))
	var frozen := bool(e.get("frozen"))
	if rime > 0 or frozen:
		out.append({"id": "rime", "stacks": rime, "frozen": frozen, "frac": 1.0})
	var st := float(e.get("scorch_t"))
	if st > 0.0:
		var sm = e.get("scorch_max")
		out.append({"id": "scorch", "stacks": 0, "frozen": false,
			"frac": clampf(st / maxf(0.01, float(sm) if sm != null else SCORCH_T), 0.0, 1.0)})
	var rt := float(e.get("rooted_t"))
	if rt > 0.0:
		var rm = e.get("rooted_max")
		out.append({"id": "bloom", "stacks": 0, "frozen": false,
			"frac": clampf(rt / maxf(0.01, float(rm) if rm != null else BLOOM_ROOT_T), 0.0, 1.0)})
	if bool(e.get("umbra")):
		out.append({"id": "umbra", "stacks": 0, "frozen": false, "frac": 1.0})
	var bt := float(e.get("blind_t"))
	if bt > 0.0:
		out.append({"id": "blind", "stacks": 0, "frozen": false, "frac": clampf(bt / BLIND_T, 0.0, 1.0)})
	return out

## Blind is listed on the status page only once a boon that blinds is owned
static func blind_owned() -> bool:
	for b in Game.boons.values() + Game.passives:
		var bd := Data.boon_by_id(String(b.get("id", "")))
		if bd.is_empty():
			for d in Data.DUOS:
				if String(d.id) == String(b.get("id", "")): bd = d
		if not bd.is_empty() and ids_in_text(String(bd.get("desc", ""))).has("blind"): return true
	return false

## the status ids a boon's text names (for the keyword boxes, max 2)
static func ids_in_text(txt: String) -> Array:
	var out := []
	var rx := RegEx.new()
	rx.compile("[A-Za-z']+")
	for m in rx.search_all(txt):
		var id := keyword_id(m.get_string())
		if id != "" and not out.has(id): out.append(id)
	return out

## boon text with every status keyword wrapped in [b][color=...] (RichTextLabel bbcode)
static func bbcode(txt: String) -> String:
	var rx := RegEx.new()
	rx.compile("[A-Za-z']+")
	var out := ""
	var last := 0
	for m in rx.search_all(txt):
		var w := m.get_string()
		out += txt.substr(last, m.get_start() - last)
		var id := keyword_id(w)
		if id != "":
			out += "[b][color=#%s]%s[/color][/b]" % [color(id).to_html(false), w]
		else:
			out += w
		last = m.get_end()
	out += txt.substr(last)
	return out
