extends Node3D

const PlayerScript = preload("res://player.gd")
const PedestrianScene = preload("res://pedestrian.tscn")
const WorldAssets = preload("res://world_assets.gd")
const CityStream = preload("res://city_stream.gd")
const SeatScript = preload("res://seat.gd")
const PoliceScript = preload("res://police.gd")
const HudScript = preload("res://hud.gd")
const NavigationBuilder = preload("res://navigation_builder.gd")

var player: CharacterBody3D
var pedestrians: Array[CharacterBody3D] = []
var dialogue: Dictionary
var hud: CanvasLayer
var world_environment: WorldEnvironment
var mouse_sensitivity := 0.003
var rng := RandomNumberGenerator.new()
var last_lines := {}
var debug_npcs := false
var next_attack_at := 0
var city: Node
var base_block: Node3D
var police: Node3D
var incident_id := 0
var speech_bubble: Label3D
var speech_actor: Node3D
var speech_time := 0.0
var pending_reply: Dictionary = {}


func _ready() -> void:
	rng.randomize()
	var file := FileAccess.open("res://dialogue.json", FileAccess.READ)
	if file == null:
		push_error("Cannot open dialogue.json")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Invalid dialogue.json")
		return
	dialogue = parsed
	_make_world()
	base_block = Node3D.new()
	add_child(base_block)
	for node in get_children():
		if node != base_block and node is Node3D and not node is DirectionalLight3D and not node is WorldEnvironment:
			node.reparent(base_block, true)
	_make_ui()
	player = PlayerScript.new()
	player.game = self
	add_child(player)
	player.global_position = Vector3(0, 0.05, 2)
	police = PoliceScript.new()
	police.setup(self)
	add_child(police)
	speech_bubble = Label3D.new()
	speech_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	speech_bubble.font_size = 35
	speech_bubble.outline_size = 7
	speech_bubble.no_depth_test = true
	speech_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech_bubble.width = 380
	speech_bubble.visible = false
	add_child(speech_bubble)
	for i in range(60):
		var side := -1.0 if i / 30 == 0 else 1.0
		var lane := 4.7 + float((i / 10) % 3) * 1.4
		spawn_pedestrian(Vector3(-22.5 + (i % 10) * 5.0, 0.05, side * lane), i + 1)
	var seats := []
	for item in [
		{"pos": Vector3(-9, 0.05, 7.6), "kind": "bench"},
		{"pos": Vector3(-1, 0.05, 7.6), "kind": "bus stop"},
		{"pos": Vector3(7, 0.05, 7.6), "kind": "cafe"},
		{"pos": Vector3(15, 0.05, 7.6), "kind": "barber"}
	]:
		seats.append(add_seat(base_block, item.pos, item.kind))
	NavigationBuilder.build(base_block)
	for i in seats.size():
		pedestrians[i].sit_at(seats[i], 0)
	city = CityStream.new()
	city.setup(self, base_block)
	add_child(city)


func spawn_pedestrian(position: Vector3, id: int) -> CharacterBody3D:
	var npc: CharacterBody3D = PedestrianScene.instantiate()
	npc.game = self
	npc.person_id = id
	add_child(npc)
	npc.global_position = position
	npc.set_route_origin(position)
	pedestrians.append(npc)
	return npc


func add_seat(parent: Node3D, pos: Vector3, seat_kind: String) -> Node3D:
	var seat := SeatScript.new()
	seat.kind = seat_kind
	parent.add_child(seat)
	seat.position = pos
	return seat


func nearest_seat(actor: Node3D, maximum: float = 3.0) -> Node3D:
	var best: Node3D
	var distance := maximum
	for seat in get_tree().get_nodes_in_group("seats"):
		if seat.available_slot() < 0:
			continue
		var current: float = actor.global_position.distance_to(seat.global_position)
		if current < distance:
			best = seat
			distance = current
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		debug_npcs = not debug_npcs


func _process(delta: float) -> void:
	if not is_instance_valid(speech_bubble):
		return
	speech_time = maxf(0.0, speech_time - delta)
	if not pending_reply.is_empty() and speech_time <= 1.9:
		var reply := pending_reply
		pending_reply = {}
		if is_instance_valid(reply.actor):
			_show_line(reply.speaker, reply.text, reply.actor)
	speech_bubble.visible = speech_time > 0.0 and is_instance_valid(speech_actor)
	if speech_bubble.visible:
		speech_bubble.global_position = speech_actor.global_position + Vector3.UP * 2.6


func request_attack(_npc: CharacterBody3D) -> bool:
	var now := Time.get_ticks_msec()
	if now < next_attack_at:
		return false
	next_attack_at = now + 650
	return true


func notify_violence(source: CharacterBody3D) -> void:
	incident_id += 1
	for npc in pedestrians:
		if is_instance_valid(npc):
			npc.witness_fight(source)


func recruit_friend(source: CharacterBody3D) -> void:
	var closest: CharacterBody3D
	var best := 12.0
	for npc in pedestrians:
		if npc == source or npc.knocked_out or npc.fighting:
			continue
		var distance: float = npc.global_position.distance_to(source.global_position)
		if distance < best:
			closest = npc
			best = distance
	if closest:
		closest.leave_seat()
		closest.fighting = true
	source.fighting = true


