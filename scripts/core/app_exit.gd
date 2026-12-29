class_name AppExit
extends RefCounted
## Leaving the game. On Android the engine is taken down while its drawing thread may still be busy, which some
## phones report as "the app has stopped". So there the game goes to the background first and then ends at once.

static func leave() -> void:
	Game.save()
	var tree := Engine.get_main_loop() as SceneTree
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		tree.quit()
		return
	var act: Object = Engine.get_singleton("AndroidRuntime").getActivity()
	if act == null:
		tree.quit()
		return
	act.moveTaskToBack(true)
	OS.delay_msec(250)
	OS.kill(OS.get_process_id())
