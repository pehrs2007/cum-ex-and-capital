extends Node

## Persistent save/load manager using user:// (automatically backed by IndexedDB
## in Godot 4 HTML5/WebGL exports).

const SAVE_PATH: String = "user://cumex_capital_save.json"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var payload: Dictionary = {
		"version": 1,
		"market": MarketEngine.serialize_state(),
		"settlement": SettlementEngine.serialize_state(),
	}
	var json_str: String = JSON.stringify(payload)
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(json_str)
	file.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var raw: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	if not data.has("market") or not data.has("settlement"):
		return false

	MarketEngine.deserialize_state(data["market"])
	SettlementEngine.deserialize_state(data["settlement"])
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


func reset_new_game() -> void:
	delete_save()
	MarketEngine.reset_simulation(20250401)
	SettlementEngine.reset_state()
