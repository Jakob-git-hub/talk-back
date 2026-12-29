extends CharacterBody3D

const HumanVisual = preload("res://human_visual.gd")

var controller: Node3D
var first_name := "Morgan"
var temper := "patient"
var hp := 3
var knocked_out := false
var visual: Node3D
var character_animation: AnimationPlayer
var attack_cooldown := 0.0
var knockout_time := 0.0
var warned := false
var knockback := Vector3.ZERO
var role := "baton"
var weapon: Node3D
var attack_windup := 0.0
var attack_animation := 0.0
var taser_audio: AudioStreamPlayer3D
var navigation: NavigationAgent3D
var safe_velocity := Vector3.ZERO
var avoidance_ready := false
static var taser_sound: AudioStreamWAV


func _ready() -> void:
	add_to_group("officers")
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)
	navigation = NavigationAgent3D.new()
	navigation.path_desired_distance = 0.5
	navigation.target_desired_distance = 1.5
	navigation.radius = 0.4
	navigation.max_speed = 4.1
	navigation.avoidance_enabled = true
	add_child(navigation)
	navigation.velocity_computed.connect(_on_velocity_computed)
	visual = Node3D.new()
	add_child(visual)
	var model := HumanVisual.create(visual, false, Color(0.65, 0.43, 0.32), 6)
	HumanVisual.change_shirt(model, Color(0.07, 0.09, 0.11) if role == "tactical" else Color(0.08, 0.15, 0.26))
	HumanVisual.add_locomotion(model)
	character_animation = HumanVisual.find_animation(model)
	_make_weapon(HumanVisual.find_skeleton(model))
	taser_audio = AudioStreamPlayer3D.new()
	add_child(taser_audio)
	if taser_sound == null:
		taser_sound = _make_taser_sound()
	taser_audio.stream = taser_sound


func _physics_process(delta: float) -> void:
	if knocked_out:
		knockout_time -= delta
		if knockout_time <= 0.0:
			knocked_out = false
			hp = 3
			visual.rotation.z = 0.0
		return
	var player: CharacterBody3D = controller.game.player
	weapon.visible = controller.heat >= 2
	var destination: Vector3 = controller.last_seen if controller.unseen > 0.1 else player.global_position
	var offset: Vector3 = destination - global_position
	offset.y = 0
	var distance := offset.length()
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	attack_animation = maxf(0.0, attack_animation - delta)
	if attack_windup > 0.0:
		attack_windup -= delta
		if attack_windup <= 0.0:
			_resolve_attack(player)
	var preferred_range := 6.0 if role in ["taser", "tactical"] else 1.8
	var direction := Vector3.ZERO
	if distance > preferred_range:
		if navigation.target_position.distance_to(destination) > 0.5:
			navigation.target_position = destination
		var next := navigation.get_next_path_position()
		if not navigation.is_navigation_finished():
			direction = next - global_position
			direction.y = 0.0
			direction = direction.normalized()
	var speed := 2.5 if controller.heat == 1 else 4.1
	navigation.velocity = direction * speed
	var adjusted := safe_velocity if avoidance_ready else direction * speed
	velocity.x = adjusted.x + knockback.x
	velocity.z = adjusted.z + knockback.z
	knockback = knockback.move_toward(Vector3.ZERO, delta * 16.0)
	velocity.y -= 20.0 * delta
	move_and_slide()
	if attack_animation > 0.0:
		pass
	elif direction.length() > 0.1:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, direction.z), minf(delta * 8.0, 1.0))
		_play("Walk")
	else:
		_play("Idle")
	var player_distance := global_position.distance_to(player.global_position)
	if controller.heat == 1 and player_distance < 3.0 and not warned:
		warned = true
		controller.game.say("Officer " + first_name, controller.game.line("police_warn"), self)
	var range_limit := 7.0 if role in ["taser", "tactical"] else 2.0
	if controller.heat >= 2 and player_distance < range_limit and attack_cooldown <= 0.0 and controller._has_line_of_sight(self):
		attack_cooldown = 3.5 if role in ["taser", "tactical"] else 2.2
		attack_windup = 0.25
		attack_animation = 0.6
		visual.rotation.y = atan2((player.global_position - global_position).x, (player.global_position - global_position).z)
		_play("Punch", true)


func _on_velocity_computed(value: Vector3) -> void:
	safe_velocity = value
	avoidance_ready = true


func _resolve_attack(player: CharacterBody3D) -> void:
	if knocked_out or controller.heat < 2 or not controller._has_line_of_sight(self):
		return
	var distance := global_position.distance_to(player.global_position)
	if role in ["taser", "tactical"]:
		if distance > 7.0:
			return
		taser_audio.play()
		_taser_beam(player)
		player.tasered(global_position)
	elif distance < 2.2:
		player.take_hit(8, global_position)


func _make_weapon(skeleton: Skeleton3D) -> void:
	var hand := BoneAttachment3D.new()
	hand.bone_name = "Fist.R"
	skeleton.add_child(hand)
	weapon = Node3D.new()
	hand.add_child(weapon)
	weapon.scale = Vector3.ONE / skeleton.global_basis.get_scale().x
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.1, 0.42 if role == "baton" else 0.2, 0.1)
	mesh.mesh = shape
	mesh.position.y = -0.15
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.05, 0.06, 0.07) if role == "baton" else Color(0.85, 0.72, 0.1)
	mesh.material_override = material
	weapon.add_child(mesh)
	weapon.visible = false


func _taser_beam(player: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var start := global_position + Vector3.UP * 1.2
	var end := player.global_position + Vector3.UP
	var beam := MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = 0.018
	line.bottom_radius = 0.018
	line.height = start.distance_to(end)
	beam.mesh = line
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.42, 0.78, 1.0)
	material.emission_enabled = true
	material.emission = material.albedo_color
	material.emission_energy_multiplier = 2.0
	beam.material_override = material
	controller.game.add_child(beam)
	beam.global_position = (start + end) * 0.5
	beam.global_basis = Basis(Quaternion(Vector3.UP, (end - start).normalized()))
	get_tree().create_timer(0.15).timeout.connect(beam.queue_free)


static func _make_taser_sound() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := 3969
	var data := PackedByteArray()
	data.resize(samples * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 193
	for i in samples:
		var envelope := sin(PI * float(i) / float(samples))
		var crackle := sin(float(i) * 0.31) * 0.35 + random.randf_range(-0.65, 0.65)
		data.encode_s16(i * 2, int(crackle * envelope * 15000))
	stream.data = data
	return stream


func _play(suffix: String, force: bool = false) -> void:
	var name := "CharacterArmature|" + suffix
	if force or character_animation.current_animation != name or not character_animation.is_playing():
		character_animation.play(name, 0.15)


func punched() -> void:
	hp -= 1
	controller.officer_attacked(self)
	if hp <= 0:
		knocked_out = true
		knockout_time = 5.0
		var fall := create_tween()
		fall.tween_property(visual, "rotation:z", PI / 2.0, 0.4)


func insulted() -> void:
	controller.game.say("Officer " + first_name, controller.game.line("police_warn"), self)


func defused() -> void:
	controller.talk(self)
