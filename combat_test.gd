extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var player: CharacterBody3D = game.player
	var npc: CharacterBody3D = game.pedestrians[0]
	npc.global_position = player.global_position + Vector3(0, 0, -1.4)
	var combat: Node = player.combat
	for name in ["Jab", "Cross", "Hook", "Charged"]:
		assert(player.character_animation.has_animation("combat/" + name))
	combat.start(false)
	combat.step(0.1)
	assert(not combat.impact_done and npc.hp == 3)
	combat.step(0.1)
	assert(combat.impact_done and npc.hp == 2 and npc.fighting and npc.has_been_hit)
	assert(Engine.time_scale == 0.0)
	combat.step(0.05)
	assert(npc.hp == 2)
	Engine.time_scale = 1.0
	combat.freeze_until = 0
	combat.request(false)
	assert(combat.queued)
	player.character_animation.seek(0.86, true)
	combat.step(0.05)
	assert(combat.attack == 2 and not combat.queued)
	game.queue_free()
	await process_frame
	assert(Engine.time_scale == 1.0)
	await create_timer(0.5).timeout
	print("PASS: main-game punch contact, retaliation, hit stop and buffered combo")
	quit()
