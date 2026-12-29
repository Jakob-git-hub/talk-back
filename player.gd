extends CharacterBody3D

const HumanVisual = preload("res://human_visual.gd")
const CombatScript = preload("res://combat.gd")
const WALK_SPEED := 3.3
const SPRINT_SPEED := WALK_SPEED * 2.5

var game: Node3D
var camera: Camera3D
var pivot: Node3D
var spring_arm: SpringArm3D
var visual: Node3D
var character: Node3D
var character_animation: AnimationPlayer
var combat: Node
var punch_pressed_at := 0
var sitting_seat: Node3D
var sitting_slot := -1
var arrested := false
var outfit := 0
var stun_timer := 0.0
var health := 100
var blocking := false
var sprinting := false
var action_cooldown := 0.0
var dodge_timer := 0.0
var bump_cooldown := 0.0
var animation_time := 0.0
var jump_requested := false
var landing := false
var has_been_grounded := false


func _ready() -> void:
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)
	visual = Node3D.new()
	add_child(visual)
	character = HumanVisual.create(visual, false, Color(0.7, 0.47, 0.34))
	HumanVisual.add_locomotion(character)
	character_animation = HumanVisual.find_animation(character)
	combat = CombatScript.new()
	add_child(combat)
	combat.setup(self, character_animation, HumanVisual.find_skeleton(character))
	visual.rotation.y = PI
	pivot = Node3D.new()
	add_child(pivot)
	pivot.top_level = true
	pivot.global_position = global_position + Vector3(0, 1.65, 0)
	spring_arm = SpringArm3D.new()
	spring_arm.position = Vector3(0.5, 0.05, 0)
	spring_arm.rotation.x = -0.12
	spring_arm.spring_length = 4.2
	var camera_shape := SphereShape3D.new()
	camera_shape.radius = 0.2
	spring_arm.shape = camera_shape
	pivot.add_child(spring_arm)
	spring_arm.add_excluded_object(get_rid())
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 220.0
	spring_arm.add_child(camera)
	camera.current = true
	if not game.hud.menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if arrested:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotate_y(-event.relative.x * game.mouse_sensitivity)
		spring_arm.rotation.x = clampf(spring_arm.rotation.x - event.relative.y * game.mouse_sensitivity, -1.05, 0.48)
	if stun_timer > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			_interact("insult")
		elif event.keycode == KEY_E:
			_interact("defuse")
		elif event.keycode == KEY_SPACE:
			if is_instance_valid(sitting_seat):
				_stand_up()
			jump_requested = true
		elif event.keycode == KEY_G:
			_toggle_seat()
		elif event.keycode == KEY_F and is_instance_valid(sitting_seat):
			_stand_up()
		elif event.keycode == KEY_H:
			_change_clothes()
		elif event.keycode == KEY_CTRL and dodge_timer <= 0.0 and action_cooldown <= 0.0:
			dodge_timer = 0.35
			action_cooldown = 0.8
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			punch_pressed_at = 0
		elif event.pressed:
			punch_pressed_at = Time.get_ticks_msec()
		elif punch_pressed_at > 0:
			combat.request(Time.get_ticks_msec() - punch_pressed_at >= 450)
			punch_pressed_at = 0


func _physics_process(delta: float) -> void:
	combat.step(delta)
	if arrested:
		velocity = Vector3.ZERO
		return
	action_cooldown = maxf(0.0, action_cooldown - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	dodge_timer = maxf(0.0, dodge_timer - delta)
	bump_cooldown = maxf(0.0, bump_cooldown - delta)
	blocking = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	sprinting = Input.is_physical_key_pressed(KEY_SHIFT) and not blocking
	if is_instance_valid(sitting_seat):
		velocity = Vector3.ZERO
		global_position = sitting_seat.slot_position(sitting_slot)
		pivot.global_position = pivot.global_position.lerp(global_position + Vector3(0, 1.65, 0), 1.0 - exp(-10.0 * delta))
		if combat.attack == 0:
			_play_animation("locomotion/Sitting_Idle")
		return
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).normalized()
	var direction := pivot.global_basis.x * input.x + pivot.global_basis.z * input.y
	direction.y = 0
	direction = direction.normalized()
	if stun_timer > 0.0:
		direction = Vector3.ZERO
		blocking = false
		sprinting = false
	if dodge_timer > 0.0 and direction.length() < 0.1:
		direction = -pivot.global_basis.z
		direction.y = 0.0
		direction = direction.normalized()
	var speed := 8.5 if dodge_timer > 0.0 else (SPRINT_SPEED if sprinting else WALK_SPEED)
	if blocking:
		speed = 1.7
	if combat.attack > 0:
		speed = 0.0
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	var was_on_floor := is_on_floor()
	if jump_requested and was_on_floor and dodge_timer <= 0.0:
		velocity.y = 7.0
		landing = false
		_play_animation("locomotion/Jump_Start", true)
	jump_requested = false
	velocity.y -= 20.0 * delta
	move_and_slide()
	if not was_on_floor and is_on_floor() and has_been_grounded:
		landing = true
		_play_animation("locomotion/Jump_Land", true)
	if is_on_floor():
		has_been_grounded = true
	if landing and not character_animation.is_playing():
		landing = false
	if direction.length() > 0.1 and combat.attack == 0:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, direction.z), minf(delta * 12.0, 1.0))
	if combat.attack > 0:
		pass
	elif stun_timer > 0.0:
		_play_animation("locomotion/Hit_Knockback")
	elif dodge_timer > 0.0:
		_play_animation("locomotion/Roll")
	elif not is_on_floor():
		if velocity.y <= 0.0:
			_play_animation("locomotion/Jump")
	elif not landing:
		if blocking:
			_play_animation("locomotion/Idle_Shield")
		elif direction.length() > 0.1:
			_play_animation("locomotion/Sprint" if sprinting else "CharacterArmature|Walk")
		else:
			_play_animation("CharacterArmature|Idle")
	pivot.global_position = pivot.global_position.lerp(global_position + Vector3(0, 1.65, 0), 1.0 - exp(-10.0 * delta))
	camera.fov = lerpf(camera.fov, 64.0 if sprinting and direction.length() > 0.1 else 60.0, 1.0 - exp(-5.0 * delta))
	camera.rotation.x = combat.kick
	camera.h_offset = randf_range(-combat.shake, combat.shake) * 0.08
	camera.v_offset = randf_range(-combat.shake, combat.shake) * 0.06
	if bump_cooldown <= 0.0 and direction.length() > 0.1:
		for i in range(get_slide_collision_count()):
			var other := get_slide_collision(i).get_collider()
			if other != null and other.is_in_group("pedestrians"):
				other.bump(sprinting)
				bump_cooldown = 1.0
				break


