class_name HealthItem
extends Collectible
## Gives back HP. Optional and meant for hidden or risky spots; it must be
## possible to get back from it, or it only pays for its own fall.
## Stays where it is while the player is at full health. Once collected it stays
## gone until the stage restarts, so it can't be farmed.

## Touched at full health.
signal refused

@export_range(1, 1000, 1) var heal_amount: int = 50

## Set by the level: false while the player is at full health.
var is_usable: bool = true


func _on_body_entered(body: Node3D) -> void:
	if not is_usable and not is_collected and body is Ball:
		refused.emit()
		return
	super(body)
