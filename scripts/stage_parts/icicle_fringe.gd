class_name IcicleFringe
extends RefCounted
## Icicles hanging from the lower edges of a floor. Only for looks: the ball
## never touches them.

const SPACING: float = 0.55
const MIN_LENGTH: float = 0.25
const MAX_LENGTH: float = 1.3
const RADIUS: float = 0.17


## For a box of the given size around the origin. The same box always gets the
## same icicles.
static func create(size: Vector3, material: Material) -> MultiMeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = RADIUS
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 0
	cone.cap_top = false
	cone.material = material

	var random := RandomNumberGenerator.new()
	random.seed = hash(size)
	var poses: Array[Transform3D] = []
	var half: Vector3 = size * 0.5
	for side: float in [-1.0, 1.0]:
		for i in int(size.z / SPACING):
			poses.append(_pose(random, Vector3(side * (half.x - RADIUS), -half.y, -half.z + (i + 0.5) * SPACING)))
		for i in int(size.x / SPACING):
			poses.append(_pose(random, Vector3(-half.x + (i + 0.5) * SPACING, -half.y, side * (half.z - RADIUS))))

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = cone
	multimesh.instance_count = poses.size()
	for i in poses.size():
		multimesh.set_instance_transform(i, poses[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	return instance


static func _pose(random: RandomNumberGenerator, at: Vector3) -> Transform3D:
	# Mostly short ones, a few long.
	var length: float = lerpf(MIN_LENGTH, MAX_LENGTH, pow(random.randf(), 2.5))
	var thickness: float = lerpf(0.6, 1.0, random.randf())
	return Transform3D(Basis.from_scale(Vector3(thickness, length, thickness)), at + Vector3.DOWN * length * 0.5)
