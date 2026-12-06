extends Node
## Audio — sfx + music (autoload). Loads files from res://audio/ if present; no-ops otherwise.
## Round 3 (spec A2b, SOUND 2 package): three buses from res://default_bus_layout.tres (Master with a hard
## limiter at -1 dB, Music, SFX with a compressor), so the Options sliders (bus 0/1/2) work; volumes live on the
## buses, not on the players. 12 SFX voices with stealing (the oldest voice is reused instead of dropping the new
## sound), the same sound re-triggered within 30 ms is skipped, and music cues cross-fade over 0.6 s.
## Runs while the game is paused, so the music keeps playing under the pause menu.

const VOICES := 12
const RETRIGGER_S := 0.03
const XFADE_S := 0.6
const SILENT_DB := -60.0
## Round 4 (SOUND 3 package item 2): combat hits duck the music by 3 dB (30 ms down, 250 ms back) through an
## Amplify effect on the Music bus, so the duck never fights the Options slider (it is never more than slider -3 dB).
const DUCK_ON := ["hit", "heavy", "hurt", "explode", "bossphase"]
const DUCK_DB := -3.0

var sfx := {}            # name -> AudioStream
var _music: AudioStreamPlayer          # the cue that is playing (or fading in)
var _music_old: AudioStreamPlayer      # the cue fading out
var _players: Array[AudioStreamPlayer] = []
var _started := {}       # AudioStreamPlayer -> start time (s)
var _last_play := {}     # sound name -> last start time (s)
var _t := 0.0            # own clock (sum of frame deltas; no wall clock, so tests stay repeatable)
var _rng := RandomNumberGenerator.new()   # own RNG for pitch jitter, so sounds never shift the game's random rolls
var _tw_in: Tween
var _tw_out: Tween
var vol_master := 1.0
var vol_music := 0.63    # -4.0 dB
var vol_sfx := 0.71      # -3.0 dB (round 4, SOUND 3 item 2: less level into the limiter; was 0.81 = -1.8 dB)
var _duck_fx: AudioEffectAmplify
var _tw_duck: Tween
## Round 4 (SOUND 3 item 3): every BaseButton clicks ("ui", -8 dB), and the Master/Music/SFX bus volumes are saved
## to user://audio.cfg (on window close and every 5 s if changed) and loaded at start. Test runs (--test) neither
## load nor save it by themselves, so a test can never overwrite a player's settings.
var cfg_path := "user://audio.cfg"
var _saved_vols := []
var _save_t := 0.0
var _testing := false
var cur_music := ""
## Round 5 (spec A2.1, SOUND 4 item 1): positional enemy / boss sounds. 8 AudioStreamPlayer3D voices on the SFX bus
## (no distance attenuation, panning_strength 0.7, polyphony 1) and play_at(name, world_pos). The listener is an
## AudioListener3D that follows the game camera's orientation and sits where the camera looks at the floor, so a
## source left of the screen centre pans left (with the far ortho camera as listener 8 m read as only ~10 deg).
## Priority: a 3D voice playing "tell" or "bossphase" is never stolen: the oldest other voice is; if all 8 are
## priority voices, a new priority sound falls back to a plain 2D voice and any other new sound is dropped.
## (The 2D pool keeps plain steal-oldest: no enemy or boss calls it for tells any more.)
const VOICES3D := 8
const PRIORITY := ["tell", "bossphase"]
## SOUND 4 asked for panning_strength 0.7, but Godot multiplies it by the project's audio/general/3d_panning_strength
## (default 0.5): 0.7 gave only 3.7 dB left-over-right for a tell 8 m left (capture 6 Dec 08:08, target >= 4 dB).
## 1.0 x 0.5 = 0.5 effective -> about 6 dB (R = 1 - 0.5 of L at 90 degrees).
const PAN_STRENGTH := 1.0
var _players3d: Array[AudioStreamPlayer3D] = []
var _voice_name := {}    # AudioStreamPlayer / AudioStreamPlayer3D -> name of the sound it plays
var _listener: AudioListener3D
var dropped := 0         # positional sounds dropped because every 3D voice held a priority sound
## Round 6 (SOUND 5 part 1): every sound that really started, newest last (a spy for the side checks; capped)
var _last_names: Array[String] = []
var played_count := {}   # name -> how many times it started

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_rng.seed = 7
	_music = _new_music_player()
	_music_old = _new_music_player()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	for i in VOICES3D:
		var q := AudioStreamPlayer3D.new()
		q.bus = "SFX"
		q.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		q.panning_strength = PAN_STRENGTH
		q.max_polyphony = 1
		q.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(q)
		_players3d.append(q)
	_listener = AudioListener3D.new()
	add_child(_listener)
	_load_dir("res://audio/sfx")
	_ensure_duck()
	_testing = "--test" in OS.get_cmdline_user_args()
	if not _testing: load_cfg()
	_apply_vol()
	_saved_vols = bus_vols()
	get_tree().node_added.connect(_on_node_added)

