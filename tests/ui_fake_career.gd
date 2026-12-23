extends Node
## Stand-in for the Career autoload with the documented API and made-up story data.

const HELMETS := [Color(0.85, 0.1, 0.1), Color(0.95, 0.65, 0.05), Color(0.2, 0.2, 0.26), Color(0.1, 0.6, 0.35), Color(0.9, 0.92, 0.96)]

var stars := {}          # id -> 1..3
var chapter_list: Array = []
var series := {"kacak": [], "polis": []}
var asked: Array = []

func _init() -> void:
	var places := ["İstanbul", "Akdeniz", "Dubai", "Tokyo", "Alpler"]
	var titles := ["Sahil Yolu", "Dağ Virajları", "Çöl Işıkları", "Neon Gece", "Zirve"]
	var names := ["Barış Kılıç", "Tolga Demir", "Gökhan Aslan", "Emre Şahin", "Yıldırım Usta"]
	var nicks := ["Şimşek", "Çakal", "Gölge", "Buz", "Efsane"]
	var tracks := TrackDefs.all()
	var modes := ["klasik", "drift", "eleme", "zaman", "hiz", "klasik", "klasik"]
	var names_e := ["İlk Kıvılcım", "Yan Yan Gidelim", "Sona Kalma", "Saate Karşı", "Flaşlar Patlasın", "Son Prova", "Büyük Düello"]
	for c in 5:
		var events := []
		for k in 7:
			var mode: String = modes[k]
			events.append({"id": "c%d_%d" % [c + 1, k + 1], "title": names_e[k], "track": tracks[(c * 4 + k) % tracks.size()].id, "mode": mode,
				"laps": 2, "rivals": 1 if k == 6 else (0 if mode in ["drift", "zaman", "hiz"] else 3),
				"target": {"drift": 12000, "hiz": 900, "zaman": 165.0}.get(mode, 0), "weather": "acik", "tod": "aksam", "traffic": k % 3 == 1,
				"brief": "Sahilde herkes seni konuşuyor. Göster kendini, ilk sırayı kimseye bırakma.",
				"before": [{"who": "Usta", "text": "Kaskını tak evlat, bu gece yol ıslak değil ama rakipler sert."}, {"who": "Sen", "text": "Merak etme Usta. Bu yolu ezbere biliyorum."}],
				"after_win": [{"who": "Usta", "text": "İşte bu! Direksiyonun hakkını verdin."}],
				"after_lose": [{"who": "Usta", "text": "Olur böyle. Lastikler soğumadan tekrar dene."}], "money": 2500 + k * 400, "xp": 120 + k * 20})
		chapter_list.append({"id": "c%d" % (c + 1), "title": titles[c], "place": places[c],
			"intro": [{"who": names[c], "text": "Yeni çocuk sen misin? Bu yollarda önce adını duyurman gerekir."}],
			"boss": {"name": names[c], "nick": nicks[c], "helmet": HELMETS[c], "suit": HELMETS[c].darkened(0.6), "accent": Color.WHITE, "style": c, "car": "golge",
				"text": "On yıldır bu sahilde kimse onu geçemedi. Virajda freni en son o basar."}, "events": events})
	var night := ["İlk Siren", "Köprü Nöbeti", "Liman Kapanı", "Tünelde Gölge", "Çöl Takibi", "Yağmurlu İz", "Barikat Gecesi", "Dağ Yolu", "Neon Labirent", "Kızıl Kanyon", "Pist Sonu", "Son Gece"]
	for side in ["kacak", "polis"]:
		for i in 12:
			var e := {"id": "%s/%d" % [side, i + 1], "title": night[i], "track": tracks[(i * 2) % tracks.size()].id, "weather": "yagmur" if i % 4 == 2 else "acik",
				"tod": "gece", "heat": 1 + i * 4 / 11, "brief": "Telsiz susmuyor. Şehrin her köşesinde mavi kırmızı ışık var; bir açık bul ve kaybol." if side == "kacak" else "Gece vardiyası senin. Kaçaklar limana iniyor, köprüye varmadan durdur.",
				"before": [{"who": "Telsiz", "text": "Tüm ekipler, şüpheli araç sahil yolunda."}], "after_win": [{"who": "Telsiz", "text": "Operasyon tamam."}], "after_lose": [], "money": 3000 + i * 500, "xp": 150 + i * 25}
			if side == "kacak":
				e["seconds"] = 120 + i * 5
			else:
				e["targets"] = 1 + i / 4
				e["seconds"] = 150
			series[side].append(e)

func _open_event(c: int, k: int) -> bool:
	if c > 0 and int(stars.get("c%d_7" % c, 0)) == 0:
		return false
	return k == 0 or int(stars.get("c%d_%d" % [c + 1, k], 0)) > 0

func event(id: String) -> Dictionary:
	for c in chapter_list.size():
		var events: Array = chapter_list[c].events
		for k in events.size():
			if events[k].id == id:
				var e: Dictionary = events[k].duplicate()
				e.merge({"chapter": c, "open": _open_event(c, k), "stars": int(stars.get(id, 0))}, true)
				return e
	return {}

func chapters() -> Array:
	var out := []
	for c in chapter_list.size():
		var ch: Dictionary = chapter_list[c].duplicate()
		ch["open"] = _open_event(c, 0)
		var n := 0
		for e in ch.events:
			n += int(stars.get(e.id, 0))
		ch["stars"] = n
		out.append(ch)
	return out

func chase_series(side: String) -> Array:
	var out := []
	for i in series[side].size():
		var e: Dictionary = series[side][i].duplicate()
		e["stars"] = int(stars.get(e.id, 0))
		e["open"] = i == 0 or int(stars.get(series[side][i - 1].id, 0)) > 0
		out.append(e)
	return out

func _find(id: String) -> Dictionary:
	var e := event(id)
	if not e.is_empty():
		return e
	for side in series:
		for x in chase_series(side):
			if x.id == id:
				return x
	return {}

func can_play(id: String) -> bool:
	return bool(_find(id).get("open", false))

func opts_for(id: String) -> Dictionary:
	asked.append(id)
	var e := _find(id)
	var o := Game.RACE_DEFAULTS.duplicate()
	for k in ["track", "mode", "laps", "rivals", "weather", "tod", "traffic"]:
		if e.has(k):
			o[k] = e[k]
	if id.begins_with("kacak") or id.begins_with("polis"):
		o["mode"] = id.get_slice("/", 0)
		o["chase"] = id
	else:
		o["event"] = id
	return o

func lines(id: String, when: String) -> Array:
	return _find(id).get(when, [])

## Put it on the tree as /root/Career, moving a real one aside.
static func install(tree: SceneTree) -> Node:
	var real := tree.root.get_node_or_null("Career")
	if real:
		real.name = "CareerAside"
	var fake: Node = load("res://tests/ui_fake_career.gd").new()
	fake.name = "Career"
	tree.root.add_child.call_deferred(fake)
	return fake
