class_name BladeAura
extends MeshInstance3D
## Power around a blade that runs along local +Z: a cone, sharp in front of its tip and wide
## around its hilt, as wide as what it can hit. It's only there while it's strong. Child of
## the blade.

const SHADER: Shader = preload("res://shaders/blade_aura.gdshader")
const STEPS_AROUND: int = 48
const STEPS_ALONG: int = 56

## All of them look the same.
static var _paint: ShaderMaterial

## 0 = gone, 1 = all there.
var strength: float = 0.0:
	set(value):
		strength = value
		visible = value > 0.01
		set_instance_shader_parameter(&"strength", value)

var _shape := Vector3.ZERO


func _init() -> void:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = SHADER
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strength = 0.0


## `radius`: where it's widest; `from` and `to`: where it ends and begins along the blade.
func set_shape(radius: float, from: float, to: float) -> void:
	if _shape == Vector3(radius, from, to):
		return
	_shape = Vector3(radius, from, to)
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for along: int in STEPS_ALONG + 1:
		# Closer together at its nose.
		var share: float = pow(float(along) / STEPS_ALONG, 1.6)
		var size: float = radius * share
		for around: int in STEPS_AROUND + 1:
			var angle: float = TAU * around / STEPS_AROUND
			vertices.append(Vector3(cos(angle) * size, sin(angle) * size, lerpf(to, from, share)))
			uvs.append(Vector2(float(around) / STEPS_AROUND, share))
	for along: int in STEPS_ALONG:
		for around: int in STEPS_AROUND:
			var at: int = along * (STEPS_AROUND + 1) + around
			indices.append_array([at, at + 1, at + STEPS_AROUND + 1, at + 1, at + STEPS_AROUND + 2, at + STEPS_AROUND + 1])
	var slope: float = radius / (to - from)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in vertices.size():
		tool.set_uv(uvs[i])
		tool.set_normal(Vector3(cos(uvs[i].x * TAU), sin(uvs[i].x * TAU), slope).normalized())
		tool.add_vertex(vertices[i])
	for index: int in indices:
		tool.add_index(index)
	mesh = tool.commit()
