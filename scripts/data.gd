extends Node
## Data — all static content (autoload). Boons, duos, wheel, oaths, ledger, endings,
## dialogue. Source of truth: /work/glazebreaker/design_doc.md. All invented names are ours.

# God keys and their tints (terracotta/glaze theme).
const GODS := {
	"boreas":     {"name":"Boreas",     "status":"Rime",   "tint":Color(0.55,0.80,0.98), "blurb":"North wind. Frost."},
	"hephaestus": {"name":"Hephaestus", "status":"Scorch", "tint":Color(1.00,0.52,0.20), "blurb":"The forge. Kiln-fire."},
	"demeter":    {"name":"Demeter",    "status":"Bloom",  "tint":Color(0.55,0.85,0.40), "blurb":"Harvest. Growth."},
	"nyx":        {"name":"Nyx",        "status":"Umbra",  "tint":Color(0.62,0.48,0.82), "blurb":"Night. Ash and shadow."},
}

const SLOTS := ["attack","special","cast","dash","plea"]

# Rarity ladder (our tints). mult scales the boon's main number.
const RARITY := {
	"common": {"name":"Common", "mult":1.0,  "tint":Color(0.90,0.88,0.84)},
	"rare":   {"name":"Rare",   "mult":1.5,  "tint":Color(0.45,0.65,1.00)},
	"epic":   {"name":"Epic",   "mult":2.0,  "tint":Color(0.72,0.45,0.95)},
	"heroic": {"name":"Heroic", "mult":2.5,  "tint":Color(1.00,0.35,0.30)},
}
const RARITY_ORDER := ["common","rare","epic","heroic"]

