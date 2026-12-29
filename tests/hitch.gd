extends Node
## Longest single frames from the start of the app to the first race.
var worst := []
var last := 0
var tag := "boot"
func _process(_dt: float) -> void:
	var n := Time.get_ticks_msec()
	if last > 0 and n - last > 150: worst.append([tag, n - last])
	last = n
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.first_run = false
	Game.save_enabled = false
	var t0 := Time.get_ticks_msec()
	var m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await get_tree().process_frame
	print("menu after ", Time.get_ticks_msec() - t0)
	for i in 5: await get_tree().process_frame
	tag = "race"
	for id in ["sehir_taksim", "halic", "oto_kir"]:
		t0 = Time.get_ticks_msec()
		m.start_race({"mode": "klasik", "track": id, "laps": 1, "rivals": 3, "level": 1, "weather": "acik", "tod": "gunduz", "knock": true, "skills": true, "traffic": true})
		while m.race == null or m._busy: await get_tree().process_frame
		print(id, " ready after ", Time.get_ticks_msec() - t0)
		for i in 10: await get_tree().process_frame
		m.open_menu()
	print("frames over 150 ms: ", worst)
	get_tree().quit()
