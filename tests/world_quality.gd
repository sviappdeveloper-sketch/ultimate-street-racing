extends Node
## Quality honours Game.settings.auto_res and .fps live: godot --headless --path . res://tests/world_quality.tscn

func _ready() -> void:
	var keep: Dictionary = Game.settings.duplicate()
	for c: Array in [[30, true], [60, false], [0, true]]:
		Game.settings.fps = c[0]
		Game.settings.auto_res = c[1]
		Game.settings_changed.emit()
		Quality.adaptive = true
		var before := get_viewport().scaling_3d_scale
		for i in 40:          # 6 s of 20 fps frames
			Quality._process(0.05)
		print("fps ", c[0], " auto_res ", c[1], " -> max_fps ", Engine.max_fps, ", scale ", before, " -> ", get_viewport().scaling_3d_scale)
		assert(Engine.max_fps == c[0])
		assert((get_viewport().scaling_3d_scale < before) == c[1])
	Game.settings.merge(keep, true)
	Game.settings_changed.emit()
	get_tree().quit()
