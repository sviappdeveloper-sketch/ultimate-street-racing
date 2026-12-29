extends Node
## Autoload "Game": persistent settings, garage choice and scene switching.

signal settings_changed

const SAVE := "user://save.cfg"
const VERSION := "1.1.0"

## body = assets/cars/<body>.glb. price 0 = owned from the start; boss = won from that chapter's boss instead of bought.
## engine = sound set of CarAudio (v10, v8f, v8m, i6t, i4, f1v6, f1v8).
const CARS := [
	{"id": "poyraz", "name": "Nyro RS", "class": "C", "body": "poyraz", "engine": "i4", "price": 0, "top_kmh": 268.0, "accel": 12.6, "grip": 7.4, "handling": 1.06, "nitro": 0.95, "text": "Küçük, çevik, sokak çocuğu."},
	{"id": "yagiz", "name": "Bruiser 71", "class": "C", "body": "yagiz", "engine": "v8m", "price": 9000, "top_kmh": 280.0, "accel": 13.8, "grip": 6.6, "handling": 0.95, "nitro": 1.0, "text": "Yüksek gövde, kaba kuvvet."},
	{"id": "doruk", "name": "Tundrik Evo", "class": "C", "body": "doruk", "engine": "f4", "price": 16000, "top_kmh": 276.0, "accel": 14.0, "grip": 8.4, "handling": 1.05, "nitro": 0.98, "text": "Ralli kökenli, her yolda evinde."},
	{"id": "kivilcim", "name": "Sable S", "class": "B", "body": "kivilcim", "engine": "i6t", "price": 28000, "top_kmh": 292.0, "accel": 14.4, "grip": 7.9, "handling": 1.05, "nitro": 1.05, "text": "Kama gibi gövde, sivri direksiyon."},
	{"id": "karayel", "name": "Baronet V8", "class": "B", "body": "karayel", "engine": "v8f", "price": 42000, "top_kmh": 304.0, "accel": 14.6, "grip": 7.4, "handling": 0.99, "nitro": 1.08, "text": "Uzun yolun beyefendisi."},
	{"id": "falkon", "name": "Falkora GT", "class": "B", "body": "falkon", "engine": "v10", "price": 60000, "top_kmh": 312.0, "accel": 15.0, "grip": 7.5, "handling": 1.0, "nitro": 1.0, "text": "Ortadan motorlu efsane."},
	{"id": "golge", "name": "Nocturne N", "class": "A", "body": "golge", "engine": "i6t", "price": 0, "boss": 2, "top_kmh": 318.0, "accel": 15.8, "grip": 7.8, "handling": 1.02, "nitro": 1.1, "text": "Gölge'den kazanıldı."},
	{"id": "atmaca", "name": "Strix R", "class": "A", "body": "atmaca", "engine": "f1v6", "price": 120000, "top_kmh": 324.0, "accel": 16.2, "grip": 8.6, "handling": 1.08, "nitro": 1.05, "text": "Pist için doğdu, plaka sonradan takıldı."},
	{"id": "yildirim", "name": "Voltaris X", "class": "S", "body": "yildirim", "engine": "v10", "price": 210000, "top_kmh": 338.0, "accel": 17.2, "grip": 8.2, "handling": 1.03, "nitro": 1.2, "text": "Göz açıp kapayana kadar."},
	{"id": "zirve", "name": "Zenith One", "class": "S", "body": "zirve", "engine": "f1v8", "price": 0, "boss": 5, "top_kmh": 350.0, "accel": 18.0, "grip": 8.8, "handling": 1.06, "nitro": 1.25, "text": "Efsane'nin arabası."},
]
## The police car (chase series). Same physics, tougher body.
const COP_CAR := {"id": "devriye", "name": "Interceptor", "class": "P", "body": "devriye", "engine": "v8m", "top_kmh": 318.0, "accel": 16.0, "grip": 7.9, "handling": 1.03, "nitro": 1.05}
## top speed, acceleration, grip and handling, nitro, braking, cornering, boost, body strength
const UPGRADES := ["motor", "sanziman", "lastik", "nitro", "fren", "suspansiyon", "turbo", "govde"]
const UPGRADE_NAMES := {"motor": "Motor", "sanziman": "Şanzıman", "lastik": "Lastik", "nitro": "Nitro", "fren": "Fren", "suspansiyon": "Süspansiyon", "turbo": "Turbo", "govde": "Gövde"}
const UPGRADE_MAX := 10
const ADMIN_MONEY := 999999999   # the developer's test mode: money never runs out
const RIVALS := [
	{"name": "Kaan", "color": Color(0.85, 0.08, 0.06), "skill": 0.985},
	{"name": "Baran", "color": Color(0.95, 0.62, 0.05), "skill": 0.955},
	{"name": "Mert", "color": Color(0.80, 0.84, 0.88), "skill": 0.925},
]
## Special skills, one per driver and race. cd = seconds between uses.
const ABILITIES := {
	"sok": {"name": "Şok Dalgası", "cd": 16.0, "text": "Önündeki en yakın aracın nitrosunu ve gücünü 2,5 sn keser."},
	"kalkan": {"name": "Kalkan", "cd": 20.0, "text": "5 sn boyunca devrilmez, şok ve çivi işlemez."},
	"turbo": {"name": "Acil Turbo", "cd": 22.0, "text": "Nitroyu doldurur ve Fırtına'yı başlatır."},
	"civi": {"name": "Çivi Şeridi", "cd": 15.0, "text": "Arkana şerit bırakır, basan araç yavaşlar."},
}
const PAINTS := [
	Color(0.02, 0.30, 1.0), Color(0.75, 0.02, 0.03), Color(0.95, 0.45, 0.02), Color(0.90, 0.75, 0.05),
	Color(0.03, 0.45, 0.22), Color(0.02, 0.55, 0.62), Color(0.35, 0.05, 0.60), Color(0.85, 0.87, 0.90),
	Color(0.25, 0.27, 0.30), Color(0.015, 0.015, 0.02),
]

