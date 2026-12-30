@tool
class_name SerpentRelief
extends TempleGateway
## Only the serpent's head from the front of the temple, for any wall. Its other sizes
## don't matter. Origin: below its chin, on the wall. It looks toward +Z.


func _build() -> void:
	_build_face(0.0, 0.0)
