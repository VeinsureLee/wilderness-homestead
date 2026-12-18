extends Node
## 全局游戏状态、输入映射、背包整理/拖拽、6部位穿戴防具饰品、料理 Buff、经济与地图标点管理器

const HOTBAR_SLOTS := 8
const BASE_INVENTORY_SLOTS := 32
const SHIPPING_SLOTS := 16
const EQUIP_SLOTS := ["hat", "shirt", "pants", "boots", "cloak", "ring"]

var world_seed: int = 123456
var active_save_slot: int = 1
var last_shipping_income: int = 0
var ui_modal_open: bool = false
var in_game: bool = false

# 玩家核心数值
var max_hp: float = 100.0
var hp: float = 100.0
var max_hunger: float = 150.0
var hunger: float = 150.0
var gold: int = 50
var selected_slot: int = 0

var inventory: Array = []
const LOOK_OPTIONS := {
	"style": ["短发","齐肩","卷发"],
	"hair": ["栗棕","茶黑","麦金","靛蓝","莓粉","银灰"],
	"skin": ["暖杏","浅桃","蜜糖","胡桃"],
	"shirt": ["湖蓝","莓红","草绿","金橙"]
}
var appearance: Dictionary = {}
var equipment: Dictionary = {} # slot_name -> item dict or null
var active_buffs: Dictionary = {} # buff_id -> seconds_left
var map_markers: Array = [] # [{tx, ty, label, color}]

var shipping_bin: Array = []
var purchased_upgrades: Array = []
var daily_shop_counts: Dictionary = {}

# 运行期引用
var world_node: Node = null
var player_node: Node2D = null

func _ready() -> void:
	_setup_input_map()
	reset_player_state()

func _process(delta: float) -> void:
	if not in_game or TimeManager.paused or ui_modal_open:
		return
	if active_buffs.is_empty():
		return
	var expired: Array[String] = []
	for bid in active_buffs.keys():
		var left := float(active_buffs[bid]) - delta
		if left <= 0.0:
			expired.append(String(bid))
		else:
			active_buffs[bid] = left
	for e in expired:
		active_buffs.erase(e)

func _setup_input_map() -> void:
	_bind_keys("move_up", [KEY_W, KEY_UP])
	_bind_keys("move_down", [KEY_S, KEY_DOWN])
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("sprint", [KEY_SHIFT])
	_bind_keys("dodge", [KEY_SPACE])
	_bind_keys("interact", [KEY_E])
	_bind_keys("toggle_inventory", [KEY_TAB, KEY_B])
	_bind_keys("toggle_map", [KEY_M])
	_bind_keys("toggle_almanac", [KEY_G])
	_bind_keys("toggle_cookbook", [KEY_K])
	_bind_keys("pause_menu", [KEY_ESCAPE])
	_bind_keys("debug_speed", [KEY_F6])
	_bind_keys("debug_next_day", [KEY_F7])

