extends Node
## Autoload "Sfx": one-shot pool, music with crossfade, and the Music / Sfx buses.
## Game sounds and music pause with the tree; click, win and lose also play while paused.

const DIR := "res://assets/audio/"
const NAMES: Array[String] = ["click", "count", "go", "shift", "nitro_start", "hit_small", "hit_big",
	"land", "win", "lose", "lap", "blowoff", "crackle"]
const UI_NAMES: Array[String] = ["click", "win", "lose"]
const POOL_SIZE := 10
const UI_POOL_SIZE := 3
const FADE_TIME := 1.2
const MUSIC_GAIN := {"race": 0.55, "menu": 0.7}
const DUCK_GAIN := 0.62

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _next := 0
var _ui_next := 0
var _music: Array[AudioStreamPlayer] = []
var _mix: Array[float] = [0.0, 0.0]     # crossfade position of each music player, 0..1
var _base: Array[float] = [1.0, 1.0]
var _active := -1
var _current := ""
var _duck := 1.0
var _ducking := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus("Music")
	_make_bus("Sfx")
	_add_limiter()
	for n in NAMES:
		var s: AudioStream = load(DIR + n + ".wav")
		if s != null:
			_streams[n] = s
	for i in POOL_SIZE:
		_pool.append(_player("Sfx", Node.PROCESS_MODE_PAUSABLE))
	for i in UI_POOL_SIZE:
		_ui_pool.append(_player("Sfx", Node.PROCESS_MODE_ALWAYS))
	for i in 2:
		_music.append(_player("Music", Node.PROCESS_MODE_PAUSABLE))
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

func _apply_volumes() -> void:
	_set_bus("Music", float(Game.settings.music))
	_set_bus("Sfx", float(Game.settings.sfx))

func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(clampf(v, 0.001, 1.0)))

## volume is linear (1 = as mastered).
func play(name: String, volume := 1.0, pitch := 1.0) -> void:
	var s: AudioStream = _streams.get(name)
	if s == null:
		push_warning("Sfx: unknown sound '%s'" % name)
		return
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
	p.volume_db = linear_to_db(maxf(volume, 0.0001))
	p.pitch_scale = maxf(pitch, 0.05)
	p.play()

## "menu", "race" or "" (fade out). Asking for the current track changes nothing.
func music(name: String) -> void:
	if name == _current:
		return
	_current = name
	if name == "":
		_active = -1
		return
	var stream: AudioStreamOggVorbis = load(DIR + "music_" + name + ".ogg")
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

## Lower the music a little (CarAudio does this while nitro burns).
func set_duck(on: bool) -> void:
	_ducking = on

func _process(dt: float) -> void:
	_duck = move_toward(_duck, DUCK_GAIN if _ducking else 1.0, dt * (2.5 if _ducking else 0.9))
	var paused := get_tree().paused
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
	for p in _pool + _ui_pool + _music:
		p.stop()
