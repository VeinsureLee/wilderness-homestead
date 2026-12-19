class_name MainWorld
extends Node2D
## 世界状态、节点生命周期、空间查询与各子系统的统一入口。

const TILE_SIZE := WorldGenerator.TILE_SIZE
const CHUNK_SIZE := WorldGenerator.CHUNK_SIZE

const INTERIOR_W := 14
const INTERIOR_H := 12

const PlayerScript := preload("res://scenes/entities/player.gd")

var ranch := preload("res://scenes/world/ranch.gd").new()
var generator: WorldGenerator
var chunks: Dictionary = {}
var explored_chunks: Dictionary = {}

# 农舍木屋独立室内空间数据
var in_interior: bool = false
var outdoor_return_pos: Vector2 = Vector2.ZERO
var interior_data: Dictionary = {} # {tiles: PackedStringArray, structures: Dictionary}
var _interior_terrain: Node2D
var views := preload("res://scenes/world/world_views.gd").new(self)
# 已有的地形和场景观察者继续共用相同索引，节点增删统一交由 views 处理。
var _active_terrains: Dictionary:
	get: return views.terrains
var _active_views: Dictionary:
	get: return views.outdoor
var _interior_views: Dictionary:
	get: return views.indoor

var atmosphere := preload("res://scenes/world/valley_atmosphere.gd").new()

var terrain_root: Node2D
var ysort_root: Node2D
var overlay_root := preload("res://scenes/world/world_overlay.gd").new(self)
var _floating_texts: Array:
	get: return overlay_root.floating_texts
var ambient_modulate: CanvasModulate

var player: CharacterBody2D

var farmhouse := preload("res://scenes/world/farmhouse.gd").new(self)
var chunk_stream := preload("res://scenes/world/chunk_stream.gd").new(self)
var cultivation := preload("res://scenes/world/cultivation.gd").new(self)
var construction := preload("res://scenes/world/construction.gd").new(self)
var harvest := preload("res://scenes/world/harvest.gd").new(self)
var world_snapshot := preload("res://scenes/world/world_snapshot.gd").new(self)
var inspection := preload("res://scenes/world/inspection.gd").new(self)

func _ready() -> void:
	GameManager.world_node = self
	add_child(ranch)

	terrain_root = Node2D.new()
	terrain_root.name = "TerrainRoot"
	terrain_root.z_index = -10
	add_child(terrain_root)

	_interior_terrain = Node2D.new()
	_interior_terrain.name = "InteriorTerrain"
	_interior_terrain.z_index = -9
	_interior_terrain.visible = false
	_interior_terrain.draw.connect(farmhouse.draw_interior_terrain)
	add_child(_interior_terrain)

	ysort_root = Node2D.new()
	ysort_root.name = "YSortEntities"
	ysort_root.y_sort_enabled = true
	add_child(ysort_root)

	add_child(overlay_root)

	ambient_modulate = CanvasModulate.new()
	ambient_modulate.name = "DayNightModulate"
	add_child(ambient_modulate)

	add_child(atmosphere)
	atmosphere.setup(self)

	EventBus.season_changed.connect(func(_s: String): refresh_all_active_visuals())