func _process(delta: float) -> void:
	_t += delta
	_follow_camera()
	_save_t += delta
	if _save_t >= 5.0:
		_save_t = 0.0
		if not _testing and bus_vols() != _saved_vols: save_cfg()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _testing: save_cfg()

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_ui_click): n.pressed.connect(_ui_click)

func _ui_click() -> void:
	play("ui", 1.0, -8.0)

## Master/Music/SFX as linear volumes, rounded to 0.01 (what the Options sliders show)
func bus_vols() -> Array:
	var v := []
	for b in ["Master", "Music", "SFX"]:
		var i := AudioServer.get_bus_index(b)
		v.append(snappedf(db_to_linear(AudioServer.get_bus_volume_db(i)), 0.01) if i >= 0 else 1.0)
	return v

func save_cfg() -> void:
	var c := ConfigFile.new()
	var v := bus_vols()
	c.set_value("volume", "master", v[0]); c.set_value("volume", "music", v[1]); c.set_value("volume", "sfx", v[2])
	if c.save(cfg_path) == OK: _saved_vols = v

func load_cfg() -> bool:
	var c := ConfigFile.new()
	if c.load(cfg_path) != OK: return false
	vol_master = clampf(float(c.get_value("volume", "master", vol_master)), 0.0, 1.0)
	vol_music = clampf(float(c.get_value("volume", "music", vol_music)), 0.0, 1.0)
	vol_sfx = clampf(float(c.get_value("volume", "sfx", vol_sfx)), 0.0, 1.0)
	return true

func _new_music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = SILENT_DB
	add_child(p)
	return p

func _ensure_buses() -> void:
	# default_bus_layout.tres normally provides Master/Music/SFX; if it is missing, build the same layout here
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus(1); AudioServer.set_bus_name(1, "Music"); AudioServer.set_bus_send(1, "Master")
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus(2); AudioServer.set_bus_name(2, "SFX"); AudioServer.set_bus_send(2, "Master")

