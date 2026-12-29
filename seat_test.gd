extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	await process_frame
	var seat: Node3D = get_nodes_in_group("seats")[0]
	var npc: CharacterBody3D = seat.occupants[0]
	assert(npc.state == npc.State.SIT and seat.available_slot() == 1)
	game.player.global_position = seat.global_position + Vector3(0, 0, 1.5)
	game.player._toggle_seat()
	assert(game.player.sitting_seat == seat and seat.neighbor(npc) == game.player)
	npc.patience = 1.0
	npc.courage = 1.0
	npc._update_seated(3.0)
	assert(npc.sitting_stage >= 3)
	npc._update_seated(8.0)
	assert(npc.fighting and npc.sitting_seat == null)
	game.player._stand_up()
	assert(game.player.sitting_seat == null and seat.available_slot() >= 0)
	game.queue_free()
	await process_frame
	print("PASS: shared seat, staged reaction, fight and exit")
	quit()