func start_world(p_seed: int, save_payload: Dictionary = {}) -> void:
	ranch.reset(self,save_payload.get("world",{}).get("ranch",{}))
	_clear_all_active()
	chunks.clear()
	explored_chunks.clear()
	construction.reset()
	atmosphere.reset(p_seed)
	in_interior = false
	farmhouse.init_default_interior()

	GameManager.world_seed = p_seed
	var version := WorldGenerator.LANDSCAPE_VERSION
	if not save_payload.is_empty():
		version = int(save_payload.get("world", {}).get("landscape_version", 1))
	generator = WorldGenerator.new(p_seed, version)

	for cy in range(4, 8):
		for cx in range(4, 8):
			_ensure_chunk(cx, cy)

	if not save_payload.is_empty():
		apply_world_deltas(save_payload.get("world", {}))

	player = PlayerScript.new()
	ysort_root.add_child(player)
	GameManager.player_node = player

	var spawn_pos := WorldGenerator.get_spawn_world_pos()
	player.global_position = spawn_pos
	player.respawn_position = spawn_pos
	outdoor_return_pos = spawn_pos

	var saved_in_interior := false
	if not save_payload.is_empty():
		var pdict: Dictionary = save_payload.get("player", {})
		var p_arr: Array = pdict.get("pos", [spawn_pos.x, spawn_pos.y])
		var r_arr: Array = pdict.get("respawn_pos", [spawn_pos.x, spawn_pos.y])
		player.global_position = Vector2(float(p_arr[0]), float(p_arr[1]))
		player.respawn_position = Vector2(float(r_arr[0]), float(r_arr[1]))
		var wdict: Dictionary = save_payload.get("world", {})
		var ret_arr: Array = wdict.get("outdoor_return_pos", [spawn_pos.x, spawn_pos.y])
		outdoor_return_pos = Vector2(float(ret_arr[0]), float(ret_arr[1]))
		saved_in_interior = bool(wdict.get("in_interior", false))
		for saved_drop in wdict.get("drops", []):
			DroppedItem.restore(ysort_root, saved_drop)

	if saved_in_interior:
		_set_interior_mode(true, false)
	else:
		# 旧档可能把角色保存在现在有碰撞的藤架上。
		player.global_position = safe_standing_position(player.global_position)
		_set_interior_mode(false, false)

	ambient_modulate.color = _get_effective_ambient()
	EventBus.world_ready.emit()

func _get_effective_ambient() -> Color:
	if in_interior:
		return Color(1.0, 0.96, 0.88, 1.0)
	return TimeManager.get_ambient_color()

func refresh_interior_visuals() -> void:
	views.refresh_indoor()

func refresh_all_active_visuals() -> void:
	views.refresh_outdoor()

func _clear_all_active() -> void:
	# 先退出场景树，使旧世界的掉落物、箭、动物和玩家立即退出各组。
	# 仅 queue_free 会让它们在同帧读档后仍然能够与新角色交互。
	for root in [ysort_root, terrain_root]:
		for node in root.get_children():
			node.queue_free()
			root.remove_child(node)
	GameManager.player_node = null
	player = null
	views.reset()
	chunk_stream.reset()
	overlay_root.reset()

func _process(delta: float) -> void:
	if not GameManager.in_game or player == null:
		return
	ambient_modulate.color = _get_effective_ambient()
	if not in_interior:
		chunk_stream.update_active_chunks(false)

	var advancing := not TimeManager.paused and not GameManager.ui_modal_open
	if advancing:
		construction.tick_campfires_and_furnaces(delta)
		atmosphere.tick(delta)
	overlay_root.tick(delta, advancing)

func spawn_hit_particles(wpos: Vector2, col: Color, count: int = 8) -> void:
	overlay_root.spawn_hit_particles(wpos, col, count)

func spawn_arrow(start_pos: Vector2, dir: Vector2, dmg: int) -> void:
	if in_interior:
		return
	var arr := ArrowProjectile.new()
	ysort_root.add_child(arr)
	arr.setup(start_pos, dir, dmg)

func _spawn_view(kind: String, tile: Vector2i, data: Dictionary) -> void:
	views.spawn(kind, tile, data)

func _remove_view(tile: Vector2i, kind: String) -> void:
	views.remove(tile, kind)

func _refresh_view(tx: int, ty: int, kind: String) -> void:
	views.refresh_at(tx, ty, kind)

func world_to_tile(wpos: Vector2) -> Vector2i:
	return Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))

func tile_to_world_center(tile: Vector2i) -> Vector2:
	return Vector2((tile.x + 0.5) * TILE_SIZE, (tile.y + 0.5) * TILE_SIZE)

func _split_tile(tx: int, ty: int) -> Array:
	return split_tile(tx, ty)

