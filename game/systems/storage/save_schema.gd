extends RefCounted
## 读档和写档共用同一套检查。老版本缺少的可选字段可按默认值载入，存在的字段应能安全使用。
const ITEM_NUMBERS := ["quality", "durability", "age", "water", "burn_left"]

static func accepts(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for section in ["meta", "time", "player", "world"]:
		if not data.get(section) is Dictionary:
			return false
	if not _number(data.meta.get("seed")) or not _numbers(data.meta, ["day", "gold"]):
		return false
	if not data.meta.get("saved_at", "") is String:
		return false
	var clock: Dictionary = data.time
	if not _positive_int(clock.get("day")) or not _positive_int(clock.get("days_per_season", 8)):
		return false
	if not _number(clock.get("time_of_day", 0)) or not clock.get("weather", "") is String:
		return false
	return _player(data.player) and _world(data.world)

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _positive_int(value: Variant) -> bool:
	return _number(value) and value > 0 and value == int(value)

static func _numbers(data: Dictionary, keys: Array) -> bool:
	for key in keys:
		if data.has(key) and not _number(data[key]):
			return false
	return true

static func _position(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1])

static func _slots(slots: Variant, allow_empty: bool = true) -> bool:
	if not slots is Array:
		return false
	for item in slots:
		if allow_empty and item == null:
			continue
		if not item is Dictionary or not item.get("id") is String or item.id.is_empty():
			return false
		if not _positive_int(item.get("count")) or not _numbers(item, ITEM_NUMBERS):
			return false
	return true

static func _player(player: Dictionary) -> bool:
	if not _numbers(player, ["hp", "hunger", "gold", "selected_slot"]):
		return false
	for key in ["pos", "respawn_pos"]:
		if player.has(key) and not _position(player[key]):
			return false
	if not _slots(player.get("inventory")) or not _slots(player.get("shipping_bin", [])):
		return false
	var equipment = player.get("equipment", {})
	if not equipment is Dictionary or not _slots(equipment.values()):
		return false
	for key in ["appearance", "active_buffs", "daily_shop_counts"]:
		var table = player.get(key, {})
		if not table is Dictionary or not _numbers(table, table.keys()):
			return false
	if not player.get("map_markers", []) is Array or not player.get("purchased_upgrades", []) is Array:
		return false
	for marker in player.get("map_markers", []):
		if not marker is Dictionary or not _number(marker.get("tx")) or not _number(marker.get("ty")):
			return false
		if not marker.get("label", "") is String or not marker.get("color", "") is String:
			return false
	return true

static func _records(table: Variant) -> bool:
	if not table is Dictionary:
		return false
	for key in table:
		if not table[key] is Dictionary or not table[key].get("id") is String:
			return false
	return true

static func _structures(table: Variant) -> bool:
	if not _records(table):
		return false
	for entry in table.values():
		if not _number(entry.get("fuel", 0)) or not _slots(entry.get("inventory", [])) or not _slots(entry.get("slots", [])):
			return false
		if entry.has("job"):
			var job = entry.job
			if not job is Dictionary or not job.get("output") is String or not _number(job.get("finish")) or not _positive_int(job.get("count")):
				return false
	return true

static func _chunk(chunk: Variant) -> bool:
	if not chunk is Dictionary or not chunk.get("tiles", []) is Array or not chunk.get("props", {}) is Dictionary:
		return false
	for prop in chunk.get("props", {}).values():
		if not prop is Dictionary or not _numbers(prop, ["hp", "max_hp", "picked_day"]):
			return false
	var fertility = chunk.get("fertility", {})
	if not fertility is Dictionary or not _numbers(fertility, fertility.keys()):
		return false
	if not _records(chunk.get("crops", {})) or not _structures(chunk.get("structures", {})):
		return false
	for crop in chunk.get("crops", {}).values():
		if not _numbers(crop, ["days_grown", "water_bank", "quality"]):
			return false
	return true

static func _ranch(ranch: Variant) -> bool:
	if not ranch is Dictionary or not _numbers(ranch, ["serial", "day", "pet"]):
		return false
	for key in ["herd", "yards", "nests"]:
		if not _records(ranch.get(key, {})):
			return false
	for yard in ranch.get("yards", {}).values():
		if not _slots(yard.get("goods", []), false):
			return false
	for animal in ranch.get("herd", {}).values():
		if not _slots(animal.get("bag", [])) or not _position(animal.get("stay", [0, 0])):
			return false
	return true

static func _world(world: Dictionary) -> bool:
	if not _number(world.get("landscape_version", 1)) or not world.get("in_interior", false) is bool:
		return false
	if world.has("outdoor_return_pos") and not _position(world.outdoor_return_pos):
		return false
	if not world.get("explored_chunks", []) is Array or not _structures(world.get("interior_structures", {})):
		return false
	if not _slots(world.get("drops", []), false):
		return false
	for item in world.get("drops", []):
		var meta = item.get("meta", {})
		if not _position(item.get("pos")) or not _number(item.get("delay", 0)):
			return false
		if not meta is Dictionary or not _numbers(meta, ITEM_NUMBERS) or meta.has("count") or meta.has("id"):
			return false
	if not _ranch(world.get("ranch", {})) or not world.get("modified_chunks", {}) is Dictionary:
		return false
	for chunk in world.get("modified_chunks", {}).values():
		if not _chunk(chunk):
			return false
	return true
