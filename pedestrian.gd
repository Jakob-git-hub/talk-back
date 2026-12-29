extends CharacterBody3D

const HumanVisual = preload("res://human_visual.gd")
const TUNING = preload("res://npc_tuning.tres")
const RagdollProxy = preload("res://ragdoll_proxy.gd")
const NAMES := ["Riley", "Casey", "Avery", "Jordan", "Morgan", "Taylor", "Quinn", "Parker", "Rowan", "Jamie", "Alex", "Cameron", "Reese", "Skyler", "Devon", "Robin", "Hayden", "Blair", "Drew", "Elliot"]

enum State { IDLE, WALK, SIT, CHAT, NOTICE, ANNOYED, CONFRONT, SHOVE, FIGHT, KNOCKED_OUT, GET_UP, FETCH_FRIENDS, CALL_POLICE, RETURN_ROUTINE }

var game: Node3D
var person_id := 0
var first_name := ""
var state: State = State.IDLE
var temper := ""
var patience := 1.0
var courage := 1.0
var walk_speed := 1.5
var anger := 0
var bump_count := 0
var insult_count := 0
var has_been_hit := false
var fighting := false
var knocked_out := false
var hp := 3
var proximity := 0.0
var proximity_stage := 0
var calm_time := 0.0
var attack_timer := 0.0
var response_timer := 0.0
var ambient_timer := 0.0
var pause_timer := 0.0
var stumble_timer := 0.0
var knockback := Vector3.ZERO
var walk_direction := 1.0
var lane := 0.0
var route_center := 0.0
var visual: Node3D
var character_animation: AnimationPlayer
var collider: CollisionShape3D
var knockout_timer := 0.0
var getting_up := false
var anim := 0.0
var rng := RandomNumberGenerator.new()
var navigation: NavigationAgent3D
var safe_velocity := Vector3.ZERO
var avoidance_ready := false
var debug_label: Label3D
var sitting_seat: Node3D
var sitting_slot := -1
var sitting_pressure := 0.0
var sitting_stage := 0
var greeted := false
var call_timer := 0.0
var calling_incident := 0
var witness_cooldown := 0.0
var routine_kind := "walk"
var routine_timer := 0.0
var follow_time := 0.0
var fetch_timer := 0.0
var attack_windup := 0.0
var attack_animation_time := 0.0
var hit_reaction_time := 0.0
var ragdoll: Node3D
var ragdoll_landed := false


func _ready() -> void:
	add_to_group("pedestrians")
	rng.randomize()
	temper = ["grumpy", "cocky", "dramatic", "hot-headed"][rng.randi_range(0, 3)]
	first_name = NAMES[(person_id - 1) % NAMES.size()]
	patience = rng.randf_range(0.85, 1.2) * (0.65 if temper == "hot-headed" else 1.0)
	courage = rng.randf_range(0.65, 1.35)
	walk_speed = rng.randf_range(1.0, 2.1)
	walk_direction = -1.0 if person_id % 2 == 0 else 1.0
	lane = -6.0 if person_id <= 5 else 6.0
	ambient_timer = rng.randf_range(7.0, 18.0)
	pause_timer = rng.randf_range(0.0, 3.0)
	routine_kind = ["walk", "phone", "chat", "jog"][person_id % 4]
	routine_timer = rng.randf_range(5.0, 12.0)
	collider = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)
	navigation = NavigationAgent3D.new()
	navigation.path_desired_distance = 0.5
	navigation.target_desired_distance = 1.3
	navigation.radius = 0.4
	navigation.max_speed = walk_speed * 1.55
	navigation.avoidance_enabled = true
	add_child(navigation)
	navigation.velocity_computed.connect(_on_velocity_computed)
	visual = Node3D.new()
	add_child(visual)
	var skins := [Color(0.72, 0.5, 0.38), Color(0.5, 0.31, 0.22), Color(0.84, 0.64, 0.49), Color(0.63, 0.4, 0.3)]
	var character := HumanVisual.create(visual, person_id % 2 == 0, skins[(person_id - 1) % skins.size()], person_id)
	HumanVisual.add_locomotion(character)
	character_animation = HumanVisual.find_animation(character)
	debug_label = Label3D.new()
	debug_label.position.y = 2.65
	debug_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	debug_label.font_size = 28
	debug_label.modulate = Color.YELLOW
	debug_label.visible = false
	add_child(debug_label)
	_play_animation("Idle")


