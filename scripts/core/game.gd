extends Node
## Autoload "Game": persistent settings, garage choice and scene switching.

signal settings_changed

const SAVE := "user://save.cfg"
const VERSION := "0.1.0"

const CARS := [
	{"id": "falkon", "name": "Falkon GT", "top_kmh": 312.0, "accel": 15.0, "grip": 7.5, "handling": 1.0, "nitro": 1.0},
]
const RIVALS := [
	{"name": "Kaan", "color": Color(0.85, 0.08, 0.06), "skill": 0.985},
	{"name": "Derya", "color": Color(0.95, 0.62, 0.05), "skill": 0.955},
	{"name": "Mert", "color": Color(0.80, 0.84, 0.88), "skill": 0.925},
]
const PAINTS := [
	Color(0.02, 0.20, 0.75), Color(0.75, 0.02, 0.03), Color(0.95, 0.45, 0.02), Color(0.90, 0.75, 0.05),
	Color(0.03, 0.45, 0.22), Color(0.02, 0.55, 0.62), Color(0.35, 0.05, 0.60), Color(0.85, 0.87, 0.90),
	Color(0.25, 0.27, 0.30), Color(0.015, 0.015, 0.02),
]

# control: "tilt" | "wheel" | "buttons"
var settings := {
	"control": "buttons", "tilt_sens": 1.0, "auto_gas": false, "quality": 1,
	"music": 0.6, "sfx": 0.9, "vibrate": true, "player": "Oyuncu",
}
var paint := 0
var best := {}          # track id -> best total race time (seconds)
var best_lap := {}
var stats := {"races": 0, "wins": 0}
var first_run := true

func _ready() -> void:
	load_save()

func paint_color() -> Color:
	return PAINTS[clampi(paint, 0, PAINTS.size() - 1)]

func set_setting(k: String, v: Variant) -> void:
	settings[k] = v
	save()
	settings_changed.emit()

func save() -> void:
	var c := ConfigFile.new()
	for k in settings:
		c.set_value("settings", k, settings[k])
	c.set_value("garage", "paint", paint)
	c.set_value("stats", "best", best)
	c.set_value("stats", "best_lap", best_lap)
	c.set_value("stats", "stats", stats)
	c.save(SAVE)

func load_save() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE) != OK:
		return
	first_run = false
	for k in settings.keys():
		settings[k] = c.get_value("settings", k, settings[k])
	paint = c.get_value("garage", "paint", 0)
	best = c.get_value("stats", "best", {})
	best_lap = c.get_value("stats", "best_lap", {})
	stats = c.get_value("stats", "stats", stats)

func vibrate(ms: int) -> void:
	if settings.vibrate:
		Input.vibrate_handheld(ms)