func _bind_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	else:
		InputMap.action_erase_events(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.keycode = k
		InputMap.action_add_event(action, ev)

func _load_appearance(data: Dictionary) -> void:
	for part in LOOK_OPTIONS:
		appearance[part] = clampi(int(data.get(part,0)),0,LOOK_OPTIONS[part].size()-1)

func reset_player_state() -> void:
	_load_appearance({})
	max_hp = 100.0
	hp = 100.0
	max_hunger = 150.0
	hunger = 150.0
	gold = 50
	selected_slot = 0
	purchased_upgrades.clear()
	daily_shop_counts.clear()
	active_buffs.clear()
	map_markers.clear()

	equipment.clear()
	for s in EQUIP_SLOTS:
		equipment[s] = null

	inventory.clear()
	inventory.resize(BASE_INVENTORY_SLOTS)
	shipping_bin.clear()
	shipping_bin.resize(SHIPPING_SLOTS)

func give_starter_items() -> void:
	add_item("radish_seed", 2)
	add_item("wheat_seed", 2)
	add_item("berry", 2)
	add_item("potato_seed", 2)
	add_item("cucumber_seed", 1)
	add_item("trellis", 1)

func get_inventory_capacity() -> int:
	var cap := BASE_INVENTORY_SLOTS
	if purchased_upgrades.has("backpack_1"):
		cap += 8
	if purchased_upgrades.has("backpack_2"):
		cap += 8
	return cap

func ensure_inventory_size() -> void:
	var target := get_inventory_capacity()
	while inventory.size() < target:
		inventory.append(null)

func make_item_instance(item_id: String, count: int = 1) -> Dictionary:
	var def := ItemDB.get_item(item_id)
	var inst := {
		"id": item_id,
		"count": count
	}
	if def.has("durability"):
		inst["durability"] = int(def["durability"])
	if def.has("max_water"):
		inst["water"] = int(def["max_water"])
	if def.has("burn_duration"):
		inst["burn_left"] = float(def["burn_duration"])
	return inst

func get_selected_item() -> Variant:
	if selected_slot >= 0 and selected_slot < inventory.size():
		return inventory[selected_slot]
	return null

func set_selected_slot(idx: int) -> void:
	selected_slot = posmod(idx, HOTBAR_SLOTS)
	EventBus.hotbar_selection_changed.emit(selected_slot)

# ==================== 6 部位穿戴系统 & 料理 Buff ====================

func equip_from_inventory(inv_idx: int) -> bool:
	if inv_idx < 0 or inv_idx >= inventory.size():
		return false
	var slot = inventory[inv_idx]
	if slot == null:
		return false
	var idef := ItemDB.get_item(String(slot["id"]))
	if String(idef.get("category", "")) != "equipment":
		return false
	var eslot := String(idef.get("equip_slot", ""))
	if not EQUIP_SLOTS.has(eslot):
		return false

	var prev = equipment.get(eslot, null)
	equipment[eslot] = slot
	inventory[inv_idx] = prev
	SfxManager.play("equip")
	EventBus.equipment_changed.emit()
	EventBus.inventory_changed.emit()
	return true

func unequip_to_inventory(eslot: String, target_inv_idx: int = -1) -> bool:
	var cur = equipment.get(eslot, null)
	if cur == null:
		return false
	if target_inv_idx >= 0 and target_inv_idx < inventory.size():
		if inventory[target_inv_idx] == null:
			inventory[target_inv_idx] = cur
			equipment[eslot] = null
			SfxManager.play("equip")
			EventBus.equipment_changed.emit()
			EventBus.inventory_changed.emit()
			return true
		else:
			var other = inventory[target_inv_idx]
			var odef := ItemDB.get_item(String(other["id"]))
			if String(odef.get("equip_slot", "")) == eslot:
				equipment[eslot] = other
				inventory[target_inv_idx] = cur
				SfxManager.play("equip")
				EventBus.equipment_changed.emit()
				EventBus.inventory_changed.emit()
				return true

	for i in range(inventory.size()):
		if inventory[i] == null:
			inventory[i] = cur
			equipment[eslot] = null
			SfxManager.play("equip")
			EventBus.equipment_changed.emit()
			EventBus.inventory_changed.emit()
			return true

	SfxManager.play("error")
	EventBus.toast_requested.emit("背包已满，无法卸下装备！", Color("#ef5350"))
	return false

func get_equip_totals() -> Dictionary:
	var totals := {
		"defense": 0,
		"speed_bonus": 0.0,
		"warmth": 0,
		"coolness": 0,
		"glow_radius": 0.0,
		"hunger_save": 0.0
	}
	for s in EQUIP_SLOTS:
		var item = equipment.get(s, null)
		if item == null:
			continue
		var def := ItemDB.get_item(String(item["id"]))
		totals["defense"] += int(def.get("defense", 0))
		totals["speed_bonus"] += float(def.get("speed_bonus", 0.0))
		totals["warmth"] += int(def.get("warmth", 0))
		totals["coolness"] += int(def.get("coolness", 0))
		totals["glow_radius"] = maxf(float(totals["glow_radius"]), float(def.get("glow_radius", 0.0)))
		totals["hunger_save"] += float(def.get("hunger_save", 0.0))

	# 叠加料理 Buff
	if active_buffs.has("speed"):
		totals["speed_bonus"] += 0.15
	if active_buffs.has("feast"):
		totals["speed_bonus"] += 0.15
	if active_buffs.has("cat_rest"):
		totals["hunger_save"] += 0.15
	if active_buffs.has("hunger_save"):
		totals["hunger_save"] = minf(0.75, float(totals["hunger_save"]) + 0.50)
		totals["warmth"] += 25
	if active_buffs.has("warm"):
		totals["warmth"] += 30
	if active_buffs.has("cool"):
		totals["coolness"] += 35

	return totals

func get_damage_multiplier() -> float:
	return 1.25 if active_buffs.has("feast") else 1.0

func apply_food_buff(buff_id: String, duration: float) -> void:
	if buff_id.is_empty() or duration <= 0.0:
		return
	active_buffs[buff_id] = maxf(float(active_buffs.get(buff_id, 0.0)), duration)
	var bname := "增益"
	match buff_id:
		"speed": bname = "轻盈疾步 (+15%移速)"
		"hunger_save": bname = "饱腹暖胃 (饱食消耗减半)"
		"feast": bname = "猎人盛宴 (+25%伤害, +15%移速)"
		"warm": bname = "冬日暖身 (+30保暖)"
		"cool": bname = "清爽消暑 (+35消暑)"
	EventBus.toast_requested.emit("获得料理效果：%s（%.0f 秒）" % [bname, duration], Color("#80deea"))

func get_active_buffs_text() -> String:
	if active_buffs.is_empty():
		return ""
	var tags: Array[String] = []
	for bid in active_buffs.keys():
		var sec := int(ceil(float(active_buffs[bid])))
		match String(bid):
			"speed": tags.append("疾步 %ds" % sec)
			"hunger_save": tags.append("耐饿 %ds" % sec)
			"feast": tags.append("盛宴 %ds" % sec)
			"warm": tags.append("暖身 %ds" % sec)
			"cool": tags.append("消暑 %ds" % sec)
	return " | ".join(tags)

# ==================== 背包增删、一键整理与木箱一键存入同类 ====================

func fresh_band(age: float) -> int:
	if age >= 8.0:
		return 2
	if age >= 4.0:
		return 1
	return 0

func same_stack(a: Dictionary, b: Dictionary) -> bool:
	return a.id == b.id and int(a.get("quality",0)) == int(b.get("quality",0)) and fresh_band(float(a.get("age",0.0))) == fresh_band(float(b.get("age",0.0)))

func merge_stack_age(dst: Dictionary, add_count: int, src_age: float) -> void:
	var prev_count := int(dst.get("count", 0))
	var dst_age := float(dst.get("age", 0.0))
	var total := prev_count + add_count
	if total <= 0:
		return
	var avg := (dst_age * float(prev_count) + src_age * float(add_count)) / float(total)
	if avg > 0.001:
		dst["age"] = snappedf(avg, 0.01)
	else:
		dst.erase("age")

func add_item(item_id: String, count: int = 1, custom_meta: Dictionary = {}) -> int:
	if count <= 0 or ItemDB.get_item(item_id).is_empty():
		return count
	ensure_inventory_size()
	var max_stack := ItemDB.get_max_stack(item_id)
	var remaining := count
	var in_age := float(custom_meta.get("age", 0.0))
	var in_quality := int(custom_meta.get("quality", 0))

	if max_stack > 1:
		for i in range(inventory.size()):
			var slot = inventory[i]
			if slot != null and slot["id"] == item_id and int(slot.get("quality",0)) == in_quality and fresh_band(float(slot.get("age",0.0))) == fresh_band(in_age) and slot["count"] < max_stack:
				var space := max_stack - int(slot["count"])
				var add_n := mini(space, remaining)
				merge_stack_age(slot, add_n, in_age)
				slot["count"] += add_n
				remaining -= add_n
				if remaining <= 0:
					break

	if remaining > 0:
		for i in range(inventory.size()):
			if inventory[i] == null:
				var add_n := mini(max_stack, remaining)
				var inst := make_item_instance(item_id, add_n)
				for k in custom_meta.keys():
					inst[k] = custom_meta[k]
				inventory[i] = inst
				remaining -= add_n
				if remaining <= 0:
					break

	if remaining < count:
		EventBus.inventory_changed.emit()
	return remaining

func count_item(item_id: String) -> int:
	var total := 0
	for slot in inventory:
		if slot != null and slot["id"] == item_id:
			total += int(slot["count"])
	return total

func remove_item(item_id: String, count: int = 1) -> bool:
	if count_item(item_id) < count:
		return false
	var need := count
	for i in range(inventory.size() - 1, -1, -1):
		var slot = inventory[i]
		if slot != null and slot["id"] == item_id:
			var take := mini(int(slot["count"]), need)
			slot["count"] -= take
			need -= take
			if slot["count"] <= 0:
				inventory[i] = null
			if need <= 0:
				break
	EventBus.inventory_changed.emit()
	return true

func consume_slot(slot_idx: int, amount: int = 1) -> void:
	if slot_idx < 0 or slot_idx >= inventory.size():
		return
	var slot = inventory[slot_idx]
	if slot == null:
		return
	slot["count"] -= amount
	if slot["count"] <= 0:
		inventory[slot_idx] = null
	EventBus.inventory_changed.emit()

func damage_tool_in_slot(slot_idx: int, amount: int = 1) -> void:
	if slot_idx < 0 or slot_idx >= inventory.size():
		return
	var slot = inventory[slot_idx]
	if slot == null or not slot.has("durability"):
		return
	var cur := int(slot["durability"])
	if cur <= 0:
		return
	slot["durability"] = maxi(0, cur - amount)
	if int(slot["durability"]) <= 0:
		var broken_name := ItemDB.get_item_name(String(slot["id"]))
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】耐久耗尽已破损！可带到【铁砧修补台】修补恢复。" % broken_name, Color("#ef5350"))
	elif int(slot["durability"]) == 5:
		EventBus.toast_requested.emit("提示：【%s】耐久度仅剩 5 点，快要破损了！" % ItemDB.get_item_name(String(slot["id"])), Color("#ffcc80"))
	EventBus.inventory_changed.emit()

func is_tool_broken(slot: Variant) -> bool:
	return slot != null and typeof(slot) == TYPE_DICTIONARY and slot.has("durability") and int(slot["durability"]) <= 0

func get_repair_cost(slot: Dictionary) -> Dictionary:
	if slot.is_empty() or not slot.has("durability"):
		return {}
	var item_id := String(slot["id"])
	var def := ItemDB.get_item(item_id)
	var max_d := int(def.get("durability", 0))
	var cur_d := int(slot["durability"])
	if max_d <= 0 or cur_d >= max_d:
		return {}
	var cost := {}
	if item_id.begins_with("diamond_"):
		cost = {"gold_ingot": 1, "iron_ingot": 1}
	elif item_id.begins_with("gold_"):
		cost = {"gold_ingot": 1}
	elif item_id.begins_with("iron_"):
		cost = {"iron_ingot": 1}
	elif item_id.begins_with("copper_"):
		cost = {"copper_ingot": 1}
	elif item_id in ["fang_spear", "venom_spear"]:
		cost = {"iron_ingot": 1, "wood": 2}
	elif item_id.begins_with("stone_") or item_id == "sickle":
		cost = {"stone": 2}
	else:
		cost = {"wood": 2, "rope": 1}
	var damaged_ratio := float(max_d - cur_d) / float(max_d)
	if damaged_ratio < 0.5:
		for k in cost.keys():
			cost[k] = maxi(1, int(cost[k]) / 2)
	return cost

func repair_inventory_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= inventory.size():
		return false
	var slot = inventory[slot_idx]
	if slot == null or not slot.has("durability"):
		return false
	var def := ItemDB.get_item(String(slot["id"]))
	var max_d := int(def.get("durability", 0))
	if max_d <= 0 or int(slot["durability"]) >= max_d:
		return false
	var cost := get_repair_cost(slot)
	if not has_ingredients(cost):
		SfxManager.play("error")
		return false
	for k in cost.keys():
		remove_item(String(k), int(cost[k]))
	slot["durability"] = max_d
	SfxManager.play("craft")
	EventBus.inventory_changed.emit()
	EventBus.toast_requested.emit("已修补【%s】，耐久已恢复至 %d/%d！" % [def.get("name", slot["id"]), max_d, max_d], Color("#81c784"))
	return true

func destroy_inventory_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= inventory.size() or inventory[slot_idx] == null:
		return false
	var item_name := ItemDB.get_item_name(String(inventory[slot_idx]["id"]))
	var qty := int(inventory[slot_idx].get("count", 1))
	inventory[slot_idx] = null
	SfxManager.play("ui_click")
	EventBus.inventory_changed.emit()
	EventBus.toast_requested.emit("已销毁 %s ×%d" % [item_name, qty], Color("#ef9a9a"))
	return true

func sort_and_merge_inventory() -> void:
	ensure_inventory_size()
	# 1. 先合并所有可堆叠物品（优先补满位置靠前的格子，保留玩家快捷栏习惯）
	for i in range(inventory.size()):
		var a = inventory[i]
		if a == null:
			continue
		var max_s := ItemDB.get_max_stack(String(a["id"]))
		if max_s <= 1:
			continue
		for j in range(i + 1, inventory.size()):
			var b = inventory[j]
			if b != null and same_stack(a,b) and int(a["count"]) < max_s:
				var move_n := mini(max_s - int(a["count"]), int(b["count"]))
				merge_stack_age(a, move_n, float(b.get("age", 0.0)))
				a["count"] += move_n
				b["count"] -= move_n
				if int(b["count"]) <= 0:
					inventory[j] = null

	# 2. 对背包主区域 (8..N-1) 进行分类整齐排序（不打乱 1~8 快捷栏布局）
	var bag_items: Array = []
	for i in range(HOTBAR_SLOTS, inventory.size()):
		if inventory[i] != null:
			bag_items.append(inventory[i])
			inventory[i] = null

	bag_items.sort_custom(_compare_item_slots)
	for k in range(bag_items.size()):
		inventory[HOTBAR_SLOTS + k] = bag_items[k]

	SfxManager.play("ui_click")
	EventBus.inventory_changed.emit()

func sort_container_array(arr: Array) -> void:
	for i in range(arr.size()):
		var a = arr[i]
		if a == null:
			continue
		var max_s := ItemDB.get_max_stack(String(a["id"]))
		if max_s <= 1:
			continue
		for j in range(i + 1, arr.size()):
			var b = arr[j]
			if b != null and same_stack(a,b) and int(a["count"]) < max_s:
				var move_n := mini(max_s - int(a["count"]), int(b["count"]))
				merge_stack_age(a, move_n, float(b.get("age", 0.0)))
				a["count"] += move_n
				b["count"] -= move_n
				if int(b["count"]) <= 0:
					arr[j] = null
	var valid: Array = []
	for i in range(arr.size()):
		if arr[i] != null:
			valid.append(arr[i])
			arr[i] = null
	valid.sort_custom(_compare_item_slots)
	for k in range(valid.size()):
		arr[k] = valid[k]
	SfxManager.play("ui_click")
	EventBus.inventory_changed.emit()

func quick_stack_to_container(container_arr: Array) -> int:
	# 找出木箱中已有的物品种类，将背包中所有同类物品一键存入木箱
	var existing_ids := {}
	for s in container_arr:
		if s != null:
			existing_ids[String(s["id"])] = true
	if existing_ids.is_empty():
		EventBus.toast_requested.emit("木箱目前为空，请先放入至少一种样本物品。", Color("#ffb74d"))
		return 0

	var moved_kinds := 0
	for i in range(inventory.size()):
		var slot = inventory[i]
		if slot == null:
			continue
		var iid := String(slot["id"])
		if not existing_ids.has(iid):
			continue
		var before := int(slot["count"])
		transfer_slot_to_array(inventory, i, container_arr, false)
		if inventory[i] == null or int(inventory[i]["count"]) < before:
			moved_kinds += 1

	if moved_kinds > 0:
		SfxManager.play("pickup")
		EventBus.toast_requested.emit("已一键存入 %d 组同类物资！" % moved_kinds, Color("#81c784"))
	else:
		EventBus.toast_requested.emit("背包中没有可补充进该木箱的同类物资。", Color("#b0bec5"))
	return moved_kinds

func _compare_item_slots(a: Dictionary, b: Dictionary) -> bool:
	var order := {
		"tool": 1,
		"weapon": 2,
		"special": 3,
		"equipment": 4,
		"seed": 5,
		"food": 6,
		"supply": 7,
		"material": 8,
		"structure": 9
	}
	var da := ItemDB.get_item(String(a["id"]))
	var db := ItemDB.get_item(String(b["id"]))
	var oa := int(order.get(String(da.get("category", "")), 99))
	var ob := int(order.get(String(db.get("category", "")), 99))
	if oa != ob:
		return oa < ob
	if a["id"] != b["id"]:
		return String(a["id"]) < String(b["id"])
	if int(a.get("quality",0)) != int(b.get("quality",0)):
		return int(a.get("quality",0)) > int(b.get("quality",0))
	return int(a.get("count", 1)) > int(b.get("count", 1))

func has_ingredients(ingredients: Dictionary) -> bool:
	for item_id in ingredients.keys():
		if count_item(String(item_id)) < int(ingredients[item_id]):
			return false
	return true

func can_craft(recipe: Dictionary, nearby_stations: Dictionary) -> bool:
	var station := String(recipe.get("station", "hand"))
	if station != "hand" and not bool(nearby_stations.get(station, false)):
		return false
	return has_ingredients(recipe.get("ingredients", {}))

func craft_recipe(recipe: Dictionary, nearby_stations: Dictionary) -> bool:
	if not can_craft(recipe, nearby_stations):
		SfxManager.play("error")
		return false
	var out_id := String(recipe["output"])
	var out_count := int(recipe.get("count", 1))
	var ingredients: Dictionary = recipe.get("ingredients", {})
	for item_id in ingredients.keys():
		remove_item(String(item_id), int(ingredients[item_id]))
	var leftover := add_item(out_id, out_count)
	if leftover > 0 and world_node != null and player_node != null:
		world_node.spawn_dropped_item(player_node.global_position, out_id, leftover)
	SfxManager.play("craft")
	EventBus.toast_requested.emit("制作成功：%s ×%d" % [ItemDB.get_item_name(out_id), out_count], Color("#81c784"))
	return true

func swap_slots(arr_a: Array, idx_a: int, arr_b: Array, idx_b: int) -> void:
	if idx_a < 0 or idx_a >= arr_a.size() or idx_b < 0 or idx_b >= arr_b.size():
		return
	if arr_a == arr_b and idx_a == idx_b:
		return
	var a = arr_a[idx_a]
	var b = arr_b[idx_b]
	if a != null and b != null and same_stack(a,b):
		var max_s := ItemDB.get_max_stack(String(a["id"]))
		if max_s > 1 and int(b["count"]) < max_s:
			var move_n := mini(max_s - int(b["count"]), int(a["count"]))
			merge_stack_age(b, move_n, float(a.get("age", 0.0)))
			b["count"] += move_n
			a["count"] -= move_n
			if int(a["count"]) <= 0:
				arr_a[idx_a] = null
			EventBus.inventory_changed.emit()
			return
	arr_a[idx_a] = b
	arr_b[idx_b] = a
	EventBus.inventory_changed.emit()

func split_slot_half(arr: Array, idx: int) -> void:
	if idx < 0 or idx >= arr.size():
		return
	var slot = arr[idx]
	if slot == null or int(slot["count"]) <= 1:
		return
	for empty_i in range(arr.size()):
		if arr[empty_i] == null:
			var half := int(slot["count"]) / 2
			slot["count"] -= half
			var copy_slot: Dictionary = slot.duplicate(true)
			copy_slot["count"] = half
			arr[empty_i] = copy_slot
			EventBus.inventory_changed.emit()
			return

func transfer_slot_to_array(from_arr: Array, idx: int, to_arr: Array, require_sellable: bool = false) -> bool:
	if idx < 0 or idx >= from_arr.size():
		return false
	var slot = from_arr[idx]
	if slot == null:
		return false
	var item_id := String(slot["id"])
	if require_sellable and not ItemDB.is_sellable(item_id):
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】属于特殊物品，不可出售！" % ItemDB.get_item_name(item_id), Color("#ef5350"))
		return false
	var max_s := ItemDB.get_max_stack(item_id)
	var rem := int(slot["count"])
	if max_s > 1:
		for i in range(to_arr.size()):
			var dst = to_arr[i]
			if dst != null and same_stack(slot,dst) and int(dst["count"]) < max_s:
				var add_n := mini(max_s - int(dst["count"]), rem)
				merge_stack_age(dst, add_n, float(slot.get("age", 0.0)))
				dst["count"] += add_n
				rem -= add_n
				if rem <= 0:
					break
	if rem > 0:
		for i in range(to_arr.size()):
			if to_arr[i] == null:
				var copy_s: Dictionary = slot.duplicate(true)
				copy_s["count"] = rem
				to_arr[i] = copy_s
				rem = 0
				break
	if rem == 0:
		from_arr[idx] = null
	else:
		slot["count"] = rem
	EventBus.inventory_changed.emit()
	return true

# ==================== 大地图标点管理 ====================

func add_or_cycle_map_marker(tx: int, ty: int) -> void:
	for i in range(map_markers.size()):
		var m: Dictionary = map_markers[i]
		if Vector2(int(m["tx"]), int(m["ty"])).distance_to(Vector2(tx, ty)) <= 4.5:
			# 循环切换标点类型
			var presets := [
				["矿脉", "#ffb74d"],
				["宝箱/遗迹", "#ce93d8"],
				["采集点", "#81c784"],
				["危险", "#ef5350"]
			]
			var cur_lbl := String(m.get("label", "矿脉"))
			var next_i := 0
			for p_i in range(presets.size()):
				if presets[p_i][0] == cur_lbl:
					next_i = (p_i + 1) % presets.size()
					break
			m["label"] = presets[next_i][0]
			m["color"] = presets[next_i][1]
			SfxManager.play("ui_click")
			EventBus.map_markers_changed.emit()
			return

	if map_markers.size() >= 24:
		map_markers.pop_front()
	map_markers.append({
		"tx": tx,
		"ty": ty,
		"label": "矿脉",
		"color": "#ffb74d"
	})
	SfxManager.play("ui_click")
	EventBus.map_markers_changed.emit()

func remove_map_marker_near(tx: int, ty: int) -> void:
	for i in range(map_markers.size() - 1, -1, -1):
		var m: Dictionary = map_markers[i]
		if Vector2(int(m["tx"]), int(m["ty"])).distance_to(Vector2(tx, ty)) <= 5.5:
			map_markers.remove_at(i)
			SfxManager.play("ui_click")
			EventBus.map_markers_changed.emit()
			return

# ==================== 数值结算与存档序列化 ====================

func modify_stats(d_hp: float, d_hunger: float) -> void:
	hp = clampf(hp + d_hp, 0.0, max_hp)
	hunger = clampf(hunger + d_hunger, 0.0, max_hunger)
	EventBus.player_stats_changed.emit(hp, max_hp, hunger, max_hunger, gold)

func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	EventBus.player_stats_changed.emit(hp, max_hp, hunger, max_hunger, gold)

func settle_new_day(slept_in_tent: bool, season_switched: bool = false) -> void:
	daily_shop_counts.clear()

	var shipping_income := 0
	for i in range(shipping_bin.size()):
		var slot = shipping_bin[i]
		if slot != null:
			var price := ItemDB.slot_price(slot)
			shipping_income += price * int(slot["count"])
			shipping_bin[i] = null
	last_shipping_income = shipping_income
	if shipping_income > 0:
		add_gold(shipping_income)
		SfxManager.play("coin")

	if slept_in_tent:
		if hunger < 70.0:
			hunger = 70.0
		modify_stats(50.0, 0.0)

	if world_node != null:
		world_node.on_new_day(TimeManager.day, TimeManager.is_wet_weather(), TimeManager.get_season())

	var msg := "【%s 第 %d 天】（%s）" % [TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.get_weather_cn()]
	if season_switched:
		msg = "季节更替！欢迎进入" + msg
	if TimeManager.is_wet_weather():
		msg += " — 雨雪已自动滋润农田！"
	if shipping_income > 0:
		msg += " 出货收入 +%d 金！" % shipping_income
	EventBus.toast_requested.emit(msg, Color("#ffd54f"))
	EventBus.day_settled.emit(TimeManager.day, TimeManager.weather, shipping_income)

	SaveManager.auto_save()

func serialize_player() -> Dictionary:
	var pos := [0.0, 0.0]
	var respawn := [0.0, 0.0]
	if player_node != null:
		pos = [player_node.global_position.x, player_node.global_position.y]
		respawn = [player_node.respawn_position.x, player_node.respawn_position.y]
	return {
		"pos": pos,
		"respawn_pos": respawn,
		"hp": hp,
		"hunger": hunger,
		"gold": gold,
		"selected_slot": selected_slot,
		"purchased_upgrades": purchased_upgrades.duplicate(),
		"daily_shop_counts": daily_shop_counts.duplicate(),
		"inventory": inventory.duplicate(true),
		"equipment": equipment.duplicate(true),
		"appearance": appearance.duplicate(),
		"active_buffs": active_buffs.duplicate(true),
		"map_markers": map_markers.duplicate(true),
		"shipping_bin": shipping_bin.duplicate(true)
	}

func load_player_dict(d: Dictionary) -> void:
	_load_appearance(d.get("appearance",{}))
	purchased_upgrades = d.get("purchased_upgrades", []).duplicate()
	daily_shop_counts = d.get("daily_shop_counts", {}).duplicate()
	active_buffs = d.get("active_buffs", {}).duplicate(true)
	map_markers = d.get("map_markers", []).duplicate(true)

	equipment.clear()
	var loaded_eq: Dictionary = d.get("equipment", {})
	for s in EQUIP_SLOTS:
		equipment[s] = loaded_eq.get(s, null)

	ensure_inventory_size()
	max_hunger = 150.0
	hp = clampf(float(d.get("hp", 100.0)), 0.0, max_hp)
	hunger = clampf(float(d.get("hunger", 150.0)), 0.0, max_hunger)
	gold = int(d.get("gold", 50))
	selected_slot = int(d.get("selected_slot", 0))

	var loaded_inv: Array = d.get("inventory", [])
	inventory.clear()
	inventory.resize(get_inventory_capacity())
	for i in range(mini(inventory.size(), loaded_inv.size())):
		inventory[i] = loaded_inv[i]

	var loaded_ship: Array = d.get("shipping_bin", [])
	shipping_bin.clear()
	shipping_bin.resize(SHIPPING_SLOTS)
	for i in range(mini(shipping_bin.size(), loaded_ship.size())):
		shipping_bin[i] = loaded_ship[i]

	EventBus.equipment_changed.emit()
	EventBus.inventory_changed.emit()
	EventBus.player_stats_changed.emit(hp, max_hp, hunger, max_hunger, gold)
