class_name LaterFallZone
extends FallZone
## A FallZone that only works once its checkpoint has been reached. For stages that climb
## over their own beginning: without it, whoever falls later on would land all the way
## down there, instead of being brought back to the checkpoint.
## In Time Attack there are no checkpoints, so it never works there.

@export var checkpoint: Checkpoint


func _ready() -> void:
	super()
	monitoring = false


func _physics_process(_delta: float) -> void:
	var is_needed: bool = is_instance_valid(checkpoint) and checkpoint.is_reached
	if monitoring != is_needed:
		monitoring = is_needed