func say(speaker: String, line: String, actor: Node3D = null) -> void:
	if is_instance_valid(actor) and actor != player and speech_actor == player and speech_time > 1.9:
		pending_reply = {"speaker": speaker, "text": line, "actor": actor}
		return
	pending_reply = {}
	_show_line(speaker, line, actor)


func _show_line(speaker: String, line: String, actor: Node3D) -> void:
	speech_actor = actor
	speech_time = 3.5 if is_instance_valid(actor) else 0.0
	if is_instance_valid(actor) and is_instance_valid(speech_bubble):
		speech_bubble.text = line
	if is_instance_valid(hud):
		hud.say(speaker, line)


func line(category: String) -> String:
	var choices: Array = dialogue.get(category, [])
	if choices.is_empty():
		push_error("Missing dialogue category: " + category)
		return "..."
	var selected := rng.randi_range(0, choices.size() - 1)
	if choices.size() > 1 and selected == last_lines.get(category, -1):
		selected = (selected + rng.randi_range(1, choices.size() - 1)) % choices.size()
	last_lines[category] = selected
	return str(choices[selected])


func target_in_front(max_distance: float = 2.8) -> CharacterBody3D:
	var best: CharacterBody3D
	var best_score := -2.0
	var forward: Vector3 = -player.camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var candidates: Array = pedestrians.duplicate()
	if is_instance_valid(police):
		candidates.append_array(police.officers)
	for npc in candidates:
		if not is_instance_valid(npc) or npc.knocked_out:
			continue
		var offset: Vector3 = npc.global_position - player.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > max_distance or distance < 0.01:
			continue
		var facing := forward.dot(offset.normalized())
		var score := facing - distance * 0.08
		if facing > 0.35 and score > best_score:
			best = npc
			best_score = score
	return best


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, solid: bool = false, ragdoll_surface: bool = false) -> void:
	var root: Node3D
	if solid:
		root = StaticBody3D.new()
	else:
		root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	root.add_child(mesh)
	if solid:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		root.add_child(collider)
	elif ragdoll_surface:
		var surface := StaticBody3D.new()
		surface.collision_layer = 2
		surface.collision_mask = 0
		root.add_child(surface)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		surface.add_child(collider)


func _make_world() -> void:
	var env := WorldEnvironment.new()
	world_environment = env
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := PhysicalSkyMaterial.new()
	sky_material.turbidity = 5.0
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.85
	environment.ssao_enabled = true
	environment.ssao_intensity = 1.1
	environment.glow_enabled = true
	environment.glow_intensity = 0.12
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.72, 0.64, 0.56)
	environment.fog_density = 0.012
	env.environment = environment
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -35, 0)
	sun.light_color = Color(1.0, 0.82, 0.67)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.light_angular_distance = 3.0
	add_child(sun)
	_box(self, Vector3(64, 0.4, 64), Vector3(0, -0.3, 0), Color(0.76, 0.7, 0.52), true)
	_box(self, Vector3(55, 0.08, 8), Vector3(0, -0.06, 0), Color(0.2, 0.22, 0.25), false, true)
	for side in [-1, 1]:
		_box(self, Vector3(55, 0.15, 4), Vector3(0, 0, side * 6), Color(0.75, 0.73, 0.69), false, true)
		for i in range(6):
			_box(self, Vector3(0.06, 0.02, 4), Vector3(-25 + i * 10, 0.09, side * 6), Color(0.56, 0.55, 0.53))
	for x in range(-24, 25, 6):
		_box(self, Vector3(2.4, 0.02, 0.12), Vector3(x, 0.0, 0), Color(0.94, 0.82, 0.45))
	for i in range(7):
		_box(self, Vector3(0.8, 0.03, 1), Vector3(-17 + i * 0.95, 0.01, 0), Color(0.95, 0.95, 0.89))
	for i in range(5):
		var x := -20.0 + i * 10.0
		WorldAssets.add_solid(self, "res://assets/preview/city/building-%s.glb" % ["a", "b", "c", "d", "a"][i], Vector3(x, 0, -11), Vector3(10, 4.6, 5.3), PI)
		WorldAssets.add_solid(self, "res://assets/preview/nature/tree_palm.glb", Vector3(x + 4.5, 0.05, 8.5), Vector3.ONE * 3.0)
	var station_sign := Label3D.new()
	station_sign.text = "COAST POLICE"
	station_sign.font_size = 60
	station_sign.modulate = Color(0.12, 0.18, 0.25)
	station_sign.position = Vector3(-20, 3.3, -8.1)
	add_child(station_sign)
	WorldAssets.add_solid(self, "res://assets/preview/cars/sedan.glb", Vector3(7, 0.05, 2.3), Vector3.ONE * 1.55, PI / 2.0)
	WorldAssets.add_solid(self, "res://assets/preview/cars/sedan-sports.glb", Vector3(-12, 0.05, -2.3), Vector3.ONE * 1.55, PI / 2.0)
	WorldAssets.add_solid(self, "res://assets/preview/roads/traffic-light.glb", Vector3(-17, 0.05, 4.1), Vector3.ONE * 4.5)
	_box(self, Vector3(64, 0.1, 14), Vector3(0, -0.02, 22), Color(0.2, 0.62, 0.76), false, true)
	for side in [-1, 1]:
		_box(self, Vector3(0.3, 4, 0.3), Vector3(26 * side, 2, 0), Color(0.35, 0.38, 0.4), true)


func _make_ui() -> void:
	hud = HudScript.new()
	hud.setup(self)
	add_child(hud)
