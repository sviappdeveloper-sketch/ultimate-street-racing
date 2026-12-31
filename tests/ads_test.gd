extends Node
## Headless: the ad between races always hands the game back, exactly once.
class Fake extends RefCounted:
	signal closed
	var ready := false
	var shows := 0
	var loads := 0
	func start(_u: String) -> void: pass
	func isReady() -> bool: return ready
	func load() -> void: loads += 1
	func show() -> void: shows += 1
var fails := 0
var n := 0
func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	if not c: fails += 1
func hit() -> void: n += 1
func free_gap() -> void: Ads._last_ms = Time.get_ticks_msec() - Ads.GAP_MS - 1
func _ready() -> void:
	free_gap()
	Ads.between(hit)
	ok(n == 1, "no plugin: goes on at once")
	var f := Fake.new()
	Ads.use(f)
	Ads.between(hit)
	ok(n == 2 and f.shows == 0 and f.loads == 1, "no ad yet: goes on and asks for one")
	f.ready = true
	Ads._last_ms = Time.get_ticks_msec()
	Ads.between(hit)
	ok(n == 3 and f.shows == 0, "within 5 minutes of the last ad: no ad, goes on")
	n = 2
	free_gap()
	Ads.between(hit)
	ok(n == 2 and f.shows == 1 and Ads.showing and AudioServer.is_bus_mute(0), "ad up: game waits, silent")
	Ads.between(hit)
	ok(n == 2 and f.shows == 1, "a second tap does nothing")
	f.closed.emit()
	ok(n == 3 and not Ads.showing and not AudioServer.is_bus_mute(0), "ad closed: goes on with sound")
	f.closed.emit()
	ok(n == 3, "a late second answer is ignored")
	ok(Time.get_ticks_msec() - Ads._last_ms < 1000, "the shown ad starts the 5-minute wait")
	free_gap()
	Ads.between(hit)
	await get_tree().create_timer(5.0).timeout
	ok(n == 4 and not Ads.showing, "no answer: the game frees itself")
	# through the real flow: results -> ad -> next race and menu
	Game.save_enabled = false
	Game.first_run = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await get_tree().process_frame
	m.start_race({"track": "bogaz", "mode": "klasik", "laps": 1, "rivals": 1, "level": 0, "weather": "acik", "tod": "aksam"})
	while m.race == null or m._busy: await get_tree().process_frame
	var first: Node = m.race
	m.race.state = "finished"
	m._on_finished([{"pos": 1, "is_player": true, "name": "A", "time": 60.0}], {"mode": "klasik", "opts": {}})
	var r: Node = null
	for c in m.race.get_children():
		if c is ResultsScreen: r = c
	f.shows = 0
	f.ready = true
	free_gap()
	r.again.emit()
	ok(f.shows == 1 and m.race == first, "again: the ad comes first")
	m.pause()
	ok(not get_tree().paused, "the ad does not open the pause menu")
	f.closed.emit()
	while m.race == first or m.race == null or m._busy: await get_tree().process_frame
	ok(m.race != first, "after the ad the new race starts")
	print("ADS ", "PASS" if fails == 0 else "FAIL", " ", fails)
	get_tree().quit(fails)
