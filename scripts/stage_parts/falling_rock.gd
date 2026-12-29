@tool
class_name FallingRock
extends FallingIcicle
## Boulder that crashes down from the roof of a cave in front of the ball: like a
## FallingIcicle, a shadow shows where it will land.

func _build_spikes() -> void:
	var outlines: Array[Vector4] = [
		Vector4(radius * 0.7, radius * 0.7, 0.0, 0.0), Vector4(radius * 1.15, radius * 1.1, 0.0, height * 0.35),
		Vector4(radius * 1.05, radius * 1.1, 0.0, height * 0.7), Vector4(radius * 0.55, radius * 0.6, 0.0, height)]
	var rings: Array[PackedVector3Array] = RockHull.outline_corners(outlines, Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), 0.15, 3)
	# Its origin is in its middle, like the icicle's.
	for i: int in rings.size():
		rings[i] = Transform3D(Basis.IDENTITY, -_middle()) * rings[i]
	_spikes = MeshInstance3D.new()
	_spikes.mesh = RockHull.create_mesh(rings, _material())
	_spikes.position = _middle()
	_add_generated(_spikes)


func _default_material() -> Material:
	return preload("res://materials/stages/golem_rock.tres")
