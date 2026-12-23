extends Node
## Headless smoke test of the CarVisual API, including calls made before the node is in the tree.
func _ready() -> void:
	var cars: Array[CarVisual] = []
	for player in [true, false]:
		var c := CarVisual.new()
		c.set_headlights(true)
		c.setup(Color.RED, player)
		add_child(c)
		c.set_paint(Color.BLACK)
		cars.append(c)
	var sim := CarSim.new()
	var inp := CarInput.new()
	sim.nitro_on = true
	sim.drifting = true
	sim.vel = Vector3(0, 0, -50)
	for i in 700:  # long enough to wrap both skid ring buffers
		for c in cars:
			c.position.z -= 0.8
			sim.ev_hit = 4.0 if i % 100 == 0 else 0.0
			sim.ev_land = 5.0 if i % 130 == 0 else 0.0
			c.sync(sim, inp, 1.0 / 60.0)
	for c in cars:
		c.set_showroom(true)
		c.sync(sim, inp, 1.0 / 60.0)
		c.set_showroom(false)
		c.set_headlights(false)
	print("car api ok")
	get_tree().quit()
