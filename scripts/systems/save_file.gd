class_name SaveFile
extends RefCounted
## Reads and writes a Dictionary of plain data as a JSON file, so that a crash
## while saving never costs the player what was saved before: the data goes to a
## temporary file first, and the previous save is kept next to it as a backup.
## It doesn't know what is in the data (see PlayerProgress).

const TEMP_SUFFIX := ".tmp"
const BACKUP_SUFFIX := ".bak"


static func write(path: String, data: Dictionary) -> Error:
	var file := FileAccess.open(path + TEMP_SUFFIX, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var is_stored: bool = file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if not is_stored:
		return ERR_FILE_CANT_WRITE
	# A damaged save must not take the place of a good backup.
	if not _parse(path).is_empty():
		var error: Error = DirAccess.rename_absolute(path, path + BACKUP_SUFFIX)
		if error != OK:
			return error
	return DirAccess.rename_absolute(path + TEMP_SUFFIX, path)


## The saved data, or the backup's if the save is missing or damaged. Empty if
## there is neither. Numbers come back as floats.
static func read(path: String) -> Dictionary:
	var data: Dictionary = _parse(path)
	return data if not data.is_empty() else _parse(path + BACKUP_SUFFIX)


static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("SaveFile: %s is damaged." % path)
		return {}
	return json.data
