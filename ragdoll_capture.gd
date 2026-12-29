extends SkeletonModifier3D

var ragdoll: Node3D


func _process_modification() -> void:
	var skeleton := get_skeleton()
	for i in skeleton.get_bone_count():
		ragdoll.poses[i] = skeleton.global_transform * skeleton.get_bone_global_pose(i)
	ragdoll.ready_to_apply = true
