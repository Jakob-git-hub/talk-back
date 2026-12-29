extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	await physics_frame
	var witness: CharacterBody3D = game.pedestrians[5]
	var victim: CharacterBody3D = game.pedestrians[6]
	witness.global_position = game.player.global_position + Vector3(1, 0, -2)
	victim.global_position = game.player.global_position + Vector3(0, 0, -2)
	witness.courage = 0.7
	game.incident_id = 1
	witness.witness_fight(victim)
	assert(witness.call_timer > 0.0 and game.police.heat == 0)
	witness.defused()
	assert(witness.call_timer == 0.0 and game.police.heat == 0)
	game.incident_id = 2
	witness.witness_fight(victim)
	witness._physics_process(4.1)
	assert(game.police.heat == 1 and game.police.officers.size() == 1)
	game.police.talk(game.police.officers[0])
	assert(game.police.heat == 0)
	for id in range(3, 8):
		game.police.report(witness, id)
	assert(game.police.heat == 5 and game.police.officers.size() == 4)
	assert(is_instance_valid(game.police.helicopter))
	for person in game.pedestrians:
		person.set_physics_process(false)
		person.global_position = Vector3(25, 0.1, 25)
	await physics_frame
	await physics_frame
	assert(game.police._helicopter_sees_player(), "Helicopter should see an exposed player")
	var roof := StaticBody3D.new()
	var roof_shape := BoxShape3D.new()
	roof_shape.size = Vector3(4, 0.5, 4)
	var roof_collider := CollisionShape3D.new()
	roof_collider.shape = roof_shape
	roof.add_child(roof_collider)
	game.add_child(roof)
	roof.global_position = game.player.global_position + Vector3.UP * 10
	await physics_frame
	await physics_frame
	assert(not game.police._helicopter_sees_player(), "A roof should block helicopter vision")
	await process_frame
	game.police.arrest()
	assert(game.player.arrested)
	game.police._finish_arrest()
	assert(game.police.heat == 0 and game.police.fine_total == 500)
	await process_frame
	game.queue_free()
	await process_frame
	print("PASS: witness cancellation, police warning, escalation and arrest")
	quit()