func _physics_process(delta: float) -> void:
	witness_cooldown = maxf(0.0, witness_cooldown - delta)
	debug_label.visible = game.debug_npcs
	if debug_label.visible:
		debug_label.text = "%s | %s | anger %d" % [first_name, State.keys()[state], anger]
	if knocked_out:
		if not getting_up:
			if is_instance_valid(ragdoll) and not ragdoll_landed and ragdoll.has_landed():
				ragdoll_landed = true
				_landed()
			knockout_timer -= delta
			if knockout_timer <= 0.0:
				_get_up()
		return
	if call_timer > 0.0:
		call_timer -= delta
		if call_timer <= 0.0:
			game.police.report(self, calling_incident)
			state = State.RETURN_ROUTINE
		else:
			state = State.CALL_POLICE
			if character_animation.current_animation != "locomotion/Idle_TalkingPhone":
				character_animation.play("locomotion/Idle_TalkingPhone", 0.2)
			return
	if fetch_timer > 0.0:
		fetch_timer -= delta
		if fetch_timer <= 0.0:
			game.recruit_friend(self)
		else:
			state = State.FETCH_FRIENDS
	if is_instance_valid(sitting_seat):
		_update_seated(delta)
		return
	var distance: float = global_position.distance_to(game.player.global_position)
	attack_timer = maxf(0.0, attack_timer - delta)
	attack_animation_time = maxf(0.0, attack_animation_time - delta)
	hit_reaction_time = maxf(0.0, hit_reaction_time - delta)
	if attack_windup > 0.0:
		attack_windup -= delta
		if attack_windup <= 0.0 and fighting and distance < 1.9:
			game.player.take_hit(12, global_position)
	response_timer = maxf(0.0, response_timer - delta)
	ambient_timer -= delta
	stumble_timer = maxf(0.0, stumble_timer - delta)
	routine_timer -= delta
	if routine_timer <= 0.0 and not fighting:
		routine_timer = rng.randf_range(6.0, 14.0)
		routine_kind = ["walk", "walk", "phone", "chat", "jog", "crossing"][rng.randi_range(0, 5)]
		if routine_kind in ["phone", "chat", "crossing"]:
			pause_timer = rng.randf_range(2.0, 5.0)
	_update_proximity(delta, distance)
	if ambient_timer <= 0.0:
		ambient_timer = rng.randf_range(14.0, 25.0)
		if distance < 8.0 and not fighting and _can_see_player():
			speak("ambient")
	var direction := Vector3.ZERO
	if fighting:
		state = State.FIGHT
		if not has_been_hit and distance > 9.0:
			fighting = false
			anger = maxi(0, anger - 1)
			state = State.RETURN_ROUTINE
		elif distance > 1.5:
			if navigation.target_position.distance_to(game.player.global_position) > 0.5:
				navigation.target_position = game.player.global_position
			var next := navigation.get_next_path_position()
			if not navigation.is_navigation_finished():
				direction = (next - global_position).normalized()
		elif attack_timer <= 0.0 and hit_reaction_time <= 0.0:
			if game.request_attack(self):
				attack_timer = TUNING.attack_cooldown
				attack_windup = 0.20
				attack_animation_time = 0.55
				character_animation.play("locomotion/Punch_Jab", 0.1)
				speak("attack")
	else:
		pause_timer -= delta
		if pause_timer <= 0.0:
			if proximity_stage == 0:
				state = State.WALK
			var destination := Vector3(route_center + walk_direction * TUNING.routine_radius, global_position.y, lane)
			if navigation.target_position.distance_to(destination) > 0.5:
				navigation.target_position = destination
			var next := navigation.get_next_path_position()
			if navigation.is_navigation_finished():
				walk_direction *= -1.0
				pause_timer = rng.randf_range(1.0, 3.0)
			else:
				direction = (next - global_position).normalized()
		elif proximity_stage == 0:
			state = State.IDLE
		if global_position.x > route_center + TUNING.routine_radius:
			walk_direction = -1.0
			pause_timer = rng.randf_range(1.0, 4.0)
		elif global_position.x < route_center - TUNING.routine_radius:
			walk_direction = 1.0
			pause_timer = rng.randf_range(1.0, 4.0)
	var speed := walk_speed * (1.55 if fighting else (1.35 if routine_kind == "jog" else 1.0))
	if stumble_timer > 0.0:
		direction = Vector3.ZERO
	var desired := direction * speed
	navigation.velocity = desired
	var adjusted := safe_velocity if avoidance_ready else desired
	velocity.x = adjusted.x + knockback.x
	velocity.z = adjusted.z + knockback.z
	knockback = knockback.move_toward(Vector3.ZERO, delta * 16.0)
	velocity.y -= 20.0 * delta
	move_and_slide()
	if attack_animation_time > 0.0 or hit_reaction_time > 0.0:
		pass
	elif direction.length() > 0.1:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, direction.z), minf(delta * 8.0, 1.0))
		if routine_kind == "jog" and not fighting:
			_play_named("locomotion/Jog_Fwd")
		else:
			_play_animation("Walk")
	else:
		if proximity_stage > 0 and not fighting:
			var facing: Vector3 = game.player.global_position - global_position
			var turn := atan2(facing.x, facing.z) + (0.5 if proximity_stage >= 2 else 0.0)
			visual.rotation.y = lerp_angle(visual.rotation.y, turn, minf(delta * 4.0, 1.0))
		if not fighting and pause_timer > 0.0 and routine_kind == "phone":
			_play_named("locomotion/Idle_TalkingPhone")
		elif not fighting and pause_timer > 0.0 and routine_kind == "chat":
			state = State.CHAT
			_play_named("locomotion/Idle_Talking")
		else:
			_play_animation("Idle")
	anim += delta * (speed * 4.0 if direction.length() > 0.1 else 1.0)
	visual.rotation.z = sin(anim) * (0.22 if stumble_timer > 0.0 else 0.05)


