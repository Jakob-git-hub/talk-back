extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	await create_timer(3.0).timeout
	var start := Time.get_ticks_msec()
	var last_sample := start
	var minimum := 10000
	var samples := 0
	var total := 0
	var max_crowd := 0
	while Time.get_ticks_msec() - start < 10000:
		await process_frame
		max_crowd = maxi(max_crowd, game.pedestrians.size())
		var elapsed := Time.get_ticks_msec() - start
		Input.action_release("ui_up")
		_key(KEY_W, elapsed >= 3500 and elapsed < 7000)
		_key(KEY_D, elapsed >= 7000)
		if Time.get_ticks_msec() - last_sample >= 1000:
			last_sample = Time.get_ticks_msec()
			var fps := Engine.get_frames_per_second()
			minimum = mini(minimum, fps)
			total += fps
			samples += 1
	_key(KEY_W, false)
	_key(KEY_D, false)
	print("PERFORMANCE gpu=%s viewport=%s crowd_max=%d samples=%d mean_fps=%.1f min_fps=%d" % [RenderingServer.get_video_adapter_name(), root.size, max_crowd, samples, float(total) / maxf(samples, 1), minimum])
	game.queue_free()
	await process_frame
	quit()


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
