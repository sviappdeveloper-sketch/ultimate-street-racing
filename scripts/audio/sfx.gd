extends Node
## Autoload "Sfx": one-shot pool, music with crossfade, ambience loop, and the Music / Sfx / Engine buses.
## Game sounds, ambience and music pause with the tree; UI sounds also play while paused.
## settings.engine drives the Engine bus on its own (it does not pass through Sfx).

const DIR := "res://assets/audio/"
const NAMES: Array[String] = ["click", "count", "go", "shift", "nitro_start", "hit_small", "hit_big",
	"land", "win", "lose", "lap", "blowoff", "crackle", "backfire", "nitro_perfect", "nitro_storm", "nitro_miss",
	"bottle", "trick", "wreck", "knock", "eliminated", "join", "chat", "horn", "emp", "shield", "spike",
	"cash", "unlock", "star", "radio", "thunder", "siren_a", "siren_b", "heli_far", "wind_storm"]
const UI_NAMES: Array[String] = ["click", "win", "lose", "join", "chat", "cash", "unlock", "star"]
const ENGINE_NAMES: Array[String] = ["blowoff", "crackle", "backfire"]
const MAX_VARIANTS := 4
## reverb on the Engine bus: [wet, room size, damping, pre-delay ms]
const SPACES := {"open": [0.0, 0.3, 0.6, 20.0], "city": [0.07, 0.4, 0.55, 35.0], "tunnel": [0.34, 0.72, 0.35, 28.0]}
const AMBIENCE_GAIN := 0.6
const POOL_SIZE := 10
const UI_POOL_SIZE := 3
const FADE_TIME := 1.2
const MUSIC_GAIN := {"race": 0.65, "race2": 0.65, "chase": 0.75, "menu": 1.0, "story": 0.65, "free": 0.6}
## Asking for "race" or "race2" takes the next of these tracks, so races do not sound alike.
const RACE_TRACKS: Array[String] = ["race", "race2", "race3", "race4"]
const DUCK_GAIN := 0.62

var _streams := {}                      # name -> Array of variants
var _last_pick := {}
var _reverb: AudioEffectReverb
var _reverb_bus := -1
var _reverb_slot := -1
var _space := "open"
var _thunder_t := 20.0
var _pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _next := 0
var _ui_next := 0
var _music: Array[AudioStreamPlayer] = []
var _mix: Array[float] = [0.0, 0.0]     # crossfade position of each music player, 0..1
var _base: Array[float] = [1.0, 1.0]
var _active := -1
var _current := ""
var _rotation := randi()
var _duck := 1.0
var _ducking := false
var _amb: AudioStreamPlayer
var _amb_name := ""
var _amb_mix := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus("Music")
	_make_bus("Sfx")
	_make_bus("Engine")
	_add_limiter()
	_add_reverb()
	for n in NAMES:
		var list := variants(n)
		if not list.is_empty():
			_streams[n] = list
	for i in POOL_SIZE:
		_pool.append(_player("Sfx", Node.PROCESS_MODE_PAUSABLE))
	for i in UI_POOL_SIZE:
		_ui_pool.append(_player("Sfx", Node.PROCESS_MODE_ALWAYS))
	for i in 2:
		_music.append(_player("Music", Node.PROCESS_MODE_PAUSABLE))
	_amb = _player("Sfx", Node.PROCESS_MODE_PAUSABLE)
	Game.settings_changed.connect(_apply_volumes)
	_apply_volumes()

func _player(bus: String, mode: ProcessMode) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.process_mode = mode
	add_child(p)
	return p

func _make_bus(bus: String) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, "Master")

func _add_limiter() -> void:
	# engine, music and crashes together can pass full scale
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)

## All recorded takes of a sound: <name>.ogg, or <name>_1.ogg, <name>_2.ogg ...
func variants(name: String) -> Array:
	var out := []
	if ResourceLoader.exists(DIR + name + ".ogg"):
		out.append(load(DIR + name + ".ogg"))
		return out
	for i in range(1, MAX_VARIANTS + 1):
		var path := DIR + "%s_%d.ogg" % [name, i]
		if ResourceLoader.exists(path):
			out.append(load(path))
	return out

func _add_reverb() -> void:
	_reverb_bus = AudioServer.get_bus_index("Engine")
	for i in AudioServer.get_bus_effect_count(_reverb_bus):
		if AudioServer.get_bus_effect(_reverb_bus, i) is AudioEffectReverb:
			_reverb_slot = i
			_reverb = AudioServer.get_bus_effect(_reverb_bus, i)
	if _reverb == null:
		_reverb = AudioEffectReverb.new()
		_reverb.dry = 1.0
		_reverb.wet = 0.0
		_reverb.spread = 0.8
		_reverb.hipass = 0.12
		AudioServer.add_bus_effect(_reverb_bus, _reverb)
		_reverb_slot = AudioServer.get_bus_effect_count(_reverb_bus) - 1
	AudioServer.set_bus_effect_enabled(_reverb_bus, _reverb_slot, false)