const LEVELS := ["Kolay", "Orta", "Zor"]
const LEVEL_SKILL := [0.90, 1.0, 1.035]      # multiplies the rivals' own skill
const LEVEL_PERFECT := [0.05, 0.35, 0.75]    # chance of a perfect nitro

# control: "easy" | "tilt" | "wheel" | "buttons"
const DEFAULTS := {
	"control": "buttons", "tilt_sens": 1.0, "steer_sens": 1.0, "auto_gas": false,
	"steer_assist": 1, "brake_assist": false, "lefty": false, "btn_scale": 1.0, "hud_alpha": 1.0,
	"unit": "kmh", "camera": 0, "shake": true, "names": true,
	"quality": 1, "auto_res": true, "fps": 60,
	"music": 0.6, "sfx": 0.9, "engine": 0.9, "vibrate": true, "player": "Oyuncu",
}
# mode: klasik | eleme | zaman | drift | hiz | serbest | kacak | polis; level 0..2;
# weather: acik | yagmur | kar | sis | firtina; tod: gunduz | aksam | gece
const RACE_DEFAULTS := {"track": "bogaz", "traffic": false, "skills": true, "mode": "klasik", "laps": 2, "rivals": 3, "level": 1, "weather": "acik", "tod": "aksam", "knock": true}

var settings := DEFAULTS.duplicate()
var race_opts := RACE_DEFAULTS.duplicate()
var paint := 0
var best := {}          # track id -> best total race time (seconds)
var best_lap := {}
var stats := {"races": 0, "wins": 0, "takedowns": 0, "tricks": 0, "drift": 0, "distance": 0.0, "escapes": 0, "arrests": 0}
var money := 3000
var xp := 0
var car_id := "poyraz"
var owned := {"poyraz": {"up": {}, "paint": 0, "rim": 0, "stripe": 0, "wing": 0}}   # car id -> state
var ability := "turbo"
var story := {}          # event id -> stars 1..3
var chase := {}          # "kacak/3" or "polis/3" -> stars
var seen := {}           # dialogues and tips already shown
var first_run := true
var save_enabled := true  # tests switch it off

func _ready() -> void:
	load_save()

func paint_color() -> Color:
	return PAINTS[clampi(paint, 0, PAINTS.size() - 1)]

func set_setting(k: String, v: Variant) -> void:
	settings[k] = v
	save()
	settings_changed.emit()

func reset_settings() -> void:
	var keep: String = settings.player
	settings = DEFAULTS.duplicate()
	settings.player = keep
	save()
	settings_changed.emit()

func set_race_opt(k: String, v: Variant) -> void:
	race_opts[k] = v
	save()

## Records are kept per track, mode, lap count and weather.
func record_key(track_id: String, o: Dictionary) -> String:
	return "%s/%s/%d/%s" % [track_id, o.mode, o.laps, o.weather]

## Store builds (export preset feature "magaza") have no test mode at all.
func is_admin() -> bool:
	return bool(seen.get("admin", false)) and not OS.has_feature("magaza")

## The YÖNETİCİ button in the settings of trial builds turns the developer's test mode on or off.
func set_admin(on: bool) -> void:
	if OS.has_feature("magaza"):
		return
	seen["admin"] = on
	if on:
		money = ADMIN_MONEY
	elif money >= ADMIN_MONEY / 2:
		money = 3000
	save()

