class_name WardenSealing
extends WardenRebirth
## Scene for when the Warden has lost its second phase: in its rage it shatters its sword on
## the floor, so that the railing breaks away, and reaches for the power of the Chaos Ball
## itself. But it isn't worthy: the curse that has trapped everybody else takes it too, and
## locks it up in a Sphere of its own. Otherwise like WardenRebirth.

## Added before the last page for a character that gets its power back. Optional.
@export_multiline var power_page: String = ""
## After that one, for a character that can dash into it. Optional.
@export_multiline var dash_page: String = ""


func _get_phase() -> int:
	return 3


func _get_length() -> float:
	return Warden.SEAL_TIME


func _prepare_words() -> void:
	var power: CharacterPower = CharacterHandling.find_power(warden.ball)
	if power != null and not power_page.is_empty():
		dialogue.pages.insert(dialogue.pages.size() - 1, power_page)
	if power is ChargePower and not dash_page.is_empty():
		dialogue.pages.insert(dialogue.pages.size() - 1, dash_page)


## Close to it on its knee; from above as the hall breaks; up at it as it reaches for the sky;
## around it as the rings close in; close to it as it beats against the glass; and low over
## the floor as it comes down.
func _show(time: float) -> void:
	var across: Vector3 = _side.cross(Vector3.UP)
	var front_across: Vector3 = _front.cross(Vector3.UP)
	var middle: Vector3 = warden.to_local(warden.get_middle_position())
	if time < Warden.SEAL_RAISE:
		var near: float = smoothstep(0.0, 1.0, time / Warden.SEAL_RAISE)
		_look(_place + _front * lerpf(9.0, 7.6, near) - front_across * 2.4 + Vector3.UP * 1.6, middle + Vector3.UP * 1.6, 0.0)
	elif time < Warden.SEAL_REACH:
		var since: float = time - Warden.SEAL_SMASH
		var share: float = smoothstep(0.0, 1.0, (time - Warden.SEAL_RAISE) / (Warden.SEAL_REACH - Warden.SEAL_RAISE))
		_look(_front * 14.0 + front_across * 6.0 + Vector3.UP * lerpf(8.5, 10.5, share), Vector3.UP * 2.0, 0.0 if since < 0.0 else 3.0 * exp(-3.0 * since))
	elif time < Warden.SEAL_CURSE:
		var share: float = smoothstep(0.0, 1.0, (time - Warden.SEAL_REACH) / (Warden.SEAL_CURSE - Warden.SEAL_REACH))
		_look(_place + _front * lerpf(11.0, 9.5, share) + front_across * 3.0 + Vector3.UP * 1.2, middle + Vector3.UP * lerpf(2.4, 3.4, share), 0.5 * share)
	elif time < Warden.SEAL_CLOSE + 0.45:
		var share: float = (time - Warden.SEAL_CURSE) / (Warden.SEAL_CLOSE - Warden.SEAL_CURSE)
		var since: float = time - Warden.SEAL_CLOSE
		var from: Vector3 = _front.rotated(Vector3.UP, lerpf(0.5, -0.5, smoothstep(0.0, 1.0, share))) * lerpf(14.0, 10.0, minf(share, 1.0))
		_look(_place + from + Vector3.UP * lerpf(3.5, 4.5, share), middle, 0.9 * share if since < 0.0 else 2.0 * exp(-4.0 * since))
	elif time < Warden.SEAL_DROP:
		_look(middle + _side * 5.6 + across * 1.2 + Vector3.UP * 0.3, middle + Vector3.UP * 0.1, 0.25)
	else:
		var landed: float = time - Warden.SEAL_LAND
		var there: Vector3 = warden.get_sphere_place()
		_look(there + _side * lerpf(9.5, 8.0, clampf(landed, 0.0, 1.0)) - across * 2.4 + Vector3.UP * 1.5, there + Vector3.UP * 2.6, 0.0 if landed < 0.0 else 2.2 * exp(-5.0 * landed) + 0.5 * float(landed > 0.6))