func split_tile(tx: int, ty: int) -> Array:
	return [
		int(floor(float(tx) / CHUNK_SIZE)),
		int(floor(float(ty) / CHUNK_SIZE)),
		posmod(tx, CHUNK_SIZE),
		posmod(ty, CHUNK_SIZE)
	]

func get_tile_type(tx: int, ty: int) -> String:
	if in_interior:
		if tx < 0 or ty < 0 or tx >= INTERIOR_W or ty >= INTERIOR_H:
			return "indoor_wall"
		return interior_data["tiles"][ty * INTERIOR_W + tx]
	return get_outdoor_tile_type(tx, ty)

func get_outdoor_tile_type(tx: int, ty: int) -> String:
	var sp := split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return "water"
	return cdata["tiles"][sp[3] * CHUNK_SIZE + sp[2]]

func get_biome_at(tx: int, ty: int) -> String:
	if in_interior:
		return "home_meadow"
	var sp := split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return "ocean"
	return cdata["biomes"][sp[3] * CHUNK_SIZE + sp[2]]

func set_tile_type(tx: int, ty: int, new_type: String) -> void:
	if in_interior:
		return
	set_outdoor_tile_type(tx, ty, new_type)

func set_outdoor_tile_type(tx: int, ty: int, new_type: String) -> void:
	var sp := split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return
	cdata["tiles"][sp[3] * CHUNK_SIZE + sp[2]] = new_type
	cdata["dirty"] = true
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var ckey := "%d,%d" % [sp[0] + dx, sp[1] + dy]
			views.redraw_terrain(ckey)

func get_prop_at(tx: int, ty: int) -> Dictionary:
	if in_interior:
		return {}
	var sp := split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return {}
	return cdata["props"].get("%d,%d" % [sp[2], sp[3]], {})

func get_crop_at(tx: int, ty: int) -> Dictionary:
	if in_interior:
		return {}
	var sp := split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return {}
	return cdata["crops"].get("%d,%d" % [sp[2], sp[3]], {})

func is_tile_blocked(tx: int, ty: int, for_placement: bool = false) -> bool:
	var ttype := get_tile_type(tx, ty)
	if ttype in ["water", "indoor_wall", "waterfall", "cliff"] or (for_placement and ttype == "bridge"):
		return true
	if in_interior and for_placement and ttype == "indoor_mat":
		return true
	var sinfo := get_structure_info_at(tx, ty)
	if not sinfo.is_empty():
		if for_placement:
			return true
		var sdata: Dictionary = sinfo["data"]
		var sid := String(sdata.get("id", ""))
		if sid == "wood_fence" and bool(sdata.get("gate_open", false)):
			return false
		return true
	var prop := get_prop_at(tx, ty)
	if not prop.is_empty():
		if for_placement:
			return true
		var ptype := String(prop.get("type", ""))
		if ptype in ["tree", "stump", "dead_tree", "rock", "copper_vein", "iron_vein", "gold_vein", "diamond_vein", "ruin_pillar"]:
			return true
	var crop := get_crop_at(tx, ty)
	return not crop.is_empty() and (for_placement or bool(crop.get("trellis", false)))

func safe_standing_position(wpos: Vector2) -> Vector2:
	if is_circle_walkable(wpos,8.5):
		return wpos
	var tile := world_to_tile(wpos)
	var limit := maxi(INTERIOR_W,INTERIOR_H) if in_interior else maxi(WorldGenerator.WORLD_TILES_X,WorldGenerator.WORLD_TILES_Y)
	for radius in range(1,limit):
		var best := wpos
		var distance := INF
		# 逐圈只看边界，优先选离落点最近的可走格，不移动或销毁原有建筑。
		for offset in range(-radius,radius):
			for vector in [Vector2i(offset,-radius),Vector2i(radius,offset),Vector2i(-offset,radius),Vector2i(-radius,-offset)]:
				var candidate := tile_to_world_center(tile+vector)
				var d := wpos.distance_squared_to(candidate)
				if d<distance and is_circle_walkable(candidate,8.5):
					distance = d
					best = candidate
		if distance<INF:
			return best
	return wpos