# 32 boons (8 per god). slot "passive"/"upgrade" do not occupy a combat slot.
# val = main number at Common; statuses applied via god.
var BOONS := [
	# Boreas
	{"id":"B1","god":"boreas","slot":"attack","name":"Northgale Strike","val":15,"desc":"Attacks apply +1 Rime and +%d%% dmg to Rimed foes."},
	{"id":"B2","god":"boreas","slot":"special","name":"Hoarfrost Cleave","val":2,"desc":"Special applies +%d Rime and slows its arc."},
	{"id":"B3","god":"boreas","slot":"cast","name":"Sleetshard","val":2,"desc":"Shards freeze: +%d Rime; lodged shards chill nearby."},
	{"id":"B4","god":"boreas","slot":"dash","name":"Driftstep","val":1,"desc":"Dash lays a frost trail; foes on it gain +%d Rime."},
	{"id":"B5","god":"boreas","slot":"plea","name":"Breath of the North","val":40,"desc":"Cone blizzard: heavy Rime, shatters max-Rime foes. %d dmg."},
	{"id":"B6","god":"boreas","slot":"passive","name":"Killing Frost","val":40,"desc":"Shatter bursts deal +%d%% AoE and spread Rime."},
	{"id":"B7","god":"boreas","slot":"passive","name":"Bitter Wind","val":15,"desc":"Rimed enemies deal -%d%% damage to you."},
	{"id":"B8","god":"boreas","slot":"upgrade","name":"Deep Winter","val":8,"desc":"Rime stacks to %d; shatter scales with stacks."},
	# Hephaestus
	{"id":"H1","god":"hephaestus","slot":"attack","name":"Forgestrike","val":6,"desc":"Attacks apply Scorch (%d dmg/s)."},
	{"id":"H2","god":"hephaestus","slot":"special","name":"Kiln-Slam","val":8,"desc":"Special leaves a kiln-fire ring that Scorches. %d dmg."},
	{"id":"H3","god":"hephaestus","slot":"cast","name":"Emberlodge","val":10,"desc":"Lodged shards tick Scorch and detonate on death. %d dmg."},
	{"id":"H4","god":"hephaestus","slot":"dash","name":"Cinderdash","val":12,"desc":"Dash through a foe Scorches it; dash-strike +%d fire."},
	{"id":"H5","god":"hephaestus","slot":"plea","name":"The Kiln's Mouth","val":60,"desc":"Column of kiln-fire; max-Scorch foes chain-explode. %d dmg."},
	{"id":"H6","god":"hephaestus","slot":"passive","name":"Firedamp","val":50,"desc":"Scorch death-explosions deal +%d%%."},
	{"id":"H7","god":"hephaestus","slot":"passive","name":"Tempered Clay","val":8,"desc":"Applying Scorch grants a heat-shield (absorb %d)."},
	{"id":"H8","god":"hephaestus","slot":"upgrade","name":"Overfire","val":15,"desc":"Fully-Scorched foes take +%d%% all damage."},
	# Demeter
	{"id":"D1","god":"demeter","slot":"attack","name":"Thornstrike","val":0.6,"desc":"Attacks Bloom; a Bloomed foe is rooted %.1fs."},
	{"id":"D2","god":"demeter","slot":"special","name":"Harvest Sweep","val":3,"desc":"Special scatters %d Bloom motes."},
	{"id":"D3","god":"demeter","slot":"cast","name":"Seedshard","val":8,"desc":"Shards sprout a thorn patch: roots + %d dmg over 3s."},
	{"id":"D4","god":"demeter","slot":"dash","name":"Verdant Step","val":4,"desc":"Dash drops a Bloom mote; motes heal +%d HP."},
	{"id":"D5","god":"demeter","slot":"plea","name":"Famine's End","val":2,"desc":"Roots all enemies %ds and heals you per foe."},
	{"id":"D6","god":"demeter","slot":"passive","name":"Golden Yield","val":50,"desc":"Bloom motes heal +%d%% and may drop a Shard."},
	{"id":"D7","god":"demeter","slot":"passive","name":"Deep Roots","val":20,"desc":"Rooted enemies take +%d%% damage."},
	{"id":"D8","god":"demeter","slot":"upgrade","name":"Perennial","val":1,"desc":"Bloom lasts longer and spreads on death."},
	# Nyx
	{"id":"N1","god":"nyx","slot":"attack","name":"Ashen Strike","val":150,"desc":"Backstabs apply Umbra and always crit (×1.5 damage)."},
	{"id":"N2","god":"nyx","slot":"special","name":"Veil Spin","val":1,"desc":"Special cloaks you 0.8s and leaves an Umbra cloud."},
	{"id":"N3","god":"nyx","slot":"cast","name":"Gloomshard","val":3,"desc":"Shards blind the foe %ds (free backstabs)."},
	{"id":"N4","god":"nyx","slot":"dash","name":"Nightstep","val":2,"desc":"Dash leaves a decoy that taunts %ds; taunted foes get crit."},
	{"id":"N5","god":"nyx","slot":"plea","name":"Mother Night's Shroud","val":4,"desc":"All enemies blinded; your crits guaranteed %ds."},
	{"id":"N6","god":"nyx","slot":"passive","name":"Backstabber's Due","val":30,"desc":"Umbra crits +%d%%; killing an Umbra'd foe refunds a dash."},
	{"id":"N7","god":"nyx","slot":"passive","name":"Shadeborn","val":40,"desc":"Standing still 1s fades you (-%d%% to be hit)."},
	{"id":"N8","god":"nyx","slot":"upgrade","name":"Starless","val":1,"desc":"Decoys burst in ash on expiry, applying Umbra."},
]

# 6 duos (all god pairs). req = two god keys.
var DUOS := [
	{"id":"glassfrost","name":"Glassfrost","req":["boreas","hephaestus"],"desc":"Rimed+Scorched foe: shatter also triggers burn explosion."},
	{"id":"greenhouse","name":"Greenhouse","req":["hephaestus","demeter"],"desc":"Scorched foes ignite Bloom patches into burning root-fields."},
	{"id":"permafrost","name":"Permafrost Garden","req":["boreas","demeter"],"desc":"Rooted foes gain +1 Rime/s; frozen roots hold till shatter."},
	{"id":"coldashes","name":"Cold Ashes","req":["boreas","nyx"],"desc":"Backstab on a Rimed foe maxes Rime; shatter refunds a dash."},
	{"id":"emberlight","name":"Emberlight","req":["hephaestus","nyx"],"desc":"Stealth-kill a Scorched foe drops an ash-ember (Scorch+blind)."},
	{"id":"lastharvest","name":"Last Harvest","req":["demeter","nyx"],"desc":"Cloaked mote pickups grant +20% dmg; rooted kills spawn a decoy."},
]

