extends RefCounted
## 负责背包容量、堆叠规则、整理和容器转移。批量调用方在全部操作完成后统一发信号。
signal overflowed(item_id: String, count: int)

const HOTBAR_SLOTS := 8
const BASE_INVENTORY_SLOTS := 32
var inventory: Array = []
var _upgrades: Array

func _init(upgrades: Array) -> void:
	_upgrades = upgrades

func counts() -> Dictionary:
	var totals := {}
	for item in inventory:
		if item != null:
			totals[item.id] = int(totals.get(item.id, 0)) + int(item.count)
	return totals

func get_inventory_capacity() -> int:
	var cap := BASE_INVENTORY_SLOTS
	if _upgrades.has("backpack_1"):
		cap += 8
	if _upgrades.has("backpack_2"):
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

func add_item(item_id: String, count: int = 1, custom_meta: Dictionary = {}, notify: bool = true) -> int:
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

	if notify and remaining < count:
		EventBus.inventory_changed.emit()
	return remaining

# 仅供购买和制作等统一结算的操作使用，由调用方在结算结束后通知界面。
# 拾取、木箱和加工站仍使用 add_item() 并自行保管剩余数量。
func add_or_drop(item_id: String, count: int) -> int:
	var extra := add_item(item_id, count, {}, false)
	if extra > 0:
		overflowed.emit(item_id, extra)
	return extra

func count_item(item_id: String) -> int:
	var total := 0
	for slot in inventory:
		if slot != null and slot["id"] == item_id:
			total += int(slot["count"])
	return total

func remove_item(item_id: String, count: int = 1, notify: bool = true) -> bool:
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
	if notify:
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
	_sort_slots(inventory, HOTBAR_SLOTS)

func sort_container_array(arr: Array) -> void:
	_sort_slots(arr, 0)

func _sort_slots(arr: Array, start: int) -> void:
	# 快捷栏参与合并，但始终保留原有顺序。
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
	for i in range(start, arr.size()):
		if arr[i] != null:
			valid.append(arr[i])
			arr[i] = null
	valid.sort_custom(_compare_item_slots)
	for k in range(valid.size()):
		arr[start + k] = valid[k]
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
		transfer_slot_to_array(inventory, i, container_arr, false, false)
		if inventory[i] == null or int(inventory[i]["count"]) < before:
			moved_kinds += 1

	if moved_kinds > 0:
		EventBus.inventory_changed.emit()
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

static func batch_limit(ingredients: Dictionary, totals: Dictionary, requested: int) -> int:
	var limit := maxi(0, requested)
	for id in ingredients:
		var need := int(ingredients[id])
		if need <= 0:
			return 0
		limit = mini(limit, int(totals.get(id, 0)) / need)
	return limit

func material_limit(ingredients: Dictionary, requested: int) -> int:
	return batch_limit(ingredients, counts(), requested)

# 调用点已经按当前物资核定份数，扣料到入包或写入加工任务之间不发送中间状态。
func consume_materials(ingredients: Dictionary, batches: int) -> void:
	for id in ingredients:
		remove_item(id, int(ingredients[id]) * batches, false)

func has_ingredients(ingredients: Dictionary) -> bool:
	for item_id in ingredients.keys():
		if count_item(String(item_id)) < int(ingredients[item_id]):
			return false
	return true

func swap_slots(arr_a: Array, idx_a: int, arr_b: Array, idx_b: int) -> void:
	if idx_a < 0 or idx_a >= arr_a.size() or idx_b < 0 or idx_b >= arr_b.size():
		return
	if is_same(arr_a, arr_b) and idx_a == idx_b:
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

func transfer_slot_to_array(from_arr: Array, idx: int, to_arr: Array, require_sellable: bool = false, notify: bool = true) -> bool:
	return _transfer(from_arr, idx, to_arr, require_sellable, notify, false)

func transfer_single(from_arr: Array, idx: int, to_arr: Array, require_sellable: bool) -> void:
	if _transfer(from_arr, idx, to_arr, require_sellable, true, true):
		SfxManager.play("ui_click")

# 单件转移和整组转移共用同一套出售限制、堆叠、鲜度和星级规则。
func _transfer(from_arr: Array, idx: int, to_arr: Array, require_sellable: bool, notify: bool, single: bool) -> bool:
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
	var requested := 1 if single else int(slot["count"])
	var rem := requested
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
	var moved := requested - rem
	if single and moved <= 0:
		return false
	if moved == int(slot["count"]):
		from_arr[idx] = null
	else:
		slot["count"] = int(slot["count"]) - moved
	if notify:
		EventBus.inventory_changed.emit()
	return true
