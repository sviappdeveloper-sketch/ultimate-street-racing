extends Node
## Drives the open city on autopilot. Headless: checks it stays on the roads.
## With a window: saves screenshots to /tmp/city_*.png.
var ride: CityRide
var t := 0.0
var shots := 0
var off_road := 0
var samples := 0
var max_out := 0.0

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	var o := {"mode": "serbest", "car": "karayel", "tod": OS.get_environment("TOD") if OS.get_environment("TOD") != "" else "gece"}
	ride.setup(o)
	ride.autopilot = true
	print("RIDE start at ", ride.player.pos, " district ", ride.district, " world ", ride.world.build_ms, "ms")

func _process(dt: float) -> void:
	t += dt
	var p := ride.player
	var q := ride.map.locate(p.pos.x, p.pos.y, p.pos.z, 6.0)
	samples += 1
	if q[0] < 0:
		off_road += 1
	else:
		max_out = maxf(max_out, float(q[2]) - ride.map.drive_hw(q[0]))
	var headless := DisplayServer.get_name() == "headless"
	if headless and int(t * 2.0) != int((t - dt) * 2.0):
		print("  t=%.1f pos=%s v=%.1f edge=%d target=%s node=%d" % [t, p.pos.snapped(Vector3.ONE * 0.1), p.vel.length(), p.edge, ride._ap_target.snapped(Vector3.ONE), ride._ap_node])
	if not headless and t > 2.0 + shots * 3.0 and shots < 5:
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/city_%d.png" % shots)
		shots += 1
	if t > (60.0 if headless else 17.5):
		print("RIDE done odo=%.0fm off_road=%d/%d max_out=%.2f district=%s fps=%d" % [p.odo, off_road, samples, max_out, ride.district, Engine.get_frames_per_second()])
		get_tree().quit()
