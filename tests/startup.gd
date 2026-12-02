extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var result = change_scene_to_file("res://Main.tscn")
	if result != OK:
		push_error("Startup scene failed: %s" % result)
		quit(1)
		return
	await scene_changed
	for i in range(10):
		await process_frame
	var audio = current_scene.get("sound")
	audio.shutdown()
	await create_timer(0.25).timeout
	quit()
