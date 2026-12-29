extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	game.player.set_physics_process(false)
	for npc in game.pedestrians:
		npc.set_physics_process(false)
		npc.global_position = Vector3(25, 0, 25)
	var witness: CharacterBody3D = game.pedestrians[5]
	game.police.report(witness, 1)
	game.police.report(witness, 2)
	var baton: CharacterBody3D = game.police.officers[0]
	var taser: CharacterBody3D = game.police.officers[1]
	baton.set_physics_process(false)
	taser.set_physics_process(false)
	baton.global_position = game.player.global_position + Vector3(0, 0, -1.5)
	taser.global_position = game.player.global_position + Vector3(4, 0, 0)
	await physics_frame
	await physics_frame
	baton._resolve_attack(game.player)
	assert(game.player.health == 92)
	taser._resolve_attack(game.player)
	assert(game.player.health == 87 and game.player.stun_timer > 0.0)
	game.player.stun_timer = 0.0
	game.player.dodge_timer = 0.3
	taser._resolve_attack(game.player)
	assert(game.player.health == 87 and game.player.stun_timer == 0.0)
	game.player.dodge_timer = 0.0
	game.player.blocking = true
	taser._resolve_attack(game.player)
	assert(game.player.health == 86 and game.player.stun_timer == 0.0)
	game.player.blocking = false
	taser.global_position = game.player.global_position + Vector3(9, 0, 0)
	await physics_frame
	taser._resolve_attack(game.player)
	assert(game.player.health == 86)
	taser.global_position = game.player.global_position + Vector3(4, 0, 0)
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(0.5, 3.0, 3.0)
	wall_collision.shape = wall_shape
	wall.add_child(wall_collision)
	game.add_child(wall)
	wall.global_position = game.player.global_position + Vector3(2, 1, 0)
	await physics_frame
	await physics_frame
	taser._resolve_attack(game.player)
	assert(game.player.health == 86)
	baton.global_position = game.player.global_position + Vector3(15, 0, 0)
	taser.global_position = game.player.global_position + Vector3(1.4, 0, 0)
	wall.global_position = game.player.global_position + Vector3(0.7, 1, 0)
	await physics_frame
	await physics_frame
	game.police._process(3.1)
	assert(not game.player.arrested, "Officers must not arrest through a wall")
	wall.queue_free()
	await physics_frame
	await physics_frame
	game.player.stun_timer = 1.0
	game.police._process(3.1)
	assert(game.player.arrested, "An unobstructed nearby officer should be able to arrest")
	game.player.take_hit(30, baton.global_position)
	assert(game.player.health == 86)
	game.police._finish_arrest()
	assert(not game.player.arrested and game.player.stun_timer == 0.0 and game.player.health == 100)
	game.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	print("PASS: baton, taser, dodge, block, range, line of sight and arrest recovery")
	quit()