func is_circle_walkable(wpos: Vector2, radius: float) -> bool:
	for offset in [
		Vector2(-radius, -radius),
		Vector2(radius, -radius),
		Vector2(-radius, radius),
		Vector2(radius, radius)
	]:
		var t := world_to_tile(wpos + offset)
		if is_tile_blocked(t.x, t.y, false):
			return false
	return true

func is_near_heat_source(wpos: Vector2) -> bool:
	if in_interior:
		return true
	for v in views.outdoor.values():
		if not is_instance_valid(v) or v.kind != "structure":
			continue
		var sid := String(v.data_ref.get("id", ""))
		if sid in ["campfire", "stone_furnace"] and float(v.data_ref.get("fuel", 0.0)) > 0.0:
			if wpos.distance_to(v.global_position) <= 6.2 * TILE_SIZE:
				return true
		elif sid in ["cookpot", "farmhouse"]:
			if wpos.distance_to(v.global_position) <= 4.2 * TILE_SIZE:
				return true
	return false

func is_near_light_source(wpos: Vector2) -> bool:
	if in_interior:
		return true
	if is_near_heat_source(wpos):
		return true
	for v in views.outdoor.values():
		if not is_instance_valid(v) or v.kind != "structure":
			continue
		var sid := String(v.data_ref.get("id", ""))
		if sid == "shop_stall" and wpos.distance_to(v.global_position) <= 5.2 * TILE_SIZE:
			return true
		elif sid == "ruin_chest" and not bool(v.data_ref.get("opened", false)) and wpos.distance_to(v.global_position) <= 2.6 * TILE_SIZE:
			return true
	return false

func get_nearby_stations(wpos: Vector2) -> Dictionary:
	var res := {"hand": true, "workbench": false, "campfire": false, "cookpot": false, "furnace": false}
	var max_dist := 2.9 * TILE_SIZE
	var view_dict: Dictionary = views.indoor if in_interior else views.outdoor
	for vkey in view_dict.keys():
		var v: WorldPropView = view_dict[vkey]
		if not is_instance_valid(v) or v.kind != "structure":
			continue
		if wpos.distance_to(v.global_position) <= max_dist:
			var sid := String(v.data_ref.get("id", ""))
			if sid == "workbench":
				res["workbench"] = true
			elif sid == "campfire" and float(v.data_ref.get("fuel", 0.0)) > 0.0:
				res["campfire"] = true
			elif sid == "cookpot":
				res["cookpot"] = true
			elif sid == "stone_furnace":
				res["furnace"] = true
	return res

func spawn_dropped_item(wpos: Vector2, item_id: String, count: int, scatter: bool = true, quality: int = 0) -> void:
	if count <= 0:
		return
	var drop := DroppedItem.new()
	drop.indoor = in_interior
	ysort_root.add_child(drop)
	drop.global_position = wpos
	drop.quality = clampi(quality,0,3)
	drop.setup(item_id, count, scatter)

func spawn_player_dropped_slot(wpos: Vector2, slot_data: Dictionary, qty: int, throw_dir: Vector2) -> void:
	if qty <= 0 or slot_data.is_empty():
		return
	var meta := {}
	for k in ["quality", "durability", "water", "burn_left", "age"]:
		if slot_data.has(k):
			meta[k] = slot_data[k]
	var drop := DroppedItem.new()
	drop.indoor = in_interior
	ysort_root.add_child(drop)
	drop.global_position = wpos
	drop.setup_player_drop(String(slot_data["id"]), qty, throw_dir, meta)

# 室内地形、进出农舍和室内外视图切换。
func enter_farmhouse(house_anchor: Vector2i) -> void:
	farmhouse.enter_farmhouse(house_anchor)

func exit_farmhouse() -> void:
	farmhouse.exit_farmhouse()

