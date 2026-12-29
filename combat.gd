extends Node

const WHOOSH := [
	preload("res://assets/preview/audio/swosh-01.wav"),
	preload("res://assets/preview/audio/swosh-04.wav"),
	preload("res://assets/preview/audio/swosh-06.wav")
]
const IMPACT := [
	preload("res://assets/preview/audio/impactPunch_medium_000.ogg"),
	preload("res://assets/preview/audio/impactPunch_medium_001.ogg"),
	preload("res://assets/preview/audio/impactPunch_heavy_000.ogg")
]
const SLAP := [
	preload("res://assets/preview/audio/qubodupImpactMeat01.ogg"),
	preload("res://assets/preview/audio/qubodupImpactMeat02.ogg")
]
const GRUNT := [
	preload("res://assets/preview/audio/slightscream-01.wav"),
	preload("res://assets/preview/audio/slightscream-02.wav"),
	preload("res://assets/preview/audio/slightscream-08.wav")
]
const SOFT := [
	preload("res://assets/preview/audio/impactSoft_medium_000.ogg"),
	preload("res://assets/preview/audio/impactSoft_medium_001.ogg")
]

var player: CharacterBody3D
var animation: AnimationPlayer
var skeleton: Skeleton3D
var attack := 0
var combo := 0
var combo_window := 0.0
var queued := false
var queued_charge := false
var contact_pending := false
var impact_done := false
var freeze_until := 0
var slow_until := 0
var slow_after := false
var flash_target: Node3D
var flash_until := 0
var shake := 0.0
var kick := 0.0
var sounds: Array[AudioStreamPlayer] = []


func setup(owner_player: CharacterBody3D, anim: AnimationPlayer, skel: Skeleton3D) -> void:
	player = owner_player
	animation = anim
	skeleton = skel
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 4:
		var audio := AudioStreamPlayer.new()
		add_child(audio)
		sounds.append(audio)
	_add_animations()
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if freeze_until > 0 and now >= freeze_until:
		freeze_until = 0
		if slow_after:
			Engine.time_scale = 0.35
			slow_until = now + 180
			slow_after = false
		else:
			Engine.time_scale = 1.0
	if slow_until > 0 and now >= slow_until:
		slow_until = 0
		Engine.time_scale = 1.0
	if flash_until > 0 and now >= flash_until:
		flash_until = 0
		if is_instance_valid(flash_target):
			_set_flash(flash_target, false)
		flash_target = null


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func step(delta: float) -> void:
	animation.advance(delta)
	if contact_pending:
		contact_pending = false
		_resolve_impact()
	combo_window = maxf(0.0, combo_window - delta)
	shake = maxf(0.0, shake - delta * 3.0)
	kick = lerpf(kick, 0.0, minf(delta * 12.0, 1.0))
	if attack > 0 and not animation.is_playing():
		attack = 0
		if queued:
			var charged := queued_charge
			queued = false
			start(charged)


func request(charged: bool) -> void:
	if attack > 0:
		queued = true
		queued_charge = charged
	else:
		start(charged)


func start(charged: bool) -> void:
	combo = 4 if charged else ((combo % 3) + 1 if combo_window > 0.0 else 1)
	combo_window = 1.25
	attack = combo
	impact_done = false
	contact_pending = false
	var forward: Vector3 = -player.pivot.global_basis.z
	player.visual.rotation.y = atan2(forward.x, forward.z)
	var speed := 1.25 if attack < 3 else (0.8 if charged else 0.9)
	animation.play(["combat/Jab", "combat/Cross", "combat/Hook", "combat/Charged"][attack - 1], 0.12, speed)


func _whoosh() -> void:
	if attack > 0:
		_play_sound(0, WHOOSH)


func _contact() -> void:
	if attack > 0 and not impact_done:
		impact_done = true
		contact_pending = true