func _play_animation(name: String, force: bool = false) -> void:
	if not character_animation.has_animation(name):
		push_error("Missing player animation: " + name)
		return
	if force or character_animation.current_animation != name or not character_animation.is_playing():
		character_animation.play(name, 0.15)


func _interact(action: String) -> void:
	if action_cooldown > 0.0:
		return
	var target: CharacterBody3D = game.target_in_front()
	if target == null:
		game.say("You", "Nobody in reach. Face someone and step closer.")
		return
	action_cooldown = 0.55
	match action:
		"punch":
			target.punched()
		"insult":
			game.say("Milo", game.line(_dialogue_category(action, target)), self)
			target.insulted()
		"defuse":
			game.say("Milo", game.line(_dialogue_category(action, target)), self)
			target.defused()


func _dialogue_category(action: String, target: CharacterBody3D) -> String:
	var category := "player_" + action
	if not target.is_in_group("pedestrians"):
		return category
	if target.has_been_hit:
		return category + "_hit"
	if action == "insult":
		if target.insult_count > 0:
			return "player_insult_repeat"
		if target.temper == "hot-headed":
			return "player_insult_hot"
	elif action == "defuse":
		if target.bump_count > 0:
			return "player_defuse_bump"
		if target.proximity_stage > 0:
			return "player_defuse_space"
	return category


func _toggle_seat() -> void:
	if is_instance_valid(sitting_seat):
		_stand_up()
		return
	var seat: Node3D = game.nearest_seat(self)
	if seat == null:
		game.say("You", "No open seat nearby.")
		return
	var slot: int = seat.available_slot()
	if not seat.occupy(self, slot):
		return
	sitting_seat = seat
	sitting_slot = slot
	collision_layer = 1
	collision_mask = 0
	global_position = seat.slot_position(slot)
	visual.global_rotation.y = seat.global_rotation.y
	_play_animation("locomotion/Sitting_Idle", true)


func _stand_up() -> void:
	if not is_instance_valid(sitting_seat):
		return
	var seat := sitting_seat
	sitting_seat = null
	sitting_slot = -1
	seat.release(self)
	global_position = seat.exit_position()
	collision_layer = 1
	collision_mask = 1
	_play_animation("CharacterArmature|StandUp", true)


func _change_clothes() -> void:
	if game.police.heat > 0 and game.police.unseen < 2.0:
		game.say("Milo", "Not while they're watching.")
		return
	var colors := [Color(0.23, 0.39, 0.48), Color(0.7, 0.46, 0.28), Color(0.35, 0.52, 0.4), Color(0.64, 0.62, 0.54)]
	outfit = (outfit + 1) % colors.size()
	HumanVisual.change_shirt(character, colors[outfit])
	game.police.disguise()


func take_hit(damage: int, from_position: Vector3) -> void:
	if arrested:
		return
	if dodge_timer > 0.0:
		combat.defense(dodge_timer > 0.18)
		game.say("Milo", "Missed me.", self)
		return
	if blocking:
		combat.defense(false)
		damage = maxi(1, damage / 4)
	health -= damage
	var push := (global_position - from_position).normalized()
	global_position += Vector3(push.x, 0, push.z) * 0.25
	if health <= 0:
		if game.police.heat >= 2:
			game.police.arrest()
			return
		health = 100
		global_position = Vector3(0, 0.1, 2)
		for npc in game.pedestrians:
			npc.reset_after_player_ko()
		game.say("Milo", "Time out. Let's try that again.", self)


func tasered(from_position: Vector3) -> void:
	if arrested:
		return
	if dodge_timer > 0.0:
		combat.defense(dodge_timer > 0.18)
		return
	take_hit(5, from_position)
	if not blocking and not arrested:
		stun_timer = 1.2
		combat.attack = 0
		_play_animation("locomotion/Hit_Knockback", true)
