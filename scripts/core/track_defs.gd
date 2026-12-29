class_name TrackDefs
## Track definitions: control points are [x, y, z, half_width] in metres.
## Zones are [name, from, to] as fractions of the lap.

const BOGAZ := {
	"id": "bogaz",
	"title": "Boğaz Gecesi",
	"place": "İstanbul", "theme": "bogaz", "weather": "acik", "tod": "aksam",
	"laps": 2,
	"points": [
		[0, 3, 0, 9], [0, 3, -160, 9], [0, 3, -330, 9], [45, 4, -470, 8.5],
		[170, 6, -520, 8.5], [270, 10, -610, 8.5], [390, 15, -590, 8], [450, 22, -470, 8],
		[425, 28, -330, 8.5], [420, 30, -170, 8.5], [420, 30, 0, 8.5], [420, 28, 160, 8.5],
		[455, 22, 290, 8], [570, 16, 330, 8], [650, 11, 420, 8], [625, 8, 540, 8.5],
		[520, 6, 610, 8.5], [410, 5, 570, 8.5], [310, 4, 610, 8.5], [200, 4, 640, 8.5],
		[120, 4, 550, 8.5], [130, 4, 430, 8.5], [70, 4, 320, 8.5], [10, 3, 200, 9],
	],
	# [lap fraction, lateral, width, length, height, roll direction]
	"ramps": [[0.045, 3.6, 4.2, 13.0, 1.25, 0], [0.375, -3.4, 4.2, 14.0, 1.5, -1], [0.432, 3.4, 4.2, 14.0, 1.5, 1]],
	# [lap fraction, lateral]
	"bottles": [[0.085, 3.6], [0.135, -3.0], [0.185, 2.0], [0.270, -2.5], [0.335, 3.2], [0.402, -3.4], [0.459, 3.4],
		[0.545, 0.0], [0.625, -2.8], [0.665, 2.8], [0.745, -2.0], [0.800, 2.5], [0.860, -2.5], [0.925, 0.0], [0.975, -3.4]],
	"zones": [["city", 0.0, 0.24], ["bridge", 0.31, 0.50], ["hill", 0.50, 0.60], ["tunnel", 0.60, 0.70], ["coast", 0.70, 0.97], ["city", 0.97, 1.0]],
}

static func all() -> Array:
	return TrackReal.all() + [BOGAZ] + TrackLayouts.ALL + TrackCity.ALL

## The big Istanbul map of the chase series and free ride; not offered as a race track.
static func get_def(id: String) -> Dictionary:
	if id == "istanbul":
		return TrackIstanbul.DEF
	for d in all():
		if d.id == id:
			return d
	return BOGAZ
