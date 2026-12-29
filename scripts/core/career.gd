extends Node
## Autoload "Career": EFSANE MODU and KOVALAMACA progress, difficulty curve and rewards.

const EVENTS_TOTAL := 35.0
## Strength of the story rivals at the start and at the end of the game. The player keeps up by upgrading.
const FIRST := {"top_kmh": 262.0, "accel": 12.2, "grip": 7.3, "handling": 1.0, "nitro": 0.95}
const LAST := {"top_kmh": 352.0, "accel": 18.0, "grip": 8.7, "handling": 1.06, "nitro": 1.2}
const PLACE_MONEY := [1600, 900, 500, 250]

var _index := {}      # id -> [chapter index, event index, running number]

func _ready() -> void:
	var n := 0
	for c in StoryData.CHAPTERS.size():
		for e in StoryData.CHAPTERS[c].events.size():
			_index[StoryData.CHAPTERS[c].events[e].id] = [c, e, n]
			n += 1

func chapters() -> Array:
	var out := []
	for c in StoryData.CHAPTERS.size():
		var d: Dictionary = StoryData.CHAPTERS[c].duplicate(true)
		var st := 0
		for e in d.events:
			e["stars"] = int(Game.story.get(e.id, 0))
			e["open"] = can_play(e.id)
			e["power"] = Game.power(rival_stats(e.id))
			st += e.stars
		d["stars"] = st
		d["open"] = d.events[0].open
		out.append(d)
	return out

func event(id: String) -> Dictionary:
	if _index.has(id):
		var at: Array = _index[id]
		var d: Dictionary = StoryData.CHAPTERS[at[0]].events[at[1]].duplicate(true)
		d["chapter"] = at[0]
		d["boss"] = at[1] == StoryData.CHAPTERS[at[0]].events.size() - 1
		d["open"] = can_play(id)
		d["stars"] = int(Game.story.get(id, 0))
		d["target"] = Balance.TARGETS.get(id, d.get("target", 1))
		return d
	for side in ["kacak", "polis"]:
		for k in StoryData.CHASE[side].size():
			if StoryData.CHASE[side][k].id == id:
				var d: Dictionary = StoryData.CHASE[side][k].duplicate(true)
				d["side"] = side
				d["number"] = k
				d["mode"] = side
				d["open"] = can_play(id)
				d["stars"] = int(Game.chase.get(id, 0))
				return d
	return {}

func chase_series(side: String) -> Array:
	var out := []
	for e in StoryData.CHASE.get(side, []):
		out.append(event(e.id))
	return out

func can_play(id: String) -> bool:
	if _index.has(id):
		var n: int = _index[id][2]
		if n == 0:
			return true
		for k in _index:
			if _index[k][2] == n - 1:
				return int(Game.story.get(k, 0)) > 0
		return false
	for side in ["kacak", "polis"]:
		var list: Array = StoryData.CHASE[side]
		for k in list.size():
			if list[k].id == id:
				return k == 0 or int(Game.chase.get(list[k - 1].id, 0)) > 0
	return false

func is_open(id: String) -> bool:
	return can_play(id)

## The event after this one, "" at the end.
func next_of(id: String) -> String:
	if _index.has(id):
		for k in _index:
			if _index[k][2] == _index[id][2] + 1:
				return k
		return ""
	for side in ["kacak", "polis"]:
		var list: Array = StoryData.CHASE[side]
		for k in list.size() - 1:
			if list[k].id == id:
				return list[k + 1].id
	return ""

func lines(id: String, when: String) -> Array:
	return event(id).get(when, [])

func _curve(id: String) -> float:
	if _index.has(id):
		return _index[id][2] / (EVENTS_TOTAL - 1.0)
	var e := event(id)
	return float(e.get("number", 0)) / 11.0

func rival_stats(id: String) -> Dictionary:
	var u := _curve(id)
	var d := {}
	for k in FIRST:
		d[k] = lerpf(FIRST[k], LAST[k], u)
	return d

func opts_for(id: String) -> Dictionary:
	var e := event(id)
	var o := Game.RACE_DEFAULTS.duplicate()
	for k in ["track", "mode", "laps", "rivals", "weather", "tod", "traffic", "target", "heat", "seconds", "targets"]:
		if e.has(k):
			o[k] = e[k]
	if e.has("side"):
		o["chase"] = id
		o["track"] = "istanbul"     # every chase night runs on the big Istanbul map
		o["traffic"] = true
		o["laps"] = 5
		if e.side == "kacak":
			# the fugitive's nights run in the open city
			o["city"] = true
			o["goal"] = str(e.get("goal", "kac"))
			o["goal_n"] = int(e.get("goal_n", 0))
	else:
		o["event"] = id
	if o.mode in ["kacak", "polis"]:
		if not e.has("seconds"):
			o["seconds"] = e.get("target", 90)
		if not e.has("heat"):
			o["heat"] = 1 + int(e.get("chapter", 0))
		o["traffic"] = true
	o["title"] = e.get("title", "")
	o["skills"] = true
	return o

