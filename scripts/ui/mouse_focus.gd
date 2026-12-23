class_name MouseFocus
extends RefCounted
## Lets the mouse select menu buttons, so there's only ever one highlighted.


## Selects the button when the mouse moves over it. Not on mouse_entered: that
## also fires when a menu opens under a resting mouse, which would take the
## selection away from the menu's first button.
static func follow(button: Button) -> void:
	button.gui_input.connect(func(event: InputEvent) -> void:
		var motion := event as InputEventMouseMotion
		if motion != null and not motion.relative.is_zero_approx() and not button.has_focus():
			button.grab_focus())