func _resolve_impact() -> void:
	var target: CharacterBody3D = player.game.target_in_front(2.2)
	if target == null or not _fist_reaches(target):
		return
	var heavy := attack >= 3
	var finishing: bool = target.hp <= 1
	target.punched()
	if is_instance_valid(flash_target):
		_set_flash(flash_target, false)
	flash_target = target.visual
	_set_flash(flash_target, true)
	flash_until = Time.get_ticks_msec() + 180
	_play_sound(0, IMPACT, 0.8 if heavy else 1.0)
	_play_sound(1, SLAP)
	_play_sound(2, SOFT, 0.78 if heavy else 1.0)
	_play_sound(3, GRUNT)
	_particles(target.global_position + Vector3(0, 1.2, 0), heavy)
	target.knockback = (target.global_position - player.global_position).normalized() * (4.0 if heavy else 2.4)
	shake = 1.0 if heavy else 0.6
	kick = -0.055 if heavy else -0.025
	player.camera.fov += 4.0 if heavy else 2.0
	freeze_until = Time.get_ticks_msec() + 85
	slow_after = heavy or finishing
	slow_until = 0
	Engine.time_scale = 0.0


func _fist_reaches(target: Node3D) -> bool:
	var bone := skeleton.find_bone("Fist.L" if attack == 1 else "Fist.R")
	if bone < 0:
		push_error("Missing fist bone for combat")
		return false
	var fist := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
	var center := target.global_position
	center.y = clampf(fist.y, center.y + 0.35, center.y + 1.45)
	return fist.distance_to(center) <= 0.6


func defense(perfect: bool) -> void:
	_play_sound(0, WHOOSH if perfect else SOFT)
	_particles(player.global_position + Vector3(0, 1.0, 0), false)


func knockout_landing(location: Vector3) -> void:
	_play_sound(0, SOFT, 0.72)
	_particles(location + Vector3.UP * 0.1, true)


func _play_sound(channel: int, choices: Array, pitch: float = 1.0) -> void:
	var audio := sounds[channel]
	audio.stream = choices[randi() % choices.size()]
	audio.pitch_scale = pitch * randf_range(0.93, 1.07)
	audio.play()


func _set_flash(node: Node, enabled: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if node is GeometryInstance3D:
		if enabled:
			var material := StandardMaterial3D.new()
			material.albedo_color = Color.WHITE
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			node.material_overlay = material
		else:
			node.material_overlay = null
	for child in node.get_children():
		_set_flash(child, enabled)


func _particles(location: Vector3, heavy: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var particles := GPUParticles3D.new()
	player.game.add_child(particles)
	particles.global_position = location
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = 18 if heavy else 10
	particles.lifetime = 0.38
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3.UP
	material.spread = 65.0
	material.initial_velocity_min = 1.3
	material.initial_velocity_max = 3.2 if heavy else 2.4
	material.gravity = Vector3(0, -6.0, 0)
	material.scale_min = 0.03
	material.scale_max = 0.09
	material.color = Color(1.0, 0.85, 0.58, 0.8)
	particles.process_material = material
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	particles.draw_pass_1 = mesh
	particles.emitting = true
	get_tree().create_timer(1.0).timeout.connect(particles.queue_free)


func _add_animations() -> void:
	var library := AnimationLibrary.new()
	var names := ["Jab", "Cross", "Hook", "Charged"]
	var sources := ["Punch_Jab", "Punch_Cross", "Melee_Hook", "Melee_Hook"]
	var contacts := [0.20, 0.26, 0.28, 0.424]
	var whooshes := [0.12, 0.18, 0.20, 0.34]
	for i in names.size():
		var clip: Animation = animation.get_animation("locomotion/" + sources[i]).duplicate(true)
		if names[i] == "Charged":
			for track in clip.get_track_count():
				for key in range(clip.track_get_key_count(track) - 1, -1, -1):
					var time := clip.track_get_key_time(track, key)
					var retimed := time * 1.8 if time <= 0.2 else (0.36 + (time - 0.2) * 0.8 if time <= 0.28 else 0.424 + (time - 0.28) * 1.2)
					clip.track_set_key_time(track, key, retimed)
			clip.length = 0.424 + (clip.length - 0.28) * 1.2
		var events := clip.add_track(Animation.TYPE_METHOD)
		clip.track_set_path(events, animation.get_node(animation.root_node).get_path_to(self))
		clip.track_insert_key(events, contacts[i], {"method": "_contact", "args": []})
		clip.track_insert_key(events, whooshes[i], {"method": "_whoosh", "args": []})
		library.add_animation(names[i], clip)
	animation.add_animation_library("combat", library)
