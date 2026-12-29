extends Node

const CHUNK_SIZE := 64.0
const RADIUS := 1
const ORIGIN_LIMIT := 256.0
const SEED := 19770217
const WORLD = preload("res://world_assets.gd")
const NAVIGATION = preload("res://navigation_builder.gd")

var game: Node3D
var base_block: Node3D
var origin := Vector3.ZERO
var chunks := {}
var chunk_people := {}
var memories := {}
var desired := {}
var waiting: Array[Vector2i] = []
var worker: Thread
var worker_key := Vector2i.ZERO
var update_time := 0.0


func setup(owner_game: Node3D, original_block: Node3D) -> void:
	game = owner_game
	base_block = original_block


func _process(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	update_time -= delta
	if update_time <= 0.0:
		update_time = 0.35
		_recenter()
		_update_desired()
	if worker and not worker.is_alive():
		var data: Dictionary = worker.wait_to_finish()
		worker = null
		if desired.has(worker_key) and not chunks.has(worker_key):
			_create_chunk(data)
	if worker == null:
		while not waiting.is_empty():
			var key: Vector2i = waiting.pop_front()
			if desired.has(key) and not chunks.has(key):
				worker_key = key
				worker = Thread.new()
				var error := worker.start(_generate.bind(key))
				if error != OK:
					push_error("Could not start city generation thread: %s" % error)
					worker = null
				break


func _exit_tree() -> void:
	if worker:
		worker.wait_to_finish()


func _key_for(pos: Vector3) -> Vector2i:
	return Vector2i(floori((pos.x + CHUNK_SIZE * 0.5) / CHUNK_SIZE), floori((pos.z + CHUNK_SIZE * 0.5) / CHUNK_SIZE))


func _update_desired() -> void:
	var center := _key_for(game.player.global_position + origin)
	var next := {}
	for x in range(center.x - RADIUS, center.x + RADIUS + 1):
		for z in range(center.y - RADIUS, center.y + RADIUS + 1):
			var key := Vector2i(x, z)
			if key == Vector2i.ZERO:
				continue
			next[key] = true
			if not chunks.has(key) and not waiting.has(key) and (worker == null or worker_key != key):
				waiting.append(key)
	desired = next
	var ahead: Vector3 = game.player.global_position + origin + game.player.velocity * 1.5
	waiting.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var a_pos := Vector2(a.x * CHUNK_SIZE, a.y * CHUNK_SIZE)
		var b_pos := Vector2(b.x * CHUNK_SIZE, b.y * CHUNK_SIZE)
		var goal := Vector2(ahead.x, ahead.z)
		return a_pos.distance_squared_to(goal) < b_pos.distance_squared_to(goal)
	)
	for key in chunks.keys():
		if not desired.has(key) and not _chunk_visible(key):
			_remove_chunk(key)


func _chunk_visible(key: Vector2i) -> bool:
	var camera: Camera3D = game.player.camera
	var center: Vector3 = chunks[key].global_position
	for offset in [Vector3(0, 3, 0), Vector3(-32, 3, -32), Vector3(-32, 3, 32), Vector3(32, 3, -32), Vector3(32, 3, 32)]:
		if camera.is_position_in_frustum(center + offset):
			return true
	for npc in chunk_people.get(key, []):
		if is_instance_valid(npc) and camera.is_position_in_frustum(npc.global_position + Vector3.UP):
			return true
	return false


func _generate(key: Vector2i) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = SEED + key.x * 73856093 + key.y * 19349663
	var kind := random.randi_range(0, 4)
	var buildings: Array = []
	var trees: Array = []
	for x in [-20.0, 20.0]:
		for z in [-20.0, 20.0]:
			if kind == 2 or (kind == 3 and z > 0):
				trees.append(Vector3(x, 0.05, z))
			elif kind == 1 and x > 0 and z > 0:
				trees.append(Vector3(x, 0.05, z))
			else:
				buildings.append({"position": Vector3(x, 0, z), "model": ["a", "b", "c", "d"][random.randi_range(0, 3)]})
	var crowd: Array = []
	for i in 7:
		var side := -1.0 if i % 2 == 0 else 1.0
		crowd.append(Vector3(random.randf_range(-27.0, 27.0), 0.05, side * random.randf_range(6.0, 8.0)))
	return {"key": key, "kind": kind, "buildings": buildings, "trees": trees, "crowd": crowd}


