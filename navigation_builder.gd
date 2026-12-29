extends RefCounted

const HALF_SIZE := 32.0
const CELL_SIZE := 4.0
const CELLS := 16
const AGENT_CLEARANCE := 0.45


static func build(root: Node3D) -> NavigationRegion3D:
	var obstacles: Array[AABB] = []
	_collect_obstacles(root, root, obstacles)
	var vertices := PackedVector3Array()
	for x in range(CELLS + 1):
		for z in range(CELLS + 1):
			vertices.append(Vector3(-HALF_SIZE + x * CELL_SIZE, 0, -HALF_SIZE + z * CELL_SIZE))
	var mesh := NavigationMesh.new()
	mesh.vertices = vertices
	for x in CELLS:
		for z in CELLS:
			var start := Vector2(-HALF_SIZE + x * CELL_SIZE, -HALF_SIZE + z * CELL_SIZE)
			var cell := Rect2(start, Vector2.ONE * CELL_SIZE)
			var blocked := false
			for obstacle in obstacles:
				var rect := Rect2(Vector2(obstacle.position.x, obstacle.position.z), Vector2(obstacle.size.x, obstacle.size.z)).grow(AGENT_CLEARANCE)
				if cell.intersects(rect):
					blocked = true
					break
			if not blocked:
				var i := x * (CELLS + 1) + z
				mesh.add_polygon(PackedInt32Array([i, i + 1, i + CELLS + 2, i + CELLS + 1]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	root.add_child(region)
	return region


static func _collect_obstacles(node: Node, root: Node3D, result: Array[AABB]) -> void:
	if node is StaticBody3D and node.is_in_group("world_props"):
		for child in node.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var box: BoxShape3D = child.shape
				var transform: Transform3D = root.global_transform.affine_inverse() * node.global_transform * child.transform
				var bounds: AABB = transform * AABB(-box.size * 0.5, box.size)
				if bounds.end.y > 0.4 and bounds.position.y < 1.8:
					result.append(bounds)
	for child in node.get_children():
		_collect_obstacles(child, root, result)
