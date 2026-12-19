extends RefCounted
## 单个角色的持久状态。读写时保持原有字段和各模块持有的容器引用。
const Inventory := preload("res://systems/items/inventory.gd")
const Equipment := preload("res://systems/items/equipment.gd")
const Economy := preload("res://systems/items/economy.gd")
const HOTBAR_SLOTS := Inventory.HOTBAR_SLOTS
const BASE_INVENTORY_SLOTS := Inventory.BASE_INVENTORY_SLOTS
const SHIPPING_SLOTS := Economy.SHIPPING_SLOTS
const EQUIP_SLOTS := Equipment.EQUIP_SLOTS

# 角色只创建一份背包和升级列表。重置和读档时保留引用，避免各模块持有旧存档的数据。
var purchased_upgrades := []
var bag := Inventory.new(purchased_upgrades)
var economy := Economy.new(bag, purchased_upgrades)
var loadout := Equipment.new(bag)

# 玩家核心数值
var max_hp: float = 100.0
var hp: float = 100.0
var max_hunger: float = 150.0
var hunger: float = 150.0
var gold: int:
	get: return economy.gold
	set(value): economy.gold = value
var selected_slot: int = 0

var inventory: Array = bag.inventory
const LOOK_OPTIONS := {
	"style": ["短发","齐肩","卷发"],
	"hair": ["栗棕","茶黑","麦金","靛蓝","莓粉","银灰"],
	"skin": ["暖杏","浅桃","蜜糖","胡桃"],
	"shirt": ["湖蓝","莓红","草绿","金橙"]
}
var appearance: Dictionary = {}
var equipment: Dictionary = loadout.equipment # slot_name -> item dict or null
var active_buffs: Dictionary = loadout.active_buffs # buff_id -> seconds_left
var map_markers: Array = [] # [{tx, ty, label, color}]

var shipping_bin: Array = economy.shipping_bin
var daily_shop_counts: Dictionary = economy.daily_shop_counts

func _init() -> void:
	economy.gold_changed.connect(_publish_stats)

func _publish_stats() -> void:
	EventBus.player_stats_changed.emit(hp, max_hp, hunger, max_hunger, gold)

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

func get_selected_item() -> Variant:
	if selected_slot >= 0 and selected_slot < inventory.size():
		return inventory[selected_slot]
	return null

func set_selected_slot(idx: int) -> void:
	selected_slot = posmod(idx, HOTBAR_SLOTS)
	EventBus.hotbar_selection_changed.emit(selected_slot)

# 大地图标点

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

# 数值结算与存档序列化

func modify_stats(d_hp: float, d_hunger: float) -> void:
	hp = clampf(hp + d_hp, 0.0, max_hp)
	hunger = clampf(hunger + d_hunger, 0.0, max_hunger)
	_publish_stats()

func serialize_player(player_node: Node2D) -> Dictionary:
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
	purchased_upgrades.assign(d.get("purchased_upgrades", []))
	daily_shop_counts.assign(d.get("daily_shop_counts", {}))
	active_buffs.assign(d.get("active_buffs", {}))
	map_markers.assign(d.get("map_markers", []).duplicate(true))

	equipment.clear()
	var loaded_eq: Dictionary = d.get("equipment", {}).duplicate(true)
	for s in EQUIP_SLOTS:
		equipment[s] = loaded_eq.get(s, null)

	max_hunger = 150.0
	hp = clampf(float(d.get("hp", 100.0)), 0.0, max_hp)
	hunger = clampf(float(d.get("hunger", 150.0)), 0.0, max_hunger)
	gold = int(d.get("gold", 50))
	selected_slot = clampi(int(d.get("selected_slot", 0)), 0, HOTBAR_SLOTS - 1)

	var loaded_inv: Array = d.get("inventory", [])
	inventory.clear()
	inventory.resize(bag.get_inventory_capacity())
	for i in range(mini(inventory.size(), loaded_inv.size())):
		inventory[i] = loaded_inv[i].duplicate(true) if loaded_inv[i] != null else null

	var loaded_ship: Array = d.get("shipping_bin", [])
	shipping_bin.clear()
	shipping_bin.resize(SHIPPING_SLOTS)
	for i in range(mini(shipping_bin.size(), loaded_ship.size())):
		shipping_bin[i] = loaded_ship[i].duplicate(true) if loaded_ship[i] != null else null

	EventBus.equipment_changed.emit()
	EventBus.inventory_changed.emit()
	_publish_stats()
