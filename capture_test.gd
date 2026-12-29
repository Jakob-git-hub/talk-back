extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Expected a scene path and screenshot path, optionally followed by a capture mode")
		quit(1)
		return
	var scene: PackedScene = load(args[0])
	if scene == null:
		push_error("Could not load scene: " + args[0])
		quit(1)
		return
	var game: Node = scene.instantiate()
	root.add_child(game)
	var combat_capture := args.size() >= 3 and args[2].begins_with("combat-")
	if args.size() >= 3:
		match args[2]:
			"face":
				game.player.pivot.rotation.y = PI
			"shopfront":
				game.player.global_position = Vector3(0, 0.1, -22)
				game.player.pivot.global_position = game.player.global_position + Vector3(0, 1.65, 0)
				game.player.pivot.rotation.y = PI
			"run":
				_key(KEY_W, true)
				_key(KEY_SHIFT, true)
			"knockout":
				var npc: Node3D = game.pedestrians[0]
				npc.global_position = game.player.global_position + Vector3(0, 0, -1.6)
				npc.punched()
				npc.punched()
				npc.punched()
			"sit":
				var seat: Node3D = game.get_tree().get_nodes_in_group("seats")[0]
				game.player.global_position = seat.global_position + Vector3(0, 0, 1.5)
				game.player._toggle_seat()
			"menu":
				game.hud.open_menu(true)
			"police":
				var witness: CharacterBody3D = game.pedestrians[5]
				for id in range(1, 6):
					game.police.report(witness, id)
			"police-close":
				game.city.set_process(false)
				for npc in game.pedestrians:
					npc.set_physics_process(false)
					npc.global_position = Vector3(25, 0.1, 25)
				var witness: CharacterBody3D = game.pedestrians[5]
				game.police.report(witness, 1)
				game.police.report(witness, 2)
				for i in 2:
					var officer: CharacterBody3D = game.police.officers[i]
					officer.set_physics_process(false)
					officer.global_position = game.player.global_position + Vector3(-1.4 + i * 2.8, 0, -3.2)
					officer.visual.rotation.y = 0.0
					officer.weapon.visible = true
	if combat_capture:
		game.player.global_position = game.dummy.global_position + Vector3(0, 0, 1.4)
		await create_timer(1.0).timeout
		game.combo_window = 1.0
		game.combo = {"combat-jab": 0, "combat-cross": 1, "combat-hook": 2, "combat-charged": 0}[args[2]]
		game._start_punch(args[2] == "combat-charged")
		while not game.attack_hit and game.attack != 0:
			await process_frame
		if game.hits != 1:
			push_error("Combat screenshot did not register a hit")
			quit(1)
			return
	else:
		await create_timer(0.65 if args.size() >= 3 and args[2] == "run" else 2.0).timeout
		if args.size() >= 3 and args[2] == "police-close":
			game.police.officers[1]._taser_beam(game.player)
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(args[1])
	if error != OK:
		push_error("Could not save screenshot: %s" % error)
		quit(1)
		return
	print("Saved screenshot: " + args[1])
	quit()


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