func _set_interior_mode(enter: bool, relocate_player: bool) -> void:
	farmhouse.set_interior_mode(enter, relocate_player)

# 发现区块、维护活跃视图、生成与转移野生动物。
func _ensure_chunk(cx: int, cy: int) -> Dictionary:
	return chunk_stream.ensure_chunk(cx, cy)

# 耕地、肥力、灌溉、播种与清晨作物生长。
func trigger_sprinkler_at(tx: int, ty: int, sid: String, show_fx: bool = true) -> int:
	return cultivation.trigger_sprinkler_at(tx, ty, sid, show_fx)

func get_fertility(tx: int, ty: int) -> int:
	return cultivation.get_fertility(tx, ty)

func set_fertility(tx: int, ty: int, amount: int) -> void:
	cultivation.set_fertility(tx, ty, amount)

func fertilize(tx: int, ty: int, item_id: String) -> bool:
	return cultivation.fertilize(tx, ty, item_id)

func till_tile(tx: int, ty: int, silent_fail: bool = false) -> bool:
	return cultivation.till_tile(tx, ty, silent_fail)

func water_tile(tx: int, ty: int, silent_sfx: bool = false) -> bool:
	return cultivation.water_tile(tx, ty, silent_sfx)

func _near_water(tx: int, ty: int) -> bool:
	return cultivation.near_water(tx, ty)

func _flower_bonus(tx: int, ty: int, cdef: Dictionary) -> bool:
	return cultivation.flower_bonus(tx, ty, cdef)

func clear_crop(tx: int, ty: int) -> bool:
	return cultivation.clear_crop(tx, ty)

func sowing_error(tx: int, ty: int, cdef: Dictionary) -> String:
	return cultivation.sowing_error(tx, ty, cdef)

func plant_seed(tx: int, ty: int, seed_item_id: String) -> bool:
	return cultivation.plant_seed(tx, ty, seed_item_id)

func on_new_day(new_day: int, wet_weather: bool, season: String) -> void:
	cultivation.on_new_day(new_day, wet_weather, season)

# 建筑占地、搭建、拆卸及燃料消耗。
func get_structure_info_at(tx: int, ty: int) -> Dictionary:
	return construction.get_structure_info_at(tx, ty)

func can_place_structure(tx: int, ty: int, item_id: String) -> bool:
	return construction.can_place_structure(tx, ty, item_id)

func place_structure(tx: int, ty: int, item_id: String) -> bool:
	return construction.place_structure(tx, ty, item_id)

func dismantle_structure(tx: int, ty: int) -> bool:
	return construction.dismantle_structure(tx, ty)

# 采集、采矿、伐木、作物收获与宝箱掉落。
func hit_prop(tx: int, ty: int, tool_type: String, power: int, tool_tier: int = 1) -> bool:
	return harvest.hit_prop(tx, ty, tool_type, power, tool_tier)

func has_ripe_apple(tx: int, ty: int, tree: Dictionary) -> bool:
	return harvest.has_ripe_apple(tx, ty, tree)

func can_hand_gather(tx: int, ty: int) -> float:
	return harvest.can_hand_gather(tx, ty)

func shake_gather_target(tx: int, ty: int) -> void:
	harvest.shake_gather_target(tx, ty)

func harvest_or_pick(tx: int, ty: int, tool: String = "hand") -> bool:
	return harvest.harvest_or_pick(tx, ty, tool)

func open_ruin_chest(anchor: Vector2i, sdata: Dictionary) -> void:
	harvest.open_ruin_chest(anchor, sdata)

# 保存和恢复已修改区块、地力、牧场与农舍。
func serialize_world_deltas() -> Dictionary:
	return world_snapshot.serialize_world_deltas()

func apply_world_deltas(wdict: Dictionary) -> void:
	world_snapshot.apply_world_deltas(wdict)

# 按地块内容生成悬停信息。
func inspect_tile(tx: int, ty: int) -> Dictionary:
	return inspection.inspect_tile(tx, ty)