func _load_dir(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		# exported builds list "x.ogg.import" / "x.ogg.remap" instead of "x.ogg"
		var base := fn.trim_suffix(".import").trim_suffix(".remap")
		if not d.current_is_dir() and (base.ends_with(".wav") or base.ends_with(".ogg")):
			var key := base.get_basename()
			if not sfx.has(key):
				var s = load(dir + "/" + base)
				if s: sfx[key] = s
		fn = d.get_next()

func _ensure_duck() -> void:
	var i := AudioServer.get_bus_index("Music")
	if i < 0: return
	for k in AudioServer.get_bus_effect_count(i):
		if AudioServer.get_bus_effect(i, k) is AudioEffectAmplify:
			_duck_fx = AudioServer.get_bus_effect(i, k); return
	_duck_fx = AudioEffectAmplify.new()
	_duck_fx.volume_db = 0.0
	AudioServer.add_bus_effect(i, _duck_fx)

func _duck() -> void:
	if _duck_fx == null: return
	if _tw_duck: _tw_duck.kill()
	_tw_duck = create_tween().set_ignore_time_scale(true)   # hitstop must not stretch the duck
	_tw_duck.tween_method(func(d: float): _duck_fx.volume_db = d, _duck_fx.volume_db, DUCK_DB, 0.03)
	_tw_duck.tween_method(func(d: float): _duck_fx.volume_db = d, DUCK_DB, 0.0, 0.25)

func play(name: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	if not sfx.has(name): return
	if _last_play.has(name) and _t - float(_last_play[name]) < RETRIGGER_S: return
	_last_play[name] = _t
	var p: AudioStreamPlayer = null
	for q in _players:
		if not q.playing:
			p = q; break
	if p == null:
		# all voices busy: steal the one that started earliest
		p = _players[0]
		for q in _players:
			if float(_started.get(q, 0.0)) < float(_started.get(p, 0.0)): p = q
		p.stop()
	p.stream = sfx[name]
	p.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	p.volume_db = vol_db
	_started[p] = _t
	_voice_name[p] = name
	p.play()
	_log_play(name)
	if name in DUCK_ON: _duck()

func _log_play(name: String) -> void:
	_last_names.append(name)
	if _last_names.size() > 64: _last_names.pop_front()
	played_count[name] = int(played_count.get(name, 0)) + 1

## the listener takes the camera's orientation and stands where the camera's centre ray meets the floor (y = 0)
func _follow_camera() -> void:
	if _listener == null or not _listener.is_inside_tree(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var xf := cam.global_transform
	var fwd := -xf.basis.z
	var at := xf.origin
	if absf(fwd.y) > 0.01:
		var k := -xf.origin.y / fwd.y
		if k > 0.0: at = xf.origin + fwd * k
	_listener.global_transform = Transform3D(xf.basis, at)
	if not _listener.is_current(): _listener.make_current()

## where a world point sits for the listener: x < 0 = left (debug / side checks)
func listener_local(pos: Vector3) -> Vector3:
	_follow_camera()
	if _listener == null: return Vector3.ZERO
	return _listener.global_transform.affine_inverse() * pos

## a sound at a world position (enemies, the boss): panned by where it is on screen
func play_at(name: String, pos: Vector3, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	if not sfx.has(name): return
	if _last_play.has(name) and _t - float(_last_play[name]) < RETRIGGER_S: return
	var prio := name in PRIORITY
	var p: AudioStreamPlayer3D = null
	for q in _players3d:
		if not q.playing:
			p = q; break
	if p == null:
		for q in _players3d:   # oldest voice that does not hold a tell / phase bell
			if String(_voice_name.get(q, "")) in PRIORITY: continue
			if p == null or float(_started.get(q, 0.0)) < float(_started.get(p, 0.0)): p = q
		if p == null:
			if prio: play(name, pitch, vol_db)   # every 3D voice is a tell: still heard, unpanned
			else: dropped += 1
			return
		p.stop()
	_last_play[name] = _t
	_follow_camera()
	p.global_position = pos
	p.stream = sfx[name]
	p.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	p.volume_db = vol_db
	_started[p] = _t
	_voice_name[p] = name
	p.play()
	_log_play(name)
	if name in DUCK_ON: _duck()

# ---- Round 6 (spec A3 part 1, SOUND 5): reward moments. Own-work voices door / choose / boon / buy (tools/make_sfx.py).
const DOOR_STAGGER_S := 0.09
const DOOR_PITCH := [1.0, 1.12, 1.26]
const DOOR_DB := -8.0
const CHOOSE_DB := -6.0
const BOON_DB := 0.0
const BOON_DUCK_DB := -4.0
const BOON_DUCK_S := 0.9
const BOON_PITCH := {"rare": 1.06, "epic": 1.12, "heroic": 1.12}
const BUY_DB := -4.0

## one clay-bell chime per lit door, 90 ms apart by index, rising in pitch, from the door itself
func reward_door(index: int, pos: Vector3) -> void:
	var pitch: float = DOOR_PITCH[clampi(index, 0, DOOR_PITCH.size() - 1)]
	var go := func(): play_at("door", pos, pitch, DOOR_DB)
	if index <= 0 or not is_inside_tree(): go.call(); return
	get_tree().create_timer(DOOR_STAGGER_S * index, true, false, true).timeout.connect(go)

## the hero picks a door: low knock + rising tick
func reward_choose() -> void:
	play("choose", 1.0, CHOOSE_DB)

## a boon lands: rising 3-note sting (higher for rare / epic), the music dips 4 dB for 0.9 s under it
func reward_boon(rarity: String = "common") -> void:
	play("boon", float(BOON_PITCH.get(rarity, 1.0)), BOON_DB)
	duck_for(BOON_DUCK_DB, BOON_DUCK_S)

## a purchase went through: two coin clinks
func reward_buy() -> void:
	play("buy", 1.0, BUY_DB)

## hold the music down by db for hold seconds (a longer, deeper duck than the hit duck)
func duck_for(db: float, hold: float) -> void:
	if _duck_fx == null: return
	if _tw_duck: _tw_duck.kill()
	_tw_duck = create_tween().set_ignore_time_scale(true)
	_tw_duck.tween_method(func(d: float): _duck_fx.volume_db = d, _duck_fx.volume_db, db, 0.05)
	_tw_duck.tween_interval(maxf(0.0, hold - 0.30))
	_tw_duck.tween_method(func(d: float): _duck_fx.volume_db = d, db, 0.0, 0.25)

func duck_db() -> float:
	return _duck_fx.volume_db if _duck_fx else 0.0

func busy_voices_3d() -> int:
	var n := 0
	for q in _players3d:
		if q.playing: n += 1
	return n

## names of the sounds playing now on 3D voices (side checks)
func playing_3d() -> Array:
	var out := []
	for q in _players3d:
		if q.playing: out.append(String(_voice_name.get(q, "")))
	return out

func busy_voices() -> int:
	var n := 0
	for q in _players:
		if q.playing: n += 1
	return n

func music(name: String) -> void:
	if cur_music == name: return
	cur_music = name
	var s = null
	if name != "":
		var path := "res://audio/music/%s.ogg" % name
		if not ResourceLoader.exists(path):
			path = "res://audio/music/%s.wav" % name
		if ResourceLoader.exists(path): s = load(path)
	# the playing cue becomes the old one and fades out
	var tmp := _music_old
	_music_old = _music
	_music = tmp
	if _tw_out: _tw_out.kill()
	if _tw_in: _tw_in.kill()
	if _music_old.playing:
		var from_a := db_to_linear(_music_old.volume_db)
		_tw_out = create_tween()
		_tw_out.tween_method(func(a: float): _music_old.volume_db = linear_to_db(max(a, 0.001)), from_a, 0.0, XFADE_S)
		_tw_out.tween_callback(_music_old.stop)
	_music.stop()
	if s == null: return
	if s is AudioStreamOggVorbis: s.loop = true
	_music.stream = s
	_music.volume_db = SILENT_DB
	_music.play()
	_tw_in = create_tween()
	_tw_in.tween_method(func(a: float): _music.volume_db = linear_to_db(max(a, 0.001)), 0.0, 1.0, XFADE_S)

func set_vol(master: float, mus: float, s: float) -> void:
	vol_master = master; vol_music = mus; vol_sfx = s
	_apply_vol()

func _apply_vol() -> void:
	_set_bus("Master", vol_master)
	_set_bus("Music", vol_music)
	_set_bus("SFX", vol_sfx)

func _set_bus(bus: String, lin: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(max(lin, 0.0001)))
