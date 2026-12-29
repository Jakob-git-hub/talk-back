extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	for npc in game.pedestrians:
		npc.set_physics_process(false)
		npc.global_position = Vector3(20, 0, 20)
	var target: CharacterBody3D = game.pedestrians[5]
	var combat: Node = game.player.combat
	for move in range(1, 5):
		target.global_position = game.player.global_position + Vector3(0, 0, -1.4)
		target.hp = 3
		target.knocked_out = false
		combat.attack = 0
		combat.combo = move - 1
		combat.combo_window = 1.0 if move in [2, 3] else 0.0
		combat.start(move == 4)
		for tick in 50:
			if combat.impact_done:
				break
			combat.step(0.02)
		assert(combat.impact_done and target.hp == 2, "Move %d did not connect" % move)
		Engine.time_scale = 1.0
		combat.freeze_until = 0
		combat.slow_until = 0
		combat.slow_after = false
	game.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	print("PASS: jab, cross, hook and charged contact")
	quit()