func _create_chunk(data: Dictionary) -> void:
	var key: Vector2i = data.key
	var chunk := Node3D.new()
	game.add_child(chunk)
	chunk.position = Vector3(key.x * CHUNK_SIZE, 0, key.y * CHUNK_SIZE) - origin
	chunks[key] = chunk
	var kind: int = data.kind
	var ground := Color(0.52, 0.66, 0.39) if kind == 2 else (Color(0.82, 0.74, 0.54) if kind == 3 else Color(0.73, 0.7, 0.63))
	game._box(chunk, Vector3(64, 0.4, 64), Vector3(0, -0.3, 0), ground, true)
	game._box(chunk, Vector3(64, 0.05, 8), Vector3(0, -0.055, 0), Color(0.2, 0.22, 0.25), false, true)
	game._box(chunk, Vector3(8, 0.055, 64), Vector3(0, -0.05, 0), Color(0.2, 0.22, 0.25), false, true)
	for i in range(-4, 5):
		game._box(chunk, Vector3(2.4, 0.02, 0.12), Vector3(i * 7.0, 0.0, 0), Color(0.94, 0.82, 0.45))
		game._box(chunk, Vector3(0.12, 0.02, 2.4), Vector3(0, 0.0, i * 7.0), Color(0.94, 0.82, 0.45))
	for entry in data.buildings:
		var yaw := PI if entry.position.z < 0.0 else 0.0
		WORLD.add_solid(chunk, "res://assets/preview/city/building-%s.glb" % entry.model, entry.position, Vector3(8.0, 4.6, 5.3), yaw)
	for position in data.trees:
		WORLD.add_solid(chunk, "res://assets/preview/nature/tree_palm.glb", position, Vector3.ONE * 3.0)
	if kind == 3:
		game._box(chunk, Vector3(25, 0.08, 12), Vector3(19, -0.04, 25), Color(0.2, 0.58, 0.7), false, true)
	var seat: Node3D = game.add_seat(chunk, Vector3(10, 0.05, 8), ["bench", "cafe", "bench", "bus stop", "barber"][kind])
	NAVIGATION.build(chunk)
	var people: Array = []
	for i in data.crowd.size():
		var id := _person_id(key, i)
		var npc: CharacterBody3D = game.spawn_pedestrian(chunk.global_position + data.crowd[i], id)
		if memories.has(id):
			npc.restore_memory(memories[id])
		people.append(npc)
	if not people.is_empty() and not people[0].fighting:
		people[0].sit_at(seat, 0)
	chunk_people[key] = people


func _remove_chunk(key: Vector2i) -> void:
	for npc in chunk_people.get(key, []):
		if is_instance_valid(npc):
			memories[npc.person_id] = npc.remember()
			game.pedestrians.erase(npc)
			npc.queue_free()
	chunk_people.erase(key)
	chunks[key].queue_free()
	chunks.erase(key)


func _person_id(key: Vector2i, index: int) -> int:
	return int(hash("%d:%d:%d:%d" % [SEED, key.x, key.y, index]) & 0x7fffffff) + 1


func _recenter() -> void:
	var pos: Vector3 = game.player.global_position
	if absf(pos.x) < ORIGIN_LIMIT and absf(pos.z) < ORIGIN_LIMIT:
		return
	var shift := Vector3(roundf(pos.x / CHUNK_SIZE) * CHUNK_SIZE, 0, roundf(pos.z / CHUNK_SIZE) * CHUNK_SIZE)
	origin += shift
	game.player.global_position -= shift
	game.player.pivot.global_position -= shift
	base_block.global_position -= shift
	game.police.response.global_position -= shift
	game.police.last_seen -= shift
	for chunk in chunks.values():
		chunk.global_position -= shift
	for npc in game.pedestrians:
		if is_instance_valid(npc):
			npc.global_position -= shift
			npc.shift_origin(shift)