# Potter's Wheel — 8 nodes, each A/B.
var WHEEL := [
	{"n":1,"a":"Firstborn: +15% max HP","b":"Lastborn: +1 Second Firing (extra life)"},
	{"n":2,"a":"Thick Walls: +10% damage resist","b":"Thin Walls: +15% damage, -5% resist"},
	{"n":3,"a":"Quick Hands: +1 dash charge","b":"Steady Hands: dash recharges 25% faster"},
	{"n":4,"a":"Sharp Edge: +crit on backstab","b":"Heavy Edge: +base attack damage"},
	{"n":5,"a":"Generous Wheel: sometimes 4 boon choices","b":"Hidden Seams: prices -15%"},
	{"n":6,"a":"Open Kiln: see two rooms ahead","b":"Sealed Kiln: start with a random boon"},
	{"n":7,"a":"Deep Pockets: +gold cap, +1 slot","b":"Light Pockets: start with bonus Shards"},
	{"n":8,"a":"Potter's Favour: first boon guaranteed Rare+","b":"Potter's Trial: harder first room, doubled reward"},
]

# 6 Oaths (post-first-clear difficulty). Each adds reward weight.
var OATHS := [
	{"id":"harder","name":"Harder Clay","desc":"Enemies +HP","ranks":3,"weight":1},
	{"id":"sharper","name":"Sharper Teeth","desc":"Enemies +damage","ranks":3,"weight":1},
	{"id":"tighter","name":"Tighter Kiln","desc":"+enemies per room","ranks":2,"weight":2},
	{"id":"jealous","name":"Jealous Gods","desc":"Fewer boon choices","ranks":2,"weight":2},
	{"id":"cracked","name":"Cracked Vessel","desc":"Your max HP -20%","ranks":2,"weight":2},
	{"id":"haste","name":"Fated Haste","desc":"Room timer; slow clears punished","ranks":2,"weight":3},
]

# Fate's Ledger — 10 bounties.
var LEDGER := [
	{"id":"L1","desc":"Clear 6 rooms in a run","reward":"20 Embers"},
	{"id":"L2","desc":"Shatter 50 frozen enemies (lifetime)","reward":"30 Embers"},
	{"id":"L3","desc":"Reach the Kilnwarden without healing","reward":"15 Embers"},
	{"id":"L4","desc":"Kill the Kilnwarden with a Scorch explosion","reward":"25 Embers"},
	{"id":"L5","desc":"Trigger each Duo at least once (lifetime)","reward":"40 Embers"},
	{"id":"L6","desc":"Finish a run using one god's boons only","reward":"20 Embers"},
	{"id":"L7","desc":"Finish a run using all four gods","reward":"20 Embers"},
	{"id":"L8","desc":"Collect 200 Bloom motes (lifetime)","reward":"15 Embers"},
	{"id":"L9","desc":"Clear a run in under 14 minutes","reward":"200 Shards"},
	{"id":"L10","desc":"Make each of the three surface choices once","reward":"Ending tracker"},
]

# 8 endings. type: core/variant/true. Resolution H > variants > A/B.
var ENDINGS := [
	{"id":"H","type":"true","name":"UNFIRED","need_choice":"break","desc":"You refuse to be fired at all. You step off the wheel: neither god nor monster nor mortal. The cycle's first real break."},
	{"id":"D","type":"variant","name":"Frozen Throne","need_choice":"take","god":"boreas","desc":"The new underworld settles into a still, silent, perfect winter."},
	{"id":"E","type":"variant","name":"The Rekindled Kiln","need_choice":"take","god":"hephaestus","desc":"You relight the kiln and set it working; the underworld becomes a living forge."},
	{"id":"F","type":"variant","name":"The Green Grave","need_choice":"let","god":"demeter","desc":"Life overruns the cold kiln; flowers push up through the god's ashes."},
	{"id":"G","type":"variant","name":"Starless Court","need_choice":"any","god":"nyx","desc":"Mother Night slips onto the empty throne; the underworld fades into gentle shadow."},
	{"id":"C","type":"core","name":"The Broken Wheel","need_choice":"break","desc":"You shatter Ananke's spindle and defy Fate. The cycle stops; what comes after, no one can say."},
	{"id":"A","type":"core","name":"The Last Firing","need_choice":"let","desc":"You let him crumble; the kiln goes cold. The children wake unshaped, and you become finite, mortal clay."},
	{"id":"B","type":"core","name":"The New Underworld","need_choice":"take","desc":"You climb into the kiln and become the new god of the dead, inheriting the power and the slow dying."},
]

