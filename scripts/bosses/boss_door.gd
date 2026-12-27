@tool
class_name BossDoor
extends RockDoor
## Way on that opens once the boss is beaten, and closes again when the stage
## starts over. Other than a SectionGate it is there in Time Attack too.


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or guardian == null:
		return
	guardian.defeated.connect(_open)
	guardian.went_dormant.connect(_close)
