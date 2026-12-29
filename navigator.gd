extends RefCounted

## Path following without a NavigationAgent: repaths a few times a second and
## only while somebody actually chases, flees or walks back to the sidewalk.

const REPATH := 0.4

var map: RID
var path := PackedVector3Array()
var index := 0
var age := 99.0
var goal := Vector3.INF


func clear() -> void:
	path.clear()
	goal = Vector3.INF
	age = 99.0


## Horizontal unit direction towards `target`, or zero when it is reached.
func direction(from: Vector3, target: Vector3, delta: float, reach: float = 0.4) -> Vector3:
	var offset := target - from
	offset.y = 0.0
	if offset.length() < reach:
		return Vector3.ZERO
	age += delta
	if age > REPATH and (goal.distance_squared_to(target) > 0.25 or age > 3.0):
		age = 0.0
		goal = target
		index = 1
		path.clear()
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			path = NavigationServer3D.map_get_path(map, from, target, true)
	while index < path.size():
		var step := path[index] - from
		step.y = 0.0
		if step.length() > 0.45:
			return step.normalized()
		index += 1
	return offset.normalized()
