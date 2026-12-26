extends Node

const SAVE_PATH := "user://khudai_king_save.json"
const SAVE_VERSION := 1
const SUPPORTED_SAVE_LANGUAGES := ["en", "hi", "ml", "ar"]

var _progress: Dictionary = {}


func _ready() -> void:
	_load_progress()


func reload_progress() -> void:
	_load_progress()


func load_level(level_id: String) -> Dictionary:
	var path := "res://data/levels/%s.json" % level_id
	if not FileAccess.file_exists(path):
		push_error("Level data not found: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Could not open level data: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is not Dictionary:
		push_error("Level data must be a JSON object: %s" % path)
		return {}
	return parsed


func is_level_unlocked(level_id: String) -> bool:
	var unlocked: Array = _progress.get("unlocked_levels", ["level_01"])
	return unlocked.has(level_id)


func get_coins() -> int:
	return int(_progress.get("coins", 0))


func award_coins(amount: int) -> int:
	_progress["coins"] = get_coins() + maxi(0, amount)
	_save_progress()
	return get_coins()


func get_setting(key: String, default_value: Variant = null) -> Variant:
	var settings: Dictionary = _progress.get("settings", {})
	return settings.get(key, default_value)


func set_setting(key: String, value: Variant) -> void:
	var settings: Dictionary = _progress.get("settings", {})
	settings[key] = value
	_progress["settings"] = settings
	_save_progress()


func owns_cosmetic(kind: String, cosmetic_id: String) -> bool:
	var key := "owned_skins" if kind == "skin" else "owned_horns"
	var owned: Array = _progress.get(key, [])
	return owned.has(cosmetic_id)


func get_selected_cosmetic(kind: String) -> String:
	var key := "selected_skin" if kind == "skin" else "selected_horn"
	return str(_progress.get(key, "classic" if kind == "skin" else "standard"))


func buy_cosmetic(kind: String, cosmetic_id: String, cost: int) -> bool:
	if owns_cosmetic(kind, cosmetic_id):
		return true
	if get_coins() < cost:
		return false
	var key := "owned_skins" if kind == "skin" else "owned_horns"
	var owned: Array = _progress.get(key, [])
	owned.append(cosmetic_id)
	_progress[key] = owned
	_progress["coins"] = get_coins() - cost
	_save_progress()
	return true


func select_cosmetic(kind: String, cosmetic_id: String) -> bool:
	if not owns_cosmetic(kind, cosmetic_id):
		return false
	var key := "selected_skin" if kind == "skin" else "selected_horn"
	_progress[key] = cosmetic_id
	_save_progress()
	return true


func get_selected_level_id() -> String:
	return str(_progress.get("selected_level_id", "level_01"))


func set_selected_level_id(level_id: String) -> bool:
	if not is_level_unlocked(level_id) or not FileAccess.file_exists("res://data/levels/%s.json" % level_id):
		return false
	_progress["selected_level_id"] = level_id
	_save_progress()
	return true


func get_best_stars(level_id: String) -> int:
	var records: Dictionary = _progress.get("level_records", {})
	var record: Dictionary = records.get(level_id, {})
	return int(record.get("best_stars", 0))


func finish_level(level_data: Dictionary, elapsed_seconds: float, blocks_loaded: int, bonus_coins: int = 0, objective_complete: bool = true) -> Dictionary:
	var time_limit := float(level_data.get("timer_seconds", 0.0))
	var target := int(level_data.get("truck_target_blocks", 0))
	if not objective_complete or blocks_loaded < target or elapsed_seconds > time_limit:
		return {
			"completed": false,
			"stars": 0,
			"coins_earned": 0,
			"coins_total": get_coins(),
		}

	var remaining := maxf(0.0, time_limit - elapsed_seconds)
	var star_rules: Dictionary = level_data.get("stars", {})
	var stars := 1
	if remaining >= float(star_rules.get("three_star_min_seconds_remaining", time_limit)):
		stars = 3
	elif remaining >= float(star_rules.get("two_star_min_seconds_remaining", 0.0)):
		stars = 2

	var coin_rules: Dictionary = level_data.get("coins", {})
	var bonuses: Array = coin_rules.get("star_bonus", [0, 0, 10, 25])
	var star_bonus := int(bonuses[stars]) if bonuses.size() > stars else 0
	var coins_earned := blocks_loaded * int(coin_rules.get("per_block", 1)) + star_bonus + bonus_coins
	_progress["coins"] = get_coins() + coins_earned

	var level_id := str(level_data.get("id", "level_01"))
	var records: Dictionary = _progress.get("level_records", {})
	var old_record: Dictionary = records.get(level_id, {})
	var previous_best := int(old_record.get("best_stars", 0))
	var previous_time := float(old_record.get("best_time_seconds", time_limit))
	records[level_id] = {
		"best_stars": maxi(previous_best, stars),
		"best_time_seconds": minf(previous_time, elapsed_seconds),
		"clears": int(old_record.get("clears", 0)) + 1,
	}
	_progress["level_records"] = records

	var next_level_id := str(level_data.get("next_level_id", ""))
	if not next_level_id.is_empty():
		var unlocked: Array = _progress.get("unlocked_levels", ["level_01"])
		if not unlocked.has(next_level_id):
			unlocked.append(next_level_id)
		_progress["unlocked_levels"] = unlocked

	_save_progress()
	return {
		"completed": true,
		"stars": stars,
		"coins_earned": coins_earned,
		"coins_total": get_coins(),
		"best_stars": maxi(previous_best, stars),
		"next_level_id": next_level_id,
	}


func _load_progress() -> void:
	_progress = {
		"version": SAVE_VERSION,
		"coins": 0,
		"selected_level_id": "level_01",
		"unlocked_levels": ["level_01"],
		"level_records": {},
		"settings": {"language": "en", "sound": true, "vibration": true},
		"owned_skins": ["classic"],
		"selected_skin": "classic",
		"owned_horns": ["standard"],
		"selected_horn": "standard",
	}
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is not Dictionary:
		return
	if int(parsed.get("version", 0)) != SAVE_VERSION:
		return
	_progress["coins"] = maxi(0, int(parsed.get("coins", 0)))
	var selected_level_id := str(parsed.get("selected_level_id", "level_01"))
	var unlocked: Variant = parsed.get("unlocked_levels", ["level_01"])
	if unlocked is Array:
		if not unlocked.has("level_01"):
			unlocked.append("level_01")
		var normalized_unlocked: Array = []
		for level_id in unlocked:
			if level_id is String and str(level_id).begins_with("level_") and not normalized_unlocked.has(level_id):
				normalized_unlocked.append(str(level_id))
		if normalized_unlocked.is_empty():
			normalized_unlocked = ["level_01"]
		_progress["unlocked_levels"] = normalized_unlocked
		_progress["selected_level_id"] = selected_level_id if normalized_unlocked.has(selected_level_id) else "level_01"
	var settings: Variant = parsed.get("settings", {})
	if settings is Dictionary:
		var normalized_settings: Dictionary = _progress["settings"]
		for key in ["language", "sound", "vibration"]:
			if settings.has(key):
				match key:
					"language":
						if SUPPORTED_SAVE_LANGUAGES.has(str(settings[key])):
							normalized_settings[key] = str(settings[key])
					"sound", "vibration":
						if settings[key] is bool:
							normalized_settings[key] = settings[key]
		_progress["settings"] = normalized_settings
	for key in ["owned_skins", "owned_horns"]:
		var owned_items: Variant = parsed.get(key, _progress[key])
		if owned_items is Array:
			var normalized_owned: Array = []
			for item_id in owned_items:
				if item_id is String and not normalized_owned.has(item_id):
					normalized_owned.append(str(item_id))
			_progress[key] = normalized_owned
	if not _progress["owned_skins"].has("classic"):
		_progress["owned_skins"].insert(0, "classic")
	if not _progress["owned_horns"].has("standard"):
		_progress["owned_horns"].insert(0, "standard")
	for key in ["selected_skin", "selected_horn"]:
		if parsed.has(key):
			_progress[key] = str(parsed[key])
	if not owns_cosmetic("skin", get_selected_cosmetic("skin")):
		_progress["selected_skin"] = "classic"
	if not owns_cosmetic("horn", get_selected_cosmetic("horn")):
		_progress["selected_horn"] = "standard"
	var records: Variant = parsed.get("level_records", {})
	if records is Dictionary:
		var normalized_records: Dictionary = {}
		for level_id in records:
			var record: Variant = records[level_id]
			if level_id is String and record is Dictionary:
				normalized_records[str(level_id)] = {
					"best_stars": clampi(int(record.get("best_stars", 0)), 0, 3),
					"best_time_seconds": maxf(0.0, float(record.get("best_time_seconds", 999999.0))),
					"clears": maxi(0, int(record.get("clears", 0))),
				}
		_progress["level_records"] = normalized_records


func _save_progress() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not write local progress to %s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(_progress, "\t"))
	file.flush()
