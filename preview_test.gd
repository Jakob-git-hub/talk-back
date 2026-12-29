extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://preview.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for clip in ["Jab", "Cross", "Hook", "Charged"]:
		var animation: Animation = game.player_anim.get_animation("combat/" + clip)
		assert(animation != null and animation.get_track_count() >= 15)
	assert(game.player_anim.get_animation("combat/Charged").length > game.player_anim.get_animation("combat/Hook").length)
	game._start_punch()
	game._request_punch(false)
	assert(game.punch_queued)
	game.attack_hit = true
	game.player_anim.seek(0.86, true)
	game.player_anim.advance(0.05)
	game._physics_process(0.0)
	assert(game.attack == 2 and not game.punch_queued)
	assert(game.player_anim.current_animation == "combat/Cross")
	game.attack = 0
	game.combo_window = 0.0
	game.dummy.global_position = game.player.global_position + Vector3(0, 0, -1.4)
	game.player_anim.stop()
	game._start_punch()
	game._advance_player_animation(0.10)
	assert(game.hits == 0 and not game.attack_hit)
	game._advance_player_animation(0.10)
	assert(game.hits == 1 and game.attack_hit)
	game._advance_player_animation(0.05)
	assert(game.hits == 1)
	game._reset_dummy()
	game.freeze_until = 0
	game.slow_until = 0
	game.slow_after_hit = false
	Engine.time_scale = 1.0
	game.attack = 0
	game.combo_window = 0.0
	game.dummy.global_position = game.player.global_position + Vector3(0, 0, -1.4)
	game.player_anim.stop()
	game._start_punch()
	assert(game.attack == 1)
	game._advance_player_animation(0.2)
	assert(game.hits == 1)
	game._start_punch()
	assert(game.attack == 2)
	game._advance_player_animation(0.10)
	game._advance_player_animation(0.13)
	assert(game.hits == 2)
	game._start_punch()
	assert(game.attack == 3)
	game._advance_player_animation(0.12)
	game._advance_player_animation(0.21)
	assert(game.knockout)
	game.freeze_until = 0
	game.slow_until = 0
	game.slow_after_hit = false
	Engine.time_scale = 1.0
	await create_timer(0.6).timeout
	assert(absf(game.dummy_model.rotation.z) > 1.0)
	game.dummy_ko_time = 0.1
	await create_timer(1.0).timeout
	assert(not game.knockout and game.hits == 0)
	game._reset_dummy()
	assert(not game.knockout and game.hits == 0)
	assert(game.dummy.position.is_equal_approx(game.dummy_spawn))
	assert(not game.dummy_attacking and not game.dummy_reacting)
	game._start_punch(true)
	assert(game.attack == 4)
	game.dummy.global_position = game.player.global_position + Vector3(0, 0, -1.4)
	game._advance_player_animation(0.25)
	game._advance_player_animation(0.30)
	assert(game.hits == 1 and game.attack_hit)
	game._reset_dummy()
	game.attack = 0
	game.combo_window = 0.0
	game.player_anim.stop()
	game.dummy.global_position = game.player.global_position + Vector3(0, 0, -3.0)
	game._start_punch()
	game._advance_player_animation(0.10)
	game._advance_player_animation(0.10)
	assert(game.hits == 0 and game.attack_hit)
	game.freeze_until = 0
	game.slow_until = 0
	Engine.time_scale = 1.0
	await create_timer(1.2).timeout
	game.queue_free()
	await process_frame
	print("PASS: distinct combo clips, buffered combo, animation contact, charged selection and recovery")
	quit()