## What a fugitive's night in the open city asks for, in words.
func kacak_goal_text(goal: String, n: int) -> String:
	match goal:
		"paket":
			return "Paketi al, polisin arasından teslim et" if n < 2 else "Paketi al, %d adrese teslim et" % n
		"yaris":
			return "Polis peşindeyken varışa ilk sen ulaş"
		"odul":
			return "%s kelle ödülüyle kaç" % UiTheme.num(float(n))
		"patlat":
			return "%d polis patlat ve kaç" % n if n > 1 else "Bir polis patlat ve kaç"
	return "Polisi atlat ve kaç"

## Skill of the story rivals: careful at first, merciless at the end.
func rival_skill(id: String) -> float:
	return lerpf(0.90, 1.04, _curve(id))

## Pays out a finished race. r: {place, time, score, margin, verdict, hp, left (0..1 of the time), escaped}
func finish(o: Dictionary, r: Dictionary) -> Dictionary:
	var id: String = o.get("event", o.get("chase", ""))
	var out := {"stars": 0, "money": 0, "xp": 0, "unlocked": [], "won": false, "level_before": Game.level(), "next": ""}
	if id == "":
		_quick(o, r, out)
	else:
		var e := event(id)
		out.stars = _stars(e, r)
		out.won = out.stars > 0
		var store: Dictionary = Game.chase if e.has("side") else Game.story
		var had := int(store.get(id, 0))
		if out.won:
			if had == 0:
				out.money = int(e.money)
				out.xp = int(e.xp)
			else:
				out.money = int(e.money * 0.3)
				out.xp = int(e.xp * 0.3)
			out.money += int(e.money * 0.15 * maxi(0, out.stars - maxi(had, 1)))
			store[id] = maxi(had, out.stars)
			if had == 0 and e.get("boss", false):
				for c in Game.CARS:
					if int(c.get("boss", -1)) == int(e.chapter) + 1:
						Game.give_car(c.id)
						out.unlocked.append(c.id)
			if had == 0:
				out.next = next_of(id)
		else:
			out.money = int(e.money * 0.1)
			out.xp = int(e.xp * 0.15)
	Game.money += out.money
	Game.xp += out.xp
	out["level"] = Game.level()
	Game.save()
	return out

func _stars(e: Dictionary, r: Dictionary) -> int:
	var t := float(e.get("target", 1))
	match e.mode:
		"klasik", "eleme":
			if int(r.place) > int(t):
				return 0
			if int(t) == 1:
				if e.mode == "eleme":
					return 3
				return 3 if r.get("margin", 0.0) > 2.0 else (2 if r.get("margin", 0.0) > 0.7 else 1)
			return clampi(int(t) - int(r.place) + 1 + (1 if int(r.place) == 1 else 0), 1, 3)
		"zaman":
			if r.time < 0.0 or r.time > t:
				return 0
			return 3 if r.time < t * 0.93 else (2 if r.time < t * 0.965 else 1)
		"drift":
			return 0 if r.score < t else (3 if r.score >= t * 1.6 else (2 if r.score >= t * 1.25 else 1))
		"hiz":
			return 0 if r.score < t else (3 if r.score >= t * 1.12 else (2 if r.score >= t * 1.06 else 1))
		"kacak":
			if r.get("verdict", "") != "kactin":
				return 0
			return 1 + int(r.hp > 0.5) + int(r.get("escaped", false))
		"polis":
			if r.get("verdict", "") != "tamam":
				return 0
			return 1 + int(r.get("left", 0.0) > 0.25) + int(r.hp > 0.5)
	return 0

func _quick(o: Dictionary, r: Dictionary, out: Dictionary) -> void:
	var k: float = (0.7 + 0.3 * int(o.level)) * (0.5 + 0.25 * int(o.laps)) * (1.0 + Game.level() * 0.02)
	match o.mode:
		"klasik", "eleme":
			out.won = int(r.place) == 1
			out.money = int(PLACE_MONEY[clampi(int(r.place) - 1, 0, 3)] * k * (0.4 + 0.2 * int(o.rivals)))
			out.xp = int(out.money * 0.11)
		"zaman":
			out.won = r.time >= 0.0
			out.money = int(500 * k)
			out.xp = 60
		"drift", "hiz":
			out.won = true
			out.money = int(r.score * (0.03 if o.mode == "drift" else 0.6))
			out.xp = int(out.money * 0.12)
		"serbest":
			out.money = int(r.score)
			out.xp = int(r.score * 0.1)
		"kacak", "polis":
			out.won = r.get("verdict", "") in ["kactin", "tamam"]
			out.money = int((1800 if out.won else 300) * (0.8 + 0.2 * int(o.get("heat", 1)))) + int(float(r.get("score", 0.0)) * 0.3)
			out.xp = int(out.money * 0.1)
