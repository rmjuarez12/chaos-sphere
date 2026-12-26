class_name SerpentHead
extends Node3D
## The giant serpent's head, with a jaw that opens and a jewel on its forehead.
## Origin: its middle. It looks toward -Z.

## The head reaches this far back from the tip of its nose.
const LENGTH: float = 2.6
## The skull ends this far behind the tip of its nose: only there may the neck bend,
## or the head seems to sit on top of it.
const SKULL_LENGTH: float = 3.4
## How far the nose dips when it rears up, to look down at what's below.
const DIP: float = 1.7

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


## How much lower its middle is, this far behind the nose, when it's reared up all the
## way: the neck arches over, and the head looks down at whoever is in front of it.
static func get_dip(behind: float) -> float:
	var share: float = maxf(1.0 - behind / (SKULL_LENGTH + 0.8), 0.0)
	return DIP * share * share


@onready var _jaw: Node3D = $Jaw
@onready var _jewel: Node3D = $Jewel
