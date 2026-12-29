@tool
class_name ClockPendulum
extends StagePiece
## Clock that hovers above a path, with a heavy pendulum that swings from side to side
## across it, always at the same rhythm. It knocks the ball aside, but doesn't hurt. The
## way past it is on the side it has just left.
## Origin: on the floor, below the clock. The path runs along local Z, the pendulum
## swings along local X.

const SPIN_DEGREES: float = 540.0

@export_group("Shape")
## Of the brass weight.
@export_range(0.3, 5.0, 0.05, "suffix:m") var weight_radius: float = 0.9:
	set(value):
		weight_radius = value
		queue_rebuild()
@export_range(0.2, 5.0, 0.05, "suffix:m") var weight_thickness: float = 0.7:
	set(value):
		weight_thickness = value
		queue_rebuild()
## Above the floor, when it's at its lowest.
@export_range(0.0, 3.0, 0.05, "suffix:m") var clearance: float = 0.25:
	set(value):
		clearance = value
		queue_rebuild()
## Bottom of the clock, above the floor.
@export_range(3.0, 40.0, 0.1, "suffix:m") var hang_height: float = 8.0:
	set(value):
		hang_height = value
		queue_rebuild()
@export_range(1.0, 20.0, 0.1, "suffix:m") var clock_width: float = 3.0:
	set(value):
		clock_width = value
		queue_rebuild()

@export_group("Swing")
@export_range(0.0, 80.0, 0.5, "suffix:°") var swing_degrees: float = 28.0
## Time there and back.
@export_range(0.5, 20.0, 0.05, "suffix:s") var period: float = 4.0
## How far into the swing it starts (0 to 1), so that neighbours can alternate.
@export_range(0.0, 1.0, 0.01) var start_share: float = 0.0

@export_group("Look")
@export var trim_material: Material = preload("res://materials/stages/clock_brass.tres")
@export var roof_material: Material = preload("res://materials/stages/clock_roof.tres")
@export var face_material: Material = preload("res://materials/stages/clock_face.tres")
@export var copper_material: Material = preload("res://materials/stages/clock_copper.tres")
@export var iron_material: Material = preload("res://materials/stages/clock_iron.tres")

@export_group("Sound")
## Each time it swings by. Swap for any AudioStream, or clear it for none.
@export var swing_sound: AudioStream = preload("res://assets/audio/log_swing.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var swing_volume_db: float = -14.0

var _time: float = 0.0
var _propellers: Array[Node3D] = []

@onready var _pendulum: AnimatableBody3D = $Pendulum
@onready var _weight_shape: CollisionShape3D = $Pendulum/WeightShape
@onready var _rod_shape: CollisionShape3D = $Pendulum/RodShape
@onready var _mesh: MeshInstance3D = $Pendulum/Mesh
@onready var _sound_player: AudioStreamPlayer3D = $Pendulum/Sound


func _ready() -> void:
	super()
	_time = start_share * period
	_pendulum.transform = _get_pose()
	set_physics_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		for propeller: Node3D in _propellers:
			propeller.rotate_y(deg_to_rad(SPIN_DEGREES) * delta)


func _physics_process(delta: float) -> void:
	var before: float = get_offset()
	_time = fmod(_time + delta, period)
	_pendulum.transform = _get_pose()
	if swing_sound != null and signf(before) != signf(get_offset()):
		_sound_player.stream = swing_sound
		_sound_player.volume_db = swing_volume_db
		_sound_player.play()


## How far to the right (local X) of the middle the weight is, now or in a while.
func get_offset(seconds_ahead: float = 0.0) -> float:
	return sin(_get_angle(_time + seconds_ahead)) * _rod_length()


func _get_angle(time: float) -> float:
	return deg_to_rad(swing_degrees) * sin(TAU * time / period)


## The body's origin is where it hangs.
func _get_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, _get_angle(_time)), Vector3.UP * hang_height)


## From where it hangs to the middle of the weight.
func _rod_length() -> float:
	return hang_height - clearance - weight_radius


func _build() -> void:
	_build_clock()
	_build_pendulum()