func _update_proximity(delta: float, distance: float) -> void:
	if fighting:
		return
	var player_forward: Vector3 = -game.player.pivot.global_basis.z
	var to_npc: Vector3 = global_position - game.player.global_position
	to_npc.y = 0.0
	var following: bool = distance < 4.0 and game.player.velocity.length() > 0.8 and player_forward.dot(to_npc.normalized()) > 0.65
	follow_time = minf(6.0, follow_time + delta) if following else maxf(0.0, follow_time - delta * 2.0)
	if distance > TUNING.close_distance and follow_time < 2.0:
		proximity = maxf(0.0, proximity - delta * 2.0)
		calm_time += delta
		if calm_time >= 4.0:
			anger = maxi(0, anger - floori(calm_time / 4.0))
			calm_time = fmod(calm_time, 4.0)
		if proximity < TUNING.notice_seconds * patience:
			proximity_stage = 0
		elif proximity < TUNING.annoyed_seconds * patience:
			proximity_stage = mini(proximity_stage, 1)
		elif proximity < TUNING.shove_seconds * patience:
			proximity_stage = mini(proximity_stage, 2)
		return
	calm_time = 0.0
	proximity += delta
	if proximity >= TUNING.shove_seconds * patience and proximity_stage < 3:
		proximity_stage = 3
		state = State.SHOVE
		anger += 2
		speak("shove")
		game.player.take_hit(5, global_position)
		fighting = true
	elif proximity >= TUNING.annoyed_seconds * patience and proximity_stage < 2:
		proximity_stage = 2
		state = State.ANNOYED
		pause_timer = maxf(pause_timer, 1.5)
		anger += 1
		speak("close_insult")
	elif proximity >= TUNING.notice_seconds * patience and proximity_stage < 1:
		proximity_stage = 1
		state = State.NOTICE
		pause_timer = maxf(pause_timer, 1.0)
		speak("stare")


func speak(category: String) -> void:
	var text: String = game.line(category)
	if global_position.distance_to(game.player.global_position) > 10.0:
		return
	game.say(first_name, text, self)


func _on_velocity_computed(value: Vector3) -> void:
	safe_velocity = value
	avoidance_ready = true


func set_route_origin(pos: Vector3) -> void:
	route_center = pos.x
	lane = pos.z


