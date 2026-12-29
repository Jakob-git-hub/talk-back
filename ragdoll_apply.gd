extends SkeletonModifier3D

var ragdoll: Node3D


func _process_modification() -> void:
	if not is_instance_valid(ragdoll) or not ragdoll.ready_to_apply:
		return
	var skeleton := get_skeleton()
	var inverse_rotation := skeleton.global_basis.orthonormalized().inverse()
	for i in skeleton.get_bone_count():
		var world_pose: Transform3D = ragdoll.poses[i]
		var local_pose := Transform3D(inverse_rotation * world_pose.basis, skeleton.to_local(world_pose.origin))
		skeleton.set_bone_global_pose(i, local_pose)
