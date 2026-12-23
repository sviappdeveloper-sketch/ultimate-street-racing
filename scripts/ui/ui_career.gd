class_name UiCareer
extends RefCounted
## The screens' view of progress. Uses the Career autoload when it is there and otherwise
## reads StoryData directly, so the menus work before the game rules are wired in.

static func node() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null("Career") if t else null

static func chapters() -> Array:
	var c := node()
	if c:
		return c.chapters()
	var out := []
	for i in StoryData.CHAPTERS.size():
		var ch: Dictionary = (StoryData.CHAPTERS[i] as Dictionary).duplicate()
		ch["open"] = i == 0
		ch["stars"] = 0
		out.append(ch)
	return out

static func event(id: String) -> Dictionary:
	var c := node()
	if c:
		return c.event(id)
	for i in StoryData.CHAPTERS.size():
		var evs: Array = StoryData.CHAPTERS[i].events
		for k in evs.size():
			if evs[k].id == id:
				var e: Dictionary = (evs[k] as Dictionary).duplicate()
				e.merge({"chapter": i, "stars": int(Game.story.get(id, 0))}, true)
				e["open"] = i == 0 and (k == 0 or int(Game.story.get(evs[k - 1].id, 0)) > 0)
				return e
	return {}

static func chase_series(side: String) -> Array:
	var c := node()
	if c:
		return c.chase_series(side)
	var out := []
	var list: Array = StoryData.CHASE.get(side, [])
	for i in list.size():
		var e: Dictionary = (list[i] as Dictionary).duplicate()
		e["stars"] = int(Game.chase.get(e.id, 0))
		e["open"] = i == 0 or int(Game.chase.get(list[i - 1].id, 0)) > 0
		out.append(e)
	return out

static func episode(id: String) -> Dictionary:
	for side in ["kacak", "polis"]:
		for e in chase_series(side):
			if str(e.id) == id:
				return e
	return {}

static func can_play(id: String) -> bool:
	var c := node()
	if c:
		return c.can_play(id)
	var e := event(id)
	if e.is_empty():
		e = episode(id)
	return bool(e.get("open", false))

static func opts_for(id: String) -> Dictionary:
	var c := node()
	if c:
		return c.opts_for(id)
	var o := Game.RACE_DEFAULTS.duplicate()
	var e := event(id)
	var key := "event"
	if e.is_empty():
		e = episode(id)
		key = "chase"
		o["mode"] = "polis" if chase_series("polis").any(func(x: Dictionary) -> bool: return str(x.id) == id) else "kacak"
	for k in ["track", "mode", "laps", "rivals", "weather", "tod", "traffic"]:
		if e.has(k):
			o[k] = e[k]
	o[key] = id
	return o

static func lines(id: String, when: String) -> Array:
	var c := node()
	if c:
		return c.lines(id, when)
	var e := event(id)
	if e.is_empty():
		e = episode(id)
	return e.get(when, [])

## The event or episode after `id`, or "" when it was the last one.
static func next_id(id: String) -> String:
	var all := []
	for ch in chapters():
		for e in ch.get("events", []):
			all.append(str(e.id))
	var i := all.find(id)
	if i >= 0:
		return all[i + 1] if i + 1 < all.size() else ""
	for side in ["kacak", "polis"]:
		var ids := chase_series(side).map(func(e: Dictionary) -> String: return str(e.id))
		var k := ids.find(id)
		if k >= 0:
			return ids[k + 1] if k + 1 < ids.size() else ""
	return ""

## Look of a speaker: {name, helmet, suit, accent, style}.
static func cast(who: String) -> Dictionary:
	var d: Dictionary = StoryData.CAST.get(who, {})
	if d.is_empty():
		for ch in chapters():
			var b: Dictionary = ch.get("boss", {})
			if b.get("name", "") == who or b.get("nick", "") == who:
				d = b
	var h := float(absi(who.hash()) % 100) / 100.0
	return {"name": str(d.get("name", who)), "helmet": d.get("helmet", Color.from_hsv(h, 0.55, 0.8)),
		"suit": d.get("suit", Color(0.16, 0.18, 0.26)), "accent": d.get("accent", UiTheme.ACCENT), "style": int(d.get("style", 0))}

static func mode_name(m: String) -> String:
	return {"klasik": "Klasik", "eleme": "Eleme", "zaman": "Zamana Karşı", "drift": "Drift", "hiz": "Hız Kamerası",
		"serbest": "Serbest Sürüş", "kacak": "Kaçak", "polis": "Polis"}.get(m, m)

static func conditions(weather: String, tod: String) -> String:
	return "%s, %s" % [{"acik": "Açık", "yagmur": "Yağmurlu", "kar": "Karlı", "sis": "Sisli", "firtina": "Fırtınalı"}.get(weather, weather),
		{"gunduz": "gündüz", "aksam": "akşam", "gece": "gece"}.get(tod, tod)]