func shift_origin(amount: Vector3) -> void:
	route_center -= amount.x
	lane -= amount.z
	if is_instance_valid(ragdoll):
		ragdoll.shift_origin(amount)


func remember() -> Dictionary:
	return {"anger": anger, "bumps": bump_count, "insults": insult_count, "hit": has_been_hit, "fighting": fighting, "hp": hp, "temper": temper, "patience": patience, "courage": courage, "speed": walk_speed}


func restore_memory(memory: Dictionary) -> void:
	anger = memory.anger
	bump_count = memory.bumps
	insult_count = memory.insults
	has_been_hit = memory.hit
	fighting = memory.fighting or has_been_hit
	hp = maxi(1, memory.hp)
	temper = memory.temper
	patience = memory.patience
	courage = memory.courage
	walk_speed = memory.speed


func sit_at(seat: Node3D, slot: int) -> bool:
	if not seat.occupy(self, slot):
		return false
	sitting_seat = seat
	sitting_slot = slot
	sitting_pressure = 0.0
	sitting_stage = 0
	state = State.SIT
	global_position = seat.slot_position(slot)
	visual.global_rotation.y = seat.global_rotation.y
	collision_layer = 1
	collision_mask = 0
	character_animation.play("locomotion/Sitting_Idle", 0.2)
	return true


func leave_seat() -> void:
	if not is_instance_valid(sitting_seat):
		return
	var seat := sitting_seat
	sitting_seat = null
	sitting_slot = -1
	seat.release(self)
	global_position = seat.exit_position()
	collision_layer = 1
	collision_mask = 1
	state = State.RETURN_ROUTINE


func _update_seated(delta: float) -> void:
	var neighbor: Node3D = sitting_seat.neighbor(self)
	if neighbor != game.player:
		sitting_pressure = maxf(0.0, sitting_pressure - delta * 1.5)
		if sitting_pressure == 0.0:
			sitting_stage = 0
		return
	var camera_forward: Vector3 = -game.player.camera.global_basis.z
	var toward: Vector3 = (global_position - game.player.camera.global_position).normalized()
	var staring := camera_forward.dot(toward) > 0.9
	var other_seat := game.nearest_seat(game.player, 12.0) != null
	var rate := (1.3 if staring else 1.0) * (1.25 if other_seat else 1.0) * (0.65 if greeted else 1.0) / patience
	sitting_pressure += delta * rate
	var new_stage := 0
	for threshold in [0.8, 1.7, 2.8, 4.0, 6.0, 9.0]:
		if sitting_pressure >= threshold:
			new_stage += 1
	if new_stage <= sitting_stage:
		return
	sitting_stage = new_stage
	match sitting_stage:
		1:
			visual.rotation.y += 0.2
		2:
			visual.rotation.y -= 0.5
		3:
			global_position += sitting_seat.global_basis.x * (-0.15 if sitting_slot == 0 else 0.15)
		4:
			speak("stare")
		5:
			anger += 1
			speak("close_insult")
		6:
			leave_seat()
			if courage >= 0.8:
				fighting = true
				state = State.CONFRONT
			else:
				pause_timer = 0.0