## Acoustic surroundings of the engines: "tunnel", "city" or "open". CarAudio sets it from the track zone.
func space(name: String) -> void:
	if not SPACES.has(name) or name == _space:
		return
	_space = name
	if name != "open":
		var v: Array = SPACES[name]
		_reverb.room_size = v[1]
		_reverb.damping = v[2]
		_reverb.predelay_msec = v[3]
		AudioServer.set_bus_effect_enabled(_reverb_bus, _reverb_slot, true)

func _apply_volumes() -> void:
	_set_bus("Music", float(Game.settings.music))
	_set_bus("Sfx", float(Game.settings.sfx))
	_set_bus("Engine", float(Game.settings.get("engine", 0.9)))

func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(clampf(v, 0.001, 1.0)))

## volume is linear (1 = as mastered).
func play(name: String, volume := 1.0, pitch := 1.0) -> void:
	var list: Array = _streams.get(name, [])
	if list.is_empty():
		push_warning("Sfx: unknown sound '%s'" % name)
		return
	var take := randi() % list.size()
	if list.size() > 1 and take == _last_pick.get(name, -1):
		take = (take + 1) % list.size()
	_last_pick[name] = take
	var s: AudioStream = list[take]
	var ui := UI_NAMES.has(name)
	var pool := _ui_pool if ui else _pool
	var start := _ui_next if ui else _next
	var pick := start
	for k in pool.size():
		var j := (start + k) % pool.size()
		if not pool[j].playing:
			pick = j
			break
	if ui:
		_ui_next = (pick + 1) % pool.size()
	else:
		_next = (pick + 1) % pool.size()
	var p := pool[pick]
	p.stream = s
	p.bus = "Engine" if ENGINE_NAMES.has(name) else "Sfx"
	p.volume_db = linear_to_db(maxf(volume, 0.0001))
	p.pitch_scale = maxf(pitch, 0.05)
	p.play()

## "menu", "race", "race2", "chase", "story", "free" or "" (fade out). Asking for the current track changes nothing.
func music(name: String) -> void:
	if name == _current:
		return
	_current = name
	if name == "":
		_active = -1
		return
	var track := name
	if name == "race" or name == "race2":
		_rotation += 1
		track = RACE_TRACKS[_rotation % RACE_TRACKS.size()]
	var stream: AudioStreamOggVorbis = load(DIR + "music_" + track + ".ogg")
	if stream == null:
		push_warning("Sfx: unknown music '%s'" % name)
		_current = ""
		_active = -1
		return
	stream.loop = true
	_active = 1 if _active == 0 else 0
	_mix[_active] = 0.0
	_base[_active] = MUSIC_GAIN.get(name, 0.6)
	var p := _music[_active]
	p.stream = stream
	p.volume_db = -80.0
	p.play()

## Background loop: "rain", "wind", "storm", "city", "sea" or "" (fade out). Rain brings distant thunder. Survives across races until changed.
func ambience(name: String) -> void:
	if name == _amb_name:
		return
	_amb_name = name
	if name == "":
		return
	var path := DIR + name + ".ogg"
	if not ResourceLoader.exists(path):
		push_warning("Sfx: unknown ambience '%s'" % name)
		_amb_name = ""
		return
	var s: AudioStreamOggVorbis = load(path).duplicate()
	s.loop = true
	_amb.stream = s
	_amb.volume_db = -80.0
	_amb_mix = 0.0
	_amb.play()

## Lower the music a little (CarAudio does this while nitro burns).
func set_duck(on: bool) -> void:
	_ducking = on

func _process(dt: float) -> void:
	_duck = move_toward(_duck, DUCK_GAIN if _ducking else 1.0, dt * (2.5 if _ducking else 0.9))
	var paused := get_tree().paused
	var wet: float = SPACES[_space][0]
	if _reverb.wet != wet:
		_reverb.wet = move_toward(_reverb.wet, wet, dt * 0.9)
		if _reverb.wet <= 0.0:
			AudioServer.set_bus_effect_enabled(_reverb_bus, _reverb_slot, false)    # no CPU in the open
	if _amb_name == "rain" and not paused:
		_thunder_t -= dt
		if _thunder_t <= 0.0:
			_thunder_t = randf_range(22.0, 50.0)
			play("thunder", randf_range(0.25, 0.55), randf_range(0.85, 1.1))
	if _amb.playing and not paused:
		_amb_mix = move_toward(_amb_mix, 0.0 if _amb_name == "" else 1.0, dt / FADE_TIME)
		if _amb_mix <= 0.0 and _amb_name == "":
			_amb.stop()
		else:
			_amb.volume_db = linear_to_db(maxf(_amb_mix * AMBIENCE_GAIN, 0.0001))
	for i in 2:
		var p := _music[i]
		if not p.playing:
			continue
		if not paused:
			_mix[i] = move_toward(_mix[i], 1.0 if i == _active else 0.0, dt / FADE_TIME)
		if _mix[i] <= 0.0 and i != _active:
			p.stop()
			continue
		# equal power crossfade
		p.volume_db = linear_to_db(maxf(sin(_mix[i] * PI * 0.5) * _base[i] * _duck, 0.0001))

func _exit_tree() -> void:
	for p in _pool + _ui_pool + _music + [_amb]:
		p.stop()
