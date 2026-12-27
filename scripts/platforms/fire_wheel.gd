class_name FireWheel
extends RotatingPlatform
## Hub with two flames that sweep around it. Get in behind one and go around with
## it. Negative degrees_per_second turns it the other way.

## How far each flame reaches from the hub's side.
@export_range(1.0, 20.0, 0.1, "suffix:m") var flame_length: float = 7.0


func _ready() -> void:
	super()
	for flame: FireJet in [$FlameA, $FlameB] as Array[FireJet]:
		flame.length = flame_length