func _can_see_player() -> bool:
	var offset: Vector3 = game.player.global_position - global_position
	if offset.length() > TUNING.sight_distance:
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.3, game.player.global_position + Vector3.UP * 1.3)
	query.exclude = [get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result.collider == game.player


func witness_fight(source: CharacterBody3D) -> void:
	if source == self or knocked_out or fighting or witness_cooldown > 0.0 or global_position.distance_to(source.global_position) > TUNING.hearing_distance:
		return
	if not _can_see_player():
		return
	pause_timer = rng.randf_range(3.0, 6.0)
	if courage > 1.2:
		fighting = true
		state = State.FIGHT
		speak("attack")
	elif courage < 0.8 or person_id % 4 == 0:
		if call_timer <= 0.0:
			call_timer = 4.0
			calling_incident = game.incident_id
			state = State.CALL_POLICE
			speak("police_witness")
	else:
		witness_cooldown = 7.0
		var reaction := person_id % 3
		routine_kind = "phone" if reaction == 1 else ("chat" if reaction == 2 else "walk")
		state = State.CHAT
		var facing: Vector3 = game.player.global_position - global_position
		visual.rotation.y = atan2(facing.x, facing.z)
		speak(["bystander_watch", "bystander_film", "bystander_cheer"][reaction])


func punched() -> void:
	leave_seat()
	fetch_timer = 0.0
	call_timer = 0.0
	has_been_hit = true
	fighting = true
	anger += 3
	hp -= 1
	stumble_timer = 0.25
	hit_reaction_time = 0.45
	character_animation.play("locomotion/Hit_Knockback", 0.1)
	speak("punched")
	game.notify_violence(self)
	if hp <= 0:
		knocked_out = true
		fighting = false
		state = State.KNOCKED_OUT
		knockout_timer = TUNING.knockout_seconds
		collider.set_deferred("disabled", true)
		character_animation.stop()
		call_deferred("_start_ragdoll")


func _start_ragdoll() -> void:
	if not knocked_out or is_instance_valid(ragdoll):
		return
	var skeleton := HumanVisual.find_skeleton(visual)
	if not skeleton:
		push_error("Cannot start knockout without a character skeleton")
		return
	ragdoll = RagdollProxy.new()
	add_child(ragdoll)
	ragdoll_landed = false
	var direction: Vector3 = global_position - game.player.global_position
	direction.y = 0.0
	ragdoll.setup(self, skeleton, direction.normalized() * 2.0)


func _landed() -> void:
	game.player.combat.knockout_landing(global_position)


func _get_up() -> void:
	getting_up = true
	state = State.GET_UP
	if is_instance_valid(ragdoll):
		var position: Vector3 = ragdoll.stop()
		ragdoll = null
		global_position.x = position.x
		global_position.z = position.z
	character_animation.play("CharacterArmature|StandUp", 0.15)
	get_tree().create_timer(0.8).timeout.connect(_finish_getting_up)


func _finish_getting_up() -> void:
	collider.set_deferred("disabled", false)
	hp = TUNING.maximum_hp
	getting_up = false
	knocked_out = false
	fighting = has_been_hit
	state = State.FIGHT if fighting else State.RETURN_ROUTINE


func _play_animation(name: String) -> void:
	var clip := "CharacterArmature|" + name
	if character_animation.current_animation != clip or not character_animation.is_playing():
		character_animation.play(clip, 0.15)


func _play_named(name: String) -> void:
	if character_animation.current_animation != name or not character_animation.is_playing():
		character_animation.play(name, 0.15)


func insulted() -> void:
	insult_count += 1
	anger += 1
	proximity += 1.5
	sitting_pressure += 2.0
	state = State.CONFRONT
	speak("insult_reply")
	if anger >= 3 or (temper == "hot-headed" and insult_count >= 2):
		leave_seat()
		fighting = true
	elif temper == "cocky" and insult_count >= 2:
		fetch_timer = 1.5
		state = State.FETCH_FRIENDS
		speak("call_friends")


func defused() -> void:
	if has_been_hit:
		speak("no_defuse")
		return
	if anger >= 4 or (temper == "hot-headed" and anger >= 2):
		if temper == "hot-headed":
			anger += 1
		speak("defuse_fail")
		return
	greeted = true
	call_timer = 0.0
	fetch_timer = 0.0
	sitting_pressure = maxf(0.0, sitting_pressure - 4.0)
	sitting_stage = maxi(0, sitting_stage - 2)
	anger = maxi(0, anger - 2)
	fighting = false
	state = State.SIT if is_instance_valid(sitting_seat) else State.RETURN_ROUTINE
	proximity = 0.0
	proximity_stage = 0
	speak("defuse_ok")


func bump(was_sprinting: bool) -> void:
	if knocked_out or response_timer > 0.0:
		return
	leave_seat()
	response_timer = TUNING.bump_cooldown
	stumble_timer = 0.65
	hit_reaction_time = 0.5
	character_animation.play("locomotion/Hit_Knockback", 0.1)
	bump_count += 1
	anger += 2 if was_sprinting else 1
	speak("bump_fast" if was_sprinting else "bump")
	if anger >= 3 or (was_sprinting and temper == "hot-headed"):
		fighting = true


func reset_after_player_ko() -> void:
	if not knocked_out:
		fighting = false
		anger = 0
		proximity = 0.0
		proximity_stage = 0