# Dialogue — 48 short lines with conditions. who: speaker. cond: a tag the caller can match.
var LINES := [
	# Ananke (Potter) — hub, reacting to death cause / run count.
	{"who":"Ananke","cond":"first_ever","text":"So. The kiln spat out another. Sit on the wheel, little vessel — let me see what cracked."},
	{"who":"Ananke","cond":"death_lunger","text":"A lunger caught you. They were the first he fired badly. Mind their flash."},
	{"who":"Ananke","cond":"death_lobber","text":"Struck from afar. Watch the ground, child — it tells you where the sky will land."},
	{"who":"Ananke","cond":"death_brute","text":"The big one's cone is slow. You were slower. Round the wheel again."},
	{"who":"Ananke","cond":"death_exploder","text":"It swelled, and you stayed. Clay does not argue with a bursting pot."},
	{"who":"Ananke","cond":"death_boss","text":"The Warden still holds the mouth. He was fired brightest of all — and look at him now."},
	{"who":"Ananke","cond":"run_3","text":"Three firings. Your edges are setting. Good."},
	{"who":"Ananke","cond":"run_5","text":"Five. The others rarely reach five. I begin to wonder what you'll choose up there."},
	{"who":"Ananke","cond":"fav_boreas","text":"You lean on the north wind. Careful — frost sets a thing before it's ready."},
	{"who":"Ananke","cond":"fav_hephaestus","text":"The smith watches you closely. He always liked the ones that take his fire."},
	{"who":"Ananke","cond":"fav_demeter","text":"Green follows your step. She would keep you growing forever, if you let her."},
	{"who":"Ananke","cond":"fav_nyx","text":"You walk in Night's shadow. She asks for nothing — and that is the most expensive gift."},
	{"who":"Ananke","cond":"clear","text":"You reached the surface and came back. No child has ever come back from there. Why did you?"},
	{"who":"Ananke","cond":"idle","text":"Every vessel on this wheel was spun toward one of three ends. I have never seen a fourth."},
	{"who":"Ananke","cond":"idle","text":"He is dying, yes. He was always dying. That is what an underworld is for."},
	{"who":"Ananke","cond":"idle","text":"Take the clay off the wheel too soon and it slumps. Too late and it cracks. You are, I think, exactly on time."},
	# round 3: workshop greetings (hub_greet) when nothing more specific applies
	{"who":"Ananke","cond":"hub_greet","text":"Back on the wheel, little pot. Let me feel where the kiln pressed hardest."},
	{"who":"Ananke","cond":"hub_greet","text":"Mind the shelf, the new pots are still soft. Now — what did the deep teach you?"},
	{"who":"Ananke","cond":"hub_greet","text":"Every crack you bring home is a map. Sit. We'll read it together."},
	{"who":"Ananke","cond":"idle","text":"Hands wet, wheel turning, mind still. That is the whole craft, and it took me an age to learn it."},
	# Boreas offers
	{"who":"Boreas","cond":"offer","text":"Still, child. Let the cold hold you together."},
	{"who":"Boreas","cond":"offer","text":"Frost is only patience. Take mine."},
	{"who":"Boreas","cond":"upgrade","text":"Ha! Colder still. Now you carry winter properly."},
	{"who":"Boreas","cond":"upgrade","text":"Good. The frost in you has learned to bite."},
	{"who":"Boreas","cond":"rival_hephaestus","text":"The smith would melt you to nothing. Stand with the north instead."},
	# Hephaestus offers
	{"who":"Hephaestus","cond":"offer","text":"Unfinished clay. Come — I'll fire you properly this time."},
	{"who":"Hephaestus","cond":"offer","text":"The kiln is low, but I have heat to spare for a willing vessel."},
	{"who":"Hephaestus","cond":"upgrade","text":"There — the seam holds. Another pass in the fire and you'll ring true."},
	{"who":"Hephaestus","cond":"upgrade","text":"Hotter, harder. That's how I like my work."},
	{"who":"Hephaestus","cond":"rival_boreas","text":"Frost? Frost cracks you. Fire sets you. Choose well."},
	# Demeter offers
	{"who":"Demeter","cond":"offer","text":"Even in a kiln, something wants to grow. Let it be you."},
	{"who":"Demeter","cond":"offer","text":"Take root, little one. Rooted things are hard to break."},
	{"who":"Demeter","cond":"upgrade","text":"See how it spreads when you tend it? Grow, little one."},
	{"who":"Demeter","cond":"upgrade","text":"A second bloom. The cold will hate you for it."},
	{"who":"Demeter","cond":"rival_nyx","text":"Night offers you an ending. I offer you a season. Take the season."},
	# Nyx offers
	{"who":"Nyx","cond":"offer","text":"Come into the ash. No one strikes what they cannot see."},
	{"who":"Nyx","cond":"offer","text":"I ask for nothing. Only that you remember who kept you hidden."},
	{"who":"Nyx","cond":"upgrade","text":"Deeper shadow. Fewer will ever find you."},
	{"who":"Nyx","cond":"upgrade","text":"You keep my gift close. I notice such things."},
	{"who":"Nyx","cond":"rival_demeter","text":"Growth is just a longer kind of dying. Shadow is kinder. Quieter."},
	# Charon (shop)
	{"who":"Charon","cond":"shop","text":"...Hrrm. (He gestures at the wares and holds out a hand for obols.)"},
	{"who":"Charon","cond":"shop","text":"...Hhhh. (The ferryman does not haggle. He never has.)"},
	# Hecate (ledger)
	{"who":"Hecate","cond":"ledger","text":"The Ledger keeps every promise Fate made about you. Fulfil one; she pays."},
	{"who":"Hecate","cond":"ledger","text":"Crossroads again, little vessel. Every room is one. So is every door."},
	# Kilnwarden (boss intro / phases)
	{"who":"Kilnwarden","cond":"boss_intro","text":"YOU ARE UNFIRED. SOFT. I WAS FIRED BRIGHTEST OF ALL — AND SEE WHAT BRIGHT BUYS."},
	{"who":"Kilnwarden","cond":"boss_half","text":"THE GLAZE... CRACKS. GOOD. LET IT. THERE IS LESS OF ME TO HURT."},
	{"who":"Kilnwarden","cond":"boss_die","text":"...tell the Potter. Tell her I only took the gift... she offered."},
	# Hades (surface)
	{"who":"Hades","cond":"surface","text":"My last child. You climbed all of it. Now — let me go, take my place, or break the wheel. Choose."},
	{"who":"Hades","cond":"ending_let","text":"Thank you. Let the kiln go cold. Let them wake unshaped, and free."},
	{"who":"Hades","cond":"ending_take","text":"Then the dying is yours now. I am sorry. And I am grateful."},
	{"who":"Hades","cond":"ending_break","text":"You would break her spindle? ...No child has dared. Go on, then. Break it."},
	# Flavour / misc
	{"who":"Ananke","cond":"fate_gate","text":"A harder road for a greater gift. Pay in blood, carry the curse three rooms, and I'll owe you."},
	{"who":"Ananke","cond":"heal","text":"Drink. The spring remembers what you were before the kiln. It will mend you a little."},
	{"who":"Ananke","cond":"elite","text":"This one he fired twice. Break its shell before you break the thing beneath."},
	{"who":"Ananke","cond":"true_hint","text":"There is a fourth end. I have never spun it. Perhaps because no vessel ever refused all four gifts at once."},
	{"who":"Boreas","cond":"duo","text":"Fire and frost, together? The vessel is cleverer than the gods."},
	{"who":"Hecate","cond":"idle","text":"He shaped you from grave-clay — earth of the dead and river-silt. You are, quite literally, made of goodbyes."},
	{"who":"Ananke","cond":"oaths","text":"You want it heavier? Then swear an Oath. Carry the Weight, and I'll weigh the reward to match."},
	{"who":"Hades","cond":"ending_true","text":"...I do not understand. You simply... stepped off. Neither fired nor broken. Just — unfinished. Forever. ...Perhaps that was always the way out."},
]

func boons_of(god:String) -> Array:
	return BOONS.filter(func(b): return b.god == god)

func boon_by_id(id:String) -> Dictionary:
	for b in BOONS:
		if b.id == id: return b
	return {}

func lines_for(cond:String) -> Array:
	return LINES.filter(func(l): return l.cond == cond)