func save() -> void:
	if is_admin():
		money = ADMIN_MONEY
	if not save_enabled:
		return
	var c := ConfigFile.new()
	for k in settings:
		c.set_value("settings", k, settings[k])
	for k in race_opts:
		c.set_value("race", k, race_opts[k])
	c.set_value("garage", "paint", paint)
	for k in ["money", "xp", "car_id", "owned", "ability", "story", "chase", "seen"]:
		c.set_value("career", k, get(k))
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
	for k in race_opts.keys():
		race_opts[k] = c.get_value("race", k, race_opts[k])
	paint = c.get_value("garage", "paint", 0)
	for k in ["money", "xp", "car_id", "owned", "ability", "story", "chase", "seen"]:
		set(k, c.get_value("career", k, get(k)))
	best = c.get_value("stats", "best", {})
	best_lap = c.get_value("stats", "best_lap", {})
	stats.merge(c.get_value("stats", "stats", {}), true)

func vibrate(ms: int) -> void:
	if settings.vibrate:
		Input.vibrate_handheld(ms)

# ---------------------------------------------------------------- garage and progress

func car_def(id: String) -> Dictionary:
	if id == "devriye":
		return COP_CAR
	for c in CARS:
		if c.id == id:
			return c
	return CARS[0]

## Final physics numbers of a car with its upgrades. up: {"motor": 0..5, ...}
func car_stats(id: String, up: Dictionary = {}) -> Dictionary:
	var d := car_def(id).duplicate()
	var lv := func(k: String) -> int: return clampi(int(up.get(k, 0)), 0, UPGRADE_MAX)
	d.top_kmh += 2.7 * lv.call("motor") + 1.2 * lv.call("turbo")
	d.accel += 0.23 * lv.call("sanziman") + 0.15 * lv.call("turbo")
	d.grip += 0.10 * lv.call("lastik") + 0.04 * lv.call("suspansiyon")
	d.handling += 0.007 * lv.call("lastik") + 0.006 * lv.call("suspansiyon")
	d.nitro += 0.03 * lv.call("nitro")
	d["brake"] = 1.0 + 0.06 * lv.call("fren")
	d["armor"] = 0.04 * lv.call("govde")
	return d

func my_stats() -> Dictionary:
	return car_stats(car_id, owned[car_id].up)

## One number for menus and matchmaking, about 250..700.
func power(st: Dictionary) -> int:
	return int((st.top_kmh - 200.0) * 1.7 + st.accel * 14.0 + st.grip * 8.0 + (st.handling - 0.9) * 200.0 + st.nitro * 40.0)

func upgrade_price(id: String, kind: String) -> int:
	var lv: int = int(owned.get(id, {}).get("up", {}).get(kind, 0))
	if lv >= UPGRADE_MAX:
		return -1
	var base := {"C": 900, "B": 2200, "A": 5000, "S": 9000, "P": 0}[car_def(id).class] as int
	return int(base * 0.5 * (lv + 1))

func buy_upgrade(id: String, kind: String) -> bool:
	var p := upgrade_price(id, kind)
	if p < 0 or p > money or not owned.has(id):
		return false
	money -= p
	owned[id].up[kind] = int(owned[id].up.get(kind, 0)) + 1
	save()
	return true

func give_car(id: String) -> void:
	if not owned.has(id):
		owned[id] = {"up": {}, "paint": randi() % PAINTS.size(), "rim": 0, "stripe": 0, "wing": 0}

func buy_car(id: String) -> bool:
	var d := car_def(id)
	if owned.has(id) or d.has("boss") or d.price > money:
		return false
	money -= d.price
	give_car(id)
	select_car(id)
	return true

func select_car(id: String) -> void:
	if owned.has(id):
		car_id = id
		paint = owned[id].paint
		save()

func set_paint(i: int) -> void:
	paint = i
	owned[car_id].paint = i
	save()

## Driver level from experience: 1, 2 at 500, 3 at 1200, ...
func level() -> int:
	return 1 + int((-300.0 + sqrt(90000.0 + 800.0 * xp)) / 400.0)

## Appearance of the player's car for CarVisual.setup_car and for online rooms.
func my_look(id := "") -> Dictionary:
	id = id if id != "" else car_id
	var o: Dictionary = owned.get(id, {})
	return {"body": car_def(id).body, "paint": PAINTS[int(o.get("paint", 0))], "rim": int(o.get("rim", 0)), "stripe": int(o.get("stripe", 0)),
		"wing": int(o.get("wing", 0)), "helmet": Color(0.02, 0.30, 1.0), "police": id == "devriye"}