## A small clock house with a face on both sides, held up by two propellers.
func _build_clock() -> void:
	_propellers.clear()
	var deep: float = clock_width * 0.6
	var tall: float = clock_width * 1.1
	var middle: float = hang_height + 0.2 + tall * 0.5
	_quiet(_add_box(Vector3(clock_width, tall, deep), Transform3D(Basis.IDENTITY, Vector3.UP * middle))) \
		.set_instance_shader_parameter(&"windows", 0.0)
	for at: float in [hang_height + 0.1, hang_height + 0.2 + tall]:
		_quiet(_add_box(Vector3(clock_width + 0.4, 0.25, deep + 0.4), Transform3D(Basis.IDENTITY, Vector3.UP * at), trim_material))
	for side: float in [-1.0, 1.0]:
		var out := Vector3(0.0, 0.0, side)
		var pose := Transform3D(Basis(Vector3.UP.cross(out), out, Vector3.DOWN), out * deep * 0.5 + Vector3.UP * middle)
		_quiet(_add_cylinder(clock_width * 0.42, 0.3, pose, face_material))
	var roof := PrismMesh.new()
	roof.size = Vector3(clock_width + 0.9, clock_width * 0.6, deep + 0.8)
	roof.material = roof_material
	var roof_height: float = hang_height + 0.3 + tall + roof.size.y * 0.5
	_quiet(_add_shape_and_mesh(MeshBuilder.create_convex_shape(roof), roof, Transform3D(Basis.IDENTITY, Vector3.UP * roof_height)))
	for side: float in [-1.0, 1.0]:
		var hub := Vector3(side * clock_width * 1.05, middle, 0.0)
		_quiet(_add_box(Vector3(clock_width * 0.6, 0.18, 0.25), Transform3D(Basis.IDENTITY, hub - Vector3(side * clock_width * 0.3, 0.0, 0.0)), iron_material))
		_quiet(_add_cylinder(0.22, 0.9, Transform3D(Basis.IDENTITY, hub), copper_material))
		var propeller := Node3D.new()
		propeller.position = hub + Vector3.UP * 0.5
		_add_generated(propeller)
		_propellers.append(propeller)
		# Too fast to slip through: the whole circle is solid.
		var circle := CylinderShape3D.new()
		circle.radius = clock_width * 0.375
		circle.height = 0.2
		var solid := CollisionShape3D.new()
		solid.shape = circle
		solid.position = propeller.position
		_add_generated(solid)
		for turn: float in [0.0, PI * 0.5]:
			var blades := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(clock_width * 0.75, 0.06, 0.28)
			mesh.material = trim_material
			blades.mesh = mesh
			blades.rotation = Vector3(0.0, turn, 0.0)
			propeller.add_child(_quiet(blades))


func _build_pendulum() -> void:
	var reach: float = _rod_length()
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	var weight := CylinderShape3D.new()
	weight.radius = weight_radius
	weight.height = weight_thickness
	_weight_shape.shape = weight
	_weight_shape.transform = Transform3D(flat, Vector3.DOWN * reach)
	var rod := CylinderShape3D.new()
	rod.radius = 0.1
	rod.height = reach
	_rod_shape.shape = rod
	_rod_shape.position = Vector3.DOWN * reach * 0.5
	var mesh := ArrayMesh.new()
	# The weight: a copper disc in a brass rim, with a knob in the middle.
	_join(mesh, copper_material, [[weight_radius * 0.86, weight_thickness * 0.8, Transform3D(flat, Vector3.DOWN * reach)]])
	var rim := TorusMesh.new()
	rim.inner_radius = weight_radius * 0.76
	rim.outer_radius = weight_radius
	rim.rings = 32
	rim.ring_segments = 10
	var brass := SurfaceTool.new()
	brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshBuilder.append(brass, rim, Transform3D(flat.scaled_local(Vector3(1.0, weight_thickness / (weight_radius * 0.24), 1.0)), Vector3.DOWN * reach))
	MeshBuilder.append(brass, _cylinder(weight_radius * 0.3, weight_thickness), Transform3D(flat, Vector3.DOWN * reach))
	brass.set_material(trim_material)
	brass.commit(mesh)
	_join(mesh, iron_material, [[0.1, reach - weight_radius * 0.8, Transform3D(Basis.IDENTITY, Vector3.DOWN * (reach - weight_radius * 0.8) * 0.5)]])
	_mesh.mesh = mesh


## Adds cylinders ([radius, height, pose]) as one surface.
func _join(mesh: ArrayMesh, material: Material, parts: Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in parts:
		MeshBuilder.append(surface, _cylinder(part[0], part[1]), part[2])
	surface.set_material(material)
	surface.commit(mesh)


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 32
	mesh.rings = 1
	return mesh


## Without a shadow: only the pendulum's own one shows where it will be.
func _quiet(part: MeshInstance3D) -> MeshInstance3D:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _default_material() -> Material:
	return preload("res://materials/stages/clock_wall.tres")
