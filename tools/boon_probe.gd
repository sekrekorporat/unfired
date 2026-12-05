extends Node
## Round 3 P2c layout probe (headless, no GL): builds the boon screen for every god with 3 and 4 cards of
## mixed rarity and prints the boxes, so overflow shows without a render.
## godot --headless --path . res://tools/boon_probe.tscn
func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	var ui = load("res://scripts/ui.gd").new()
	add_child(ui)
	await get_tree().process_frame
	var bad := 0
	for g in Data.GODS:
		for n in [3, 4]:
			var ch := []
			var rs := ["common", "rare", "epic", "heroic"]
			var pool := []
			for b in Data.BOONS: if b.god == g: pool.append(b)
			for i in n: ch.append({"boon": pool[(i * 3 + n) % pool.size()], "rarity": rs[i % 4]})
			if n == 4: ch[3] = {"boon": Data.DUOS[0], "rarity": "epic"}
			ui.show_boons(ch, Data.GODS[g].name)
			for f in 4: await get_tree().process_frame
			var m: Control = ui.modal
			var col: VBoxContainer = null; var ban: PanelContainer = null
			for c in m.get_children():
				if c is VBoxContainer: col = c
				if c is PanelContainer: ban = c
			var cards := []
			for c in col.get_children(): if c is Button: cards.append(c)
			var line := "%s n=%d banner=%s col_bottom=%.0f" % [g, n, ban.get_rect(), col.position.y + col.size.y]
			if col.position.y + col.size.y > 1080: bad += 1; line += " OVERFLOW_SCREEN"
			print(line)
			for b in cards:
				var h: Control = b.get_child(0)
				var need: float = h.get_combined_minimum_size().y + 20.0
				var vr = b.find_child("ValueRow", true, false)
				var msg := "   card %s rect=%s need=%.0f valuerow=%s" % [b.get_child(0).get_child(1).get_child(0).get_child(0).text, b.get_rect(), need, vr != null]
				if vr: msg += " row='%s'|'%s'" % [vr.get_child(0).text, vr.get_child(1).text]
				if need > b.size.y + 0.5: bad += 1; msg += " OVERFLOW_CARD"
				if vr == null: bad += 1; msg += " NO_VALUE_ROW"
				print(msg)
	ui.hide_boons()
	# every boon gets a row
	for b in Data.BOONS:
		var st: Array = ui._boon_stat(b, "rare")
		if st.size() != 2: print("NO STAT ", b.id); bad += 1
	print("BOON_PROBE %d bad" % bad)
	get_tree().quit(bad)
