class_name ActiveInput
extends Node
## Which device the player is using right now, for button prompts. Registered as
## the InputDevice autoload, so a stage already knows what the menus were used with.
## Switches as soon as another device is used.

signal changed(device: Device)

enum Device { KEYBOARD, XBOX, PLAYSTATION, NINTENDO }

## USB vendor ids of the makers whose buttons look different.
const VENDORS: Dictionary[int, Device] = {
	0x045E: Device.XBOX, 0x054C: Device.PLAYSTATION, 0x057E: Device.NINTENDO,
}
## For controllers by other makers, and systems that don't tell the vendor.
const NAME_PARTS: Dictionary[String, Device] = {
	"playstation": Device.PLAYSTATION, "dualsense": Device.PLAYSTATION, "dualshock": Device.PLAYSTATION,
	"ps3": Device.PLAYSTATION, "ps4": Device.PLAYSTATION, "ps5": Device.PLAYSTATION,
	"nintendo": Device.NINTENDO, "switch": Device.NINTENDO, "joy-con": Device.NINTENDO,
}

## How far a stick or trigger has to move to count: sticks never rest at exactly 0.
@export_range(0.1, 1.0, 0.05) var stick_threshold: float = 0.4

var device: Device = Device.KEYBOARD

## Id of the controller in use, or -1.
var _joypad: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		_joypad = -1
		_set_device(Device.KEYBOARD)
	elif event is InputEventJoypadButton \
			or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) >= stick_threshold):
		if event.device != _joypad:
			_joypad = event.device
			_set_device(identify(Input.get_joy_name(_joypad), Input.get_joy_info(_joypad)))


## Whose buttons a controller has. Unknown ones get Xbox's: most of them copy it.
static func identify(joypad_name: String, info: Dictionary) -> Device:
	var vendor: int = int(str(info.get("vendor_id", "0")))
	if VENDORS.has(vendor):
		return VENDORS[vendor]
	for part: String in NAME_PARTS:
		if joypad_name.containsn(part):
			return NAME_PARTS[part]
	return Device.XBOX


func _set_device(new_device: Device) -> void:
	if new_device == device:
		return
	device = new_device
	changed.emit(device)


## Unplugged while in use: the keyboard is what's left. (Another controller may
## get the same id later, so it has to be identified again.)
func _on_joy_connection_changed(id: int, connected: bool) -> void:
	if id == _joypad and not connected:
		_joypad = -1
		_set_device(Device.KEYBOARD)
