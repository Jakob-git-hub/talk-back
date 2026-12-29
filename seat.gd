extends Node3D

const WorldAssets = preload("res://world_assets.gd")

var kind := "bench"
var occupants: Array = [null, null]


func _ready() -> void:
	add_to_group("seats")
	if kind in ["cafe", "barber"]:
		var model := "chairCushion" if kind == "barber" else "chair"
		for x in [-0.55, 0.55]:
			WorldAssets.add_solid(self, "res://assets/preview/furniture/%s.glb" % model, Vector3(x - 0.4, 0, 0.4), Vector3(4.0, 2.0, 4.0))
	else:
		WorldAssets.add_solid(self, "res://assets/preview/furniture/bench.glb", Vector3(-1.0, 0, 0.2), Vector3(5.0, 2.0, 2.0))
	if kind == "bus stop":
		WorldAssets.add_solid(self, "res://assets/preview/city/detail-awning.glb", Vector3(-1.2, 2.15, -0.5), Vector3(4.0, 2.0, 3.0))
	if kind != "bench":
		var sign := Label3D.new()
		sign.text = {"cafe": "CAFE", "barber": "BARBER", "bus stop": "BUS STOP"}[kind]
		sign.position = Vector3(0, 2.05, -0.65)
		sign.font_size = 30
		sign.outline_size = 5
		add_child(sign)


func available_slot() -> int:
	for i in occupants.size():
		if not is_instance_valid(occupants[i]):
			occupants[i] = null
			return i
	return -1


func occupy(actor: Node3D, slot: int) -> bool:
	if slot < 0 or slot >= occupants.size() or is_instance_valid(occupants[slot]):
		return false
	occupants[slot] = actor
	return true


func release(actor: Node3D) -> void:
	for i in occupants.size():
		if occupants[i] == actor:
			occupants[i] = null


func slot_position(slot: int) -> Vector3:
	return to_global(Vector3(-0.55 if slot == 0 else 0.55, 0.05, 0.0))


func exit_position() -> Vector3:
	return to_global(Vector3(0, 0.05, 1.6))


func neighbor(actor: Node3D) -> Node3D:
	for occupant in occupants:
		if is_instance_valid(occupant) and occupant != actor:
			return occupant
	return null
