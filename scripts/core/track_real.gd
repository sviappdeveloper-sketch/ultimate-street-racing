class_name TrackReal
extends RefCounted
## Daylight motorways with the realistic look (scripts/real/real_world.gd). Points are made here from a few waves.

const HW := 9.2
const LANE_LAT := [-0.70, -0.295, 0.109, 0.513]      # lane centres as fractions of the half width

static var _all: Array = []

static func all() -> Array:
	if _all.is_empty():
		_all = [
			_def("oto_sehir", "Çevre Yolu E-80", "İstanbul", "gercek_sehir", _loop(640.0, 400.0, 3, 46.0, 0.6, 16.0, 5.0),
				[["Ümraniye", 0.0, 0.34], ["Ataşehir", 0.34, 0.68], ["Çamlıca", 0.68, 1.0]]),
			_def("oto_orman", "Orman Otoyolu", "Bolu", "gercek_orman", _loop(690.0, 430.0, 5, 40.0, 2.1, 40.0, 13.0),
				[["Bolu Dağı", 0.0, 0.5], ["Abant", 0.5, 1.0]]),
			_def("oto_kir", "Kır Otoyolu", "Ege", "gercek_kir", _loop(760.0, 420.0, 4, 44.0, 4.0, 26.0, 9.0),
				[["Selçuk", 0.0, 0.5], ["Aydın Ovası", 0.5, 1.0]]),
		]
	return _all

static func _loop(rx: float, rz: float, waves: int, amp: float, phase: float, y0: float, hill: float) -> Array:
	var out := []
	for i in 44:
		var a := TAU * i / 44.0
		var k := 1.0 + amp / rx * sin(a * waves + phase) * 0.8 + 0.05 * sin(a * 2.0 + phase * 2.0)
		out.append([cos(a) * rx * k, y0 + hill * (sin(a * 2.0 + phase) * 0.6 + sin(a * 3.0 + 1.0) * 0.4), -sin(a) * rz * k, HW])
	return out

static func _def(id: String, title: String, place: String, theme: String, points: Array, districts: Array) -> Dictionary:
	var b := []
	for i in 12:
		b.append([0.05 + i * 0.078, [-6.4, -2.7, 1.0, 4.7][(i * 3) % 4]])
	return {"id": id, "title": title, "place": place, "theme": theme, "laps": 1, "weather": "acik", "tod": "gunduz", "real": true,
		"zones": [["highway", 0.0, 1.0]], "districts": districts, "ramps": [], "bottles": b, "points": points}
