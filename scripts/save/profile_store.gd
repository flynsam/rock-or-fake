class_name ProfileStore
extends RefCounted
## Reads and writes the profile file safely.
## Write: profile -> <path>.tmp, current file -> <path>.bak, then .tmp -> <path>.
## Read: <path>, then <path>.tmp, then <path>.bak; first readable one wins.
## A save from a newer game version is never overwritten (read_only).

var path: String
## Set when the loaded save came from a newer game version.
var read_only: bool = false


func _init(file_path: String) -> void:
	path = file_path


func tmp_path() -> String:
	return path + ".tmp"


func backup_path() -> String:
	return path + ".bak"


func has_any_save() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(tmp_path()) or FileAccess.file_exists(backup_path())


func load_profile(defaults: PlayerProfile) -> SaveCodec.DecodeResult:
	read_only = false
	var warnings := PackedStringArray()
	for candidate: String in [path, tmp_path(), backup_path()]:
		if not FileAccess.file_exists(candidate):
			continue
		var text := FileAccess.get_file_as_string(candidate)
		if text.is_empty() and FileAccess.get_open_error() != OK:
			warnings.append("could not read %s" % candidate)
			continue
		var result := SaveCodec.decode_json(text, defaults)
		if result.is_newer_version:
			read_only = true
			warnings.append_array(result.warnings)
			result.warnings = warnings
			return result
		if result.parsed_ok:
			if candidate != path:
				warnings.append("main save unreadable; recovered from %s" % candidate.get_file())
			warnings.append_array(result.warnings)
			result.warnings = warnings
			return result
		warnings.append("%s is corrupt: %s" % [candidate.get_file(), ", ".join(result.warnings)])
	var fresh := SaveCodec.DecodeResult.new()
	fresh.profile = defaults.clone()
	fresh.warnings = warnings
	return fresh


func save_profile(profile: PlayerProfile) -> Error:
	if read_only:
		return ERR_UNAVAILABLE
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		var mk := DirAccess.make_dir_recursive_absolute(dir)
		if mk != OK:
			return mk
	var file := FileAccess.open(tmp_path(), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(SaveCodec.to_json(profile))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return write_error
	if FileAccess.file_exists(path):
		var copy_error := DirAccess.copy_absolute(path, backup_path())
		if copy_error != OK:
			return copy_error
		var remove_error := DirAccess.remove_absolute(path)
		if remove_error != OK:
			return remove_error
	return DirAccess.rename_absolute(tmp_path(), path)


## Deletes the save, its temp file and backup (used by "reset profile" and tests).
func delete_all() -> void:
	read_only = false
	for candidate: String in [path, tmp_path(), backup_path()]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
