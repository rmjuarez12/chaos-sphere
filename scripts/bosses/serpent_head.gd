class_name SerpentHead
extends Node3D
## The giant serpent's head, with a jaw that opens and a jewel on its forehead.
## Origin: its middle. It looks toward -Z.

## The head reaches this far back from the tip of its nose.
const LENGTH: float = 2.6

## 0 = shut, 1 = wide open.
var mouth: float = 0.0:
	set(value):
		mouth = value
		_jaw.rotation.x = -deg_to_rad(4.0 + 46.0 * mouth)
## How much larger the jewel is than usual.
var jewel_size: float = 1.0:
	set(value):
		jewel_size = value
		_jewel.scale = Vector3.ONE * jewel_size

@onready var _jaw: Node3D = $Jaw
@onready var _jewel: Node3D = $Jewel
