extends SceneTree
## Validates scripts/core/story_data.gd. Run: godot --headless -s tests/story_check.gd

const MODES := ["klasik", "eleme", "zaman", "drift", "hiz", "kacak"]
const WEATHER := ["acik", "yagmur", "kar", "sis", "firtina"]
const TOD := ["gunduz", "aksam", "gece"]
const MAX_LINE := 110
const EVENT_KEYS := ["id", "title", "track", "mode", "laps", "rivals", "target", "weather", "tod", "traffic", "brief", "before", "after_win", "after_lose", "money", "xp"]
const CHASE_KEYS := ["id", "title", "track", "weather", "tod", "heat", "seconds", "brief", "before", "after_win", "after_lose", "money", "xp"]

var errors: Array[String] = []
var ids := {}
var tracks := {}
var line_count := 0
var event_count := 0
var longest := 0

func _init() -> void:
	for d in TrackDefs.all():
		tracks[d.id] = 0
	_check_cast()
	_check_story()
	_check_chase()
	for e in errors:
		print("FAIL ", e)
	print("chapters %d, events %d, chase %d+%d, cast %d, dialogue lines %d, longest %d" % [StoryData.CHAPTERS.size(),
		event_count,
		StoryData.CHASE.kacak.size(), StoryData.CHASE.polis.size(), StoryData.CAST.size(), line_count, longest])
	print("STORY ", "PASS" if errors.is_empty() else "FAIL (%d)" % errors.size())
	quit(mini(errors.size(), 1))

func _need(ok: bool, what: String) -> void:
	if not ok:
		errors.append(what)

func _id(id: String) -> void:
	_need(not ids.has(id), "duplicate id " + id)
	ids[id] = true

func _lines(list: Array, where: String, low := 1) -> void:
	_need(list.size() >= low and list.size() <= 5, "%s: %d lines" % [where, list.size()])
	for l in list:
		_need(StoryData.CAST.has(l.who), "%s: unknown who %s" % [where, l.who])
		var n: int = String(l.text).length()
		_need(n > 0 and n <= MAX_LINE, "%s: line of %d characters" % [where, n])
		longest = maxi(longest, n)
		line_count += 1

func _common(e: Dictionary, keys: Array) -> void:
	var id: String = e.get("id", "?")
	for k in keys:
		_need(e.has(k), "%s: missing %s" % [id, k])
	if not e.has_all(keys.filter(func(k): return k != "seconds")):
		return
	_id(id)
	_need(tracks.has(e.track), "%s: unknown track %s" % [id, e.track])
	_need(e.weather in WEATHER and e.tod in TOD, id + ": weather or tod")
	_need(e.money >= 800 and e.money <= 30000, id + ": money")
	_need(e.xp >= 100 and e.xp <= 600, id + ": xp")
	_need(String(e.brief).length() <= MAX_LINE, id + ": brief too long")
	for k in ["before", "after_win", "after_lose"]:
		_lines(e[k], "%s %s" % [id, k])

func _check_cast() -> void:
	for who in StoryData.CAST:
		var c: Dictionary = StoryData.CAST[who]
		for k in ["name", "helmet", "suit", "accent", "style"]:
			_need(c.has(k), "cast %s: missing %s" % [who, k])
		_need(c.style >= 0 and c.style <= 5, "cast %s: style" % who)

func _check_story() -> void:
	_need(StoryData.CHAPTERS.size() == 5, "5 chapters")
	var cars := {}
	for car in preload("res://scripts/core/game.gd").CARS:
		cars[car.id] = car
	var used := {}
	var modes := {}
	for i in StoryData.CHAPTERS.size():
		var ch: Dictionary = StoryData.CHAPTERS[i]
		_id(ch.id)
		_lines(ch.intro, ch.id + " intro", 2)
		for k in ["who", "name", "nick", "helmet", "suit", "accent", "style", "car", "text"]:
			_need(ch.boss.has(k), "%s boss: missing %s" % [ch.id, k])
		_need(StoryData.CAST.has(ch.boss.who), ch.id + ": boss not in CAST")
		_need(cars.has(ch.boss.car), ch.id + ": boss car")
		_need(String(ch.boss.text).length() <= MAX_LINE, ch.id + ": boss text too long")
		_need(ch.events.size() == 7, ch.id + ": 7 events")
		for n in ch.events.size():
			var e: Dictionary = ch.events[n]
			_common(e, EVENT_KEYS)
			event_count += 1
			used[e.track] = true
			modes[e.mode] = true
			_need(e.mode in MODES, e.id + ": mode " + e.mode)
			_need(e.laps >= 1 and e.laps <= 3, e.id + ": laps")
			var t: int = e.target
			match e.mode:
				"klasik", "eleme": _need(t >= 1 and t <= e.rivals, e.id + ": place target")
				"zaman":
					var kmh: float = e.laps * TrackData.create(TrackDefs.get_def(e.track)).length / t * 3.6
					_need(kmh > 205.0 and kmh < 255.0, "%s: needs %.0f km/h average" % [e.id, kmh])
				"drift": _need(t >= 8000 and t <= 40000, e.id + ": drift target")
				"hiz": _need(t >= 1000 and t <= 1550, e.id + ": speed target")
				"kacak": _need(t >= 60 and t <= 150, e.id + ": seconds")
			if n == 6:
				_need(e.mode == "klasik" and e.rivals == 1 and e.target == 1, e.id + ": duel")
	_need(ch_car(1) == "golge" and ch_car(4) == "zirve", "boss cars of chapters 2 and 5")
	for t in tracks:
		_need(used.has(t), "track not used: " + t)
	for m in MODES:
		_need(modes.has(m), "mode not used: " + m)

func ch_car(i: int) -> String:
	return StoryData.CHAPTERS[i].boss.car if i < StoryData.CHAPTERS.size() else ""

func _check_chase() -> void:
	for side in ["kacak", "polis"]:
		var list: Array = StoryData.CHASE[side]
		_need(list.size() == 12, side + ": 12 episodes")
		for n in list.size():
			var e: Dictionary = list[n]
			_common(e, CHASE_KEYS)
			_need(e.heat >= 1 and e.heat <= 5, e.id + ": heat")
			_need(e.seconds >= 60 and e.seconds <= 150, e.id + ": seconds")
			if side == "polis":
				_need(e.get("targets", 0) >= 1 and e.get("targets", 0) <= 3, e.id + ": targets")
				var k: Dictionary = StoryData.CHASE.kacak[n]
				_need(e.track == k.track and e.weather == k.weather and e.tod == k.tod, e.id + ": not the same night")
