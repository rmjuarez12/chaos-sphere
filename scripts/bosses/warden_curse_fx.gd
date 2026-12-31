class_name WardenCurseFx
extends Node3D
## The curse of the Chaos Ball as it takes the Warden: rings of light around it that turn
## every which way and close in, until they are as small as a Sphere. Only a picture.

const RINGS: int = 5
const COLOR := Color(0.72, 0.3, 1.0)

var _rings: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	for i: int in RINGS:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var torus := TorusMesh.new()
		torus.inner_radius = 0.93
		torus.outer_radius = 1.0
		torus.rings = 48
		torus.ring_segments = 6
		torus.material = material
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_rings.append(ring)
		_materials.append(material)
	hide()


## `share`: 0 = just there, 1 = closed, at `radius` around `middle`. One after the other.
func close_in(middle: Vector3, share: float, radius: float, time: float) -> void:
	show()
	position = middle
	for i: int in RINGS:
		var own: float = clampf(share * 1.6 - 0.15 * i, 0.0, 1.0)
		var size: float = lerpf(radius * 4.5, radius, smoothstep(0.0, 1.0, own))
		var axis: Vector3 = Vector3(sin(i * 2.1), 0.6 * cos(i * 1.3), cos(i * 2.1)).normalized()
		_rings[i].basis = (Basis(axis, time * (2.2 + 0.5 * i) * (1.0 if i % 2 == 0 else -1.0)) * Basis(Vector3.RIGHT, 0.6 * i)).scaled(Vector3.ONE * size)
		_materials[i].albedo_color = Color(COLOR.lerp(Color.WHITE, 0.25 * (i % 3)), 0.9 * smoothstep(0.0, 0.25, own))
