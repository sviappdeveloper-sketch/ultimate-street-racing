extends Node
## First scene: decides between the game and the dedicated server, so the server never loads the visuals.
func _ready() -> void:
	if OS.has_feature("server") or "--server" in OS.get_cmdline_user_args():
		var port := int(OS.get_environment("PORT")) if OS.get_environment("PORT") != "" else 8080
		Engine.max_fps = 60
		var s := GameServer.new()
		add_child(s)
		if s.listen(port, false) != OK:
			printerr("cannot listen on port ", port)
			get_tree().quit(1)
			return
		print("USR server, protocol %d, port %d" % [NetConfig.PROTOCOL, port])
	else:
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
