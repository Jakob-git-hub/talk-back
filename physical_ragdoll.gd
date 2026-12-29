extends RefCounted

const SIMULATED := [
	"Body", "Hips", "Abdomen", "Torso", "Neck", "Head",
	"Shoulder.L", "UpperArm.L", "LowerArm.L", "Fist.L",
	"Shoulder.R", "UpperArm.R", "LowerArm.R", "Fist.R",
	"UpperLeg.L", "LowerLeg.L", "UpperLeg.R", "LowerLeg.R"
]


static func create(skeleton: Skeleton3D, actor: PhysicsBody3D) -> PhysicalBoneSimulator3D:
	var simulator := PhysicalBoneSimulator3D.new()
	skeleton.add_child(simulator)
	var bodies := {}
	var model_scale := skeleton.global_basis.get_scale().x
	for name in SIMULATED:
		var id := skeleton.find_bone(name)
		if id < 0:
			push_error("Missing ragdoll bone: " + name)
			continue
		var child := -1
		var longest := 0.0
		for candidate in skeleton.get_bone_children(id):
			var length := skeleton.get_bone_rest(candidate).origin.length()
			if length > longest:
				longest = length
				child = candidate
		if child < 0 or longest < 0.0001:
			continue
		var direction := skeleton.get_bone_rest(child).origin
		var up := Vector3.UP
		if up.cross(direction).length_squared() < 0.000000001:
			up = Vector3.FORWARD
		var orientation := Basis.looking_at(direction, up)
		var half := longest * 0.5
		var physical := PhysicalBone3D.new()
		physical.name = "Physical_" + name
		physical.body_offset = Transform3D(orientation, orientation * Vector3(0, 0, -half))
		physical.joint_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0, half))
		var shape := CapsuleShape3D.new()
		var minimum_radius := 0.16 if name in ["Body", "Torso", "Head"] else 0.1
		shape.radius = maxf(minimum_radius, half * model_scale * 0.35)
		shape.height = maxf(shape.radius * 2.0, longest * model_scale)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.rotation.x = PI * 0.5
		physical.add_child(collision)
		simulator.add_child(physical)
		physical.set("bone_name", name)
		physical.collision_layer = 5
		physical.collision_mask = 7
		if name != "Body":
			physical.joint_type = PhysicalBone3D.JOINT_TYPE_PIN
		physical.add_collision_exception_with(actor)
		var ancestor := skeleton.get_bone_parent(id)
		while ancestor >= 0:
			if bodies.has(ancestor):
				physical.add_collision_exception_with(bodies[ancestor])
				break
			ancestor = skeleton.get_bone_parent(ancestor)
		bodies[id] = physical
	return simulator
