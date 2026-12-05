extends Node
## Audio — sfx + music (autoload). Loads files from res://audio/ if present; no-ops otherwise.
## Bus volumes are driven by the options menu (linear 0..1).

var sfx := {}            # name -> AudioStream
var _music: AudioStreamPlayer
var _players: Array[AudioStreamPlayer] = []
var vol_master := 0.9
var vol_music := 0.7
var vol_sfx := 0.9
var cur_music := ""

func _ready() -> void:
	_music = AudioStreamPlayer.new()
	_music.bus = "Master"
	add_child(_music)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_load_dir("res://audio/sfx")
	_apply_vol()

func _load_dir(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not d.current_is_dir() and (fn.ends_with(".wav") or fn.ends_with(".ogg")):
			var key := fn.get_basename()
			var s = load(dir + "/" + fn)
			if s: sfx[key] = s
		fn = d.get_next()

func play(name: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	if not sfx.has(name): return
	for p in _players:
		if not p.playing:
			p.stream = sfx[name]
			p.pitch_scale = pitch * randf_range(0.96, 1.04)
			p.volume_db = vol_db + linear_to_db(vol_sfx * vol_master + 0.0001)
			p.play()
			return

func music(name: String) -> void:
	if cur_music == name: return
	cur_music = name
	var path := "res://audio/music/%s.ogg" % name
	if not ResourceLoader.exists(path):
		path = "res://audio/music/%s.wav" % name
	if not ResourceLoader.exists(path):
		_music.stop(); return
	var s = load(path)
	if s:
		if s is AudioStreamOggVorbis: s.loop = true
		_music.stream = s
		_music.volume_db = linear_to_db(vol_music * vol_master + 0.0001)
		_music.play()

func set_vol(master: float, mus: float, s: float) -> void:
	vol_master = master; vol_music = mus; vol_sfx = s
	_apply_vol()

func _apply_vol() -> void:
	if _music: _music.volume_db = linear_to_db(vol_music * vol_master + 0.0001)
