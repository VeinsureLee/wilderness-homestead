extends Node
## 分块增量 JSON 存档管理器（支持 3 个本地存档槽 + 清晨自动存档）

const SAVE_DIR := "user://saves"
const MAX_SLOTS := 3
const LEGACY_CROP_DAYS := {
	"radish": 2, "berry_crop": 4, "wheat": 3, "summer_melon": 4,
	"pumpkin": 6, "winter_cabbage": 3
}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func get_slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, clampi(slot, 1, MAX_SLOTS)]

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot))

func auto_save() -> bool:
	if not GameManager.in_game or GameManager.world_node == null:
		return false
	return save_game(GameManager.active_save_slot, true)

func save_game(slot: int, is_auto: bool = false) -> bool:
	if GameManager.world_node == null:
		return false
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var payload := {
		"meta": {
			"version": "0.1",
			"saved_at": Time.get_datetime_string_from_system(false, true),
			"seed": GameManager.world_seed,
			"day": TimeManager.day,
			"gold": GameManager.gold
		},
		"time": TimeManager.serialize(),
		"player": GameManager.serialize_player(),
		"world": GameManager.world_node.serialize_world_deltas()
	}
	var json_str := JSON.stringify(payload, "\t")
	var f := FileAccess.open(get_slot_path(slot), FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: 无法写入存档 " + get_slot_path(slot))
		return false
	f.store_string(json_str)
	f.close()
	GameManager.active_save_slot = slot
	EventBus.game_saved.emit(slot)
	if not is_auto:
		EventBus.toast_requested.emit("进度已保存至 存档槽 %d" % slot, Color("#81c784"))
	return true

func load_save_data(slot: int) -> Dictionary:
	var path := get_slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		migrate_calendar(parsed)
		return parsed
	return {}

# 仅迁移读入内存的副本。保留旧存档的年份、季节、季内日和果树距上次采摘的天数。
func migrate_calendar(data: Dictionary) -> void:
	var clock: Dictionary = data.get("time", {})
	if not clock.has("day"):
		return
	var length := maxi(1, int(clock.get("days_per_season", 8)))
	var current := TimeManager.DAYS_PER_SEASON
	if length == current:
		return
	var elapsed := maxi(0, int(clock.day) - 1)
	var date := elapsed / length * current + mini(elapsed % length, current - 1) + 1
	var shift := date - int(clock.day)
	clock["days_per_season"] = current
	clock["day"] = date
	if data.has("meta"):
		data.meta["day"] = date
	var modified: Dictionary = data.get("world", {}).get("modified_chunks", {})
	for chunk in modified.values():
		# 老版六种作物的生长周期较短，按进度比例换算，保留成熟状态。
		if length == 8:
			for crop in chunk.get("crops", {}).values():
				var cid := String(crop.get("id", ""))
				if not LEGACY_CROP_DAYS.has(cid):
					continue
				var duration := int(ItemDB.get_crop(cid).grow_days)
				var fraction := float(crop.get("days_grown", 0)) / float(LEGACY_CROP_DAYS[cid])
				crop["days_grown"] = duration if crop.get("mature", false) else clampi(roundi(duration * fraction), 0, duration-1)
		for prop in chunk.get("props", {}).values():
			if prop.has("picked_day"):
				prop["picked_day"] = int(prop.picked_day) + shift

func get_slot_summary(slot: int) -> Dictionary:
	var data := load_save_data(slot)
	if data.is_empty():
		return {"exists": false, "slot": slot}
	var meta: Dictionary = data.get("meta", {})
	return {
		"exists": true,
		"slot": slot,
		"day": int(meta.get("day", 1)),
		"gold": int(meta.get("gold", 0)),
		"seed": int(meta.get("seed", 0)),
		"saved_at": String(meta.get("saved_at", ""))
	}

func delete_save(slot: int) -> void:
	var path := get_slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
