class_name SerpentHead
extends Node3D
## The giant serpent's head, modelled in the style of the characters (see source_art/bosses/build_serpent.py):
## a jaw that opens, a jewel on its forehead, feathers that wave and eyes that show its mood.
## Origin: its middle. It looks toward -Z.

## The head reaches this far back from the tip of its nose.
const LENGTH: float = 2.6
## The skull ends this far behind the tip of its nose: only there may the neck bend,
## or the head seems to sit on top of it.
const SKULL_LENGTH: float = 3.4
## How far the nose dips when it rears up, to look down at what's below.
const DIP: float = 1.7

enum Mood { ANGRY, EAGER, GLAD, HURT, DIZZY }

## Shape of its eyes (see serpent_face.gdshader), how far they are open, the size of the
## pupils and the tilt of its brows.
const FACES: Dictionary[Mood, Dictionary] = {
	Mood.ANGRY: {shape = 0, open = 0.9, pupil = 1.0, brow = 0.34},
	# About to bite.
	Mood.EAGER: {shape = 0, open = 1.0, pupil = 0.65, brow = 0.46},
	Mood.GLAD: {shape = 1, open = 1.0, pupil = 1.0, brow = -0.12},
	Mood.HURT: {shape = 2, open = 1.0, pupil = 1.0, brow = -0.3},
	Mood.DIZZY: {shape = 3, open = 1.0, pupil = 1.0, brow = -0.35},
}
const BLINK_EVERY: float = 3.7

var mood := Mood.ANGRY:
	set(value):
		mood = value
		var face: Dictionary = FACES[value]
		_skull.set_instance_shader_parameter(&"shape", face.shape)
		_skull.set_instance_shader_parameter(&"openness", face.open)
		_skull.set_instance_shader_parameter(&"pupil", face.pupil)
		for i: int in _brows.size():
			var side: float = -1.0 if i == 0 else 1.0
			_brows[i].transform = _brow_homes[i] * Transform3D(Basis(Vector3.BACK, float(face.brow) * side), Vector3.ZERO)
## 0 = shut, 1 = wide open.
var mouth: float = 0.0:
	set(value):
		mouth = value
		_jaw.rotation.x = -deg_to_rad(4.0 + 46.0 * mouth)
		# Drawn in behind its closed lips.
		_tongue.scale = Vector3(1.0, 1.0, lerpf(0.55, 1.0, smoothstep(0.15, 0.4, mouth)))
## How much larger the jewel is than usual.
var jewel_size: float = 1.0:
	set(value):
		jewel_size = value
		_jewel.scale = Vector3.ONE * jewel_size

var _feathers: Array[Node3D] = []
var _feather_homes: Array[Transform3D] = []
var _brow_homes: Array[Transform3D] = []
var _age: float = 0.0


## How much lower its middle is, this far behind the nose, when it's reared up all the
## way: the neck arches over, and the head looks down at whoever is in front of it.
static func get_dip(behind: float) -> float:
	var share: float = maxf(1.0 - behind / (SKULL_LENGTH + 0.8), 0.0)
	return DIP * share * share


@onready var _jaw: Node3D = $Model/Skull/Jaw
@onready var _tongue: Node3D = $Model/Skull/Jaw/Tongue
@onready var _jewel: Node3D = $Model/Skull/Jewel
## Its eyes are painted on it.
@onready var _skull: MeshInstance3D = $Model/Skull
@onready var _brows: Array[Node3D] = [$Model/Skull/BrowLeft, $Model/Skull/BrowRight]


func _ready() -> void:
	for child: Node in $Model/Skull.get_children():
		if child.name.begins_with("Feather"):
			_feathers.append(child as Node3D)
			_feather_homes.append((child as Node3D).transform)
	for brow: Node3D in _brows:
		_brow_homes.append(brow.transform)
	mood = mood


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_age += delta
	_sway_feathers()
	_blink()


## They wave behind its head, one after the other.
func _sway_feathers() -> void:
	for i: int in _feathers.size():
		var away: float = i - (_feathers.size() - 1) * 0.5
		var wave: float = sin(_age * 5.5 - absf(away) * 0.7) * 0.07 + sin(_age * 3.1 + i) * 0.03
		# Flat against its neck as it snaps, spread out with an open mouth.
		_feathers[i].transform = _feather_homes[i] * Transform3D(Basis(Vector3.RIGHT, wave + 0.16 * (0.5 - mouth)), Vector3.ZERO)


func _blink() -> void:
	var face: Dictionary = FACES[mood]
	var lid: float = face.open
	if face.shape == 0:
		var since: float = fposmod(_age, BLINK_EVERY)
		lid *= smoothstep(0.0, 0.07, absf(since - 0.1))
	_skull.set_instance_shader_parameter(&"openness", lid)
