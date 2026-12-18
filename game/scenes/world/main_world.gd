class_name MainWorld
extends Node2D
## 大世界与室内农舍核心控制器
## - 12x12 分块世界、四阶矿脉（铜/铁/金/钻石）、石制熔炉、三级自动洒水器（3×3 / 4×4 / 5×5）
## - 温馨农舍木屋 14×12 独立恒温明亮室内空间（可进出、自由布置家具设施、内置大木床）

const TILE_SIZE := WorldGenerator.TILE_SIZE
const CHUNK_SIZE := WorldGenerator.CHUNK_SIZE
const ACTIVE_RADIUS := 2

const INTERIOR_W := 14
const INTERIOR_H := 12

const PlayerScript := preload("res://scenes/entities/player.gd")
const CreatureScript := preload("res://scenes/entities/creature.gd")

var ranch := preload("res://scenes/world/ranch.gd").new()
var generator: WorldGenerator
var chunks: Dictionary = {}
var explored_chunks: Dictionary = {}

# 农舍木屋独立室内空间数据
var in_interior: bool = false
var outdoor_return_pos: Vector2 = Vector2.ZERO
var interior_data: Dictionary = {} # {tiles: PackedStringArray, structures: Dictionary}
var _interior_terrain: Node2D
var _interior_views: Dictionary = {} # "tx,ty:structure" -> WorldPropView

var _active_terrains: Dictionary = {}
var _active_views: Dictionary = {}
var _chunk_creatures: Dictionary = {}
var _campfire_chunks: Dictionary = {}
var _sprinkler_chunks: Dictionary = {}
var _floating_texts: Array = []
var _burst_particles: Array = []
var _break_fx: Array = []
var atmosphere := preload("res://scenes/world/valley_atmosphere.gd").new()

var terrain_root: Node2D
var ysort_root: Node2D
var overlay_root: Node2D
var ambient_modulate: CanvasModulate

var player: CharacterBody2D
var _current_player_chunk := Vector2i(-999, -999)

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
	_interior_terrain.draw.connect(_draw_interior_terrain)
	add_child(_interior_terrain)

	ysort_root = Node2D.new()
	ysort_root.name = "YSortEntities"
	ysort_root.y_sort_enabled = true
	add_child(ysort_root)

	overlay_root = Node2D.new()
	overlay_root.name = "WorldOverlay"
	overlay_root.z_index = 20
	overlay_root.draw.connect(_draw_world_overlay)
	add_child(overlay_root)

	ambient_modulate = CanvasModulate.new()
	ambient_modulate.name = "DayNightModulate"
	add_child(ambient_modulate)

	add_child(atmosphere)
	atmosphere.setup(self)

	EventBus.floating_text_requested.connect(_on_floating_text_requested)
	EventBus.season_changed.connect(func(_s: String): refresh_all_active_visuals())

func start_world(p_seed: int, save_payload: Dictionary = {}) -> void:
	ranch.reset(self,save_payload.get("world",{}).get("ranch",{}))
	_clear_all_active()
	chunks.clear()
	explored_chunks.clear()
	_campfire_chunks.clear()
	_sprinkler_chunks.clear()
	_burst_particles.clear()
	_floating_texts.clear()
	atmosphere.reset(p_seed)
	in_interior = false
	_current_player_chunk = Vector2i(-999, -999)
	_init_default_interior()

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

	if player != null and is_instance_valid(player):
		player.queue_free()
	player = CharacterBody2D.new()
	player.set_script(PlayerScript)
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

	if saved_in_interior:
		_set_interior_mode(true, false)
	else:
		# 旧档可能把角色保存在现在有碰撞的藤架上。
		player.global_position = safe_standing_position(player.global_position)
		_set_interior_mode(false, false)

	ambient_modulate.color = _get_effective_ambient()
	EventBus.world_ready.emit()

func _init_default_interior() -> void:
	var tiles := PackedStringArray()
	tiles.resize(INTERIOR_W * INTERIOR_H)
	for y in range(INTERIOR_H):
		for x in range(INTERIOR_W):
			var idx := y * INTERIOR_W + x
			if (x == 6 or x == 7) and y == INTERIOR_H - 1:
				tiles[idx] = "indoor_mat" # 底部双格出门红地毯
			elif x == 0 or y == 0 or x == INTERIOR_W - 1 or y == INTERIOR_H - 1:
				tiles[idx] = "indoor_wall"
			else:
				tiles[idx] = "wood_floor"
	var structs := {
		"2,1": {"id": "indoor_bed", "indestructible": true}
	}
	interior_data = {
		"tiles": tiles,
		"structures": structs
	}

# ==================== 进出温馨农舍木屋（独立室内模式） ====================

func enter_farmhouse(house_anchor: Vector2i) -> void:
	if in_interior or player == null:
		return
	outdoor_return_pos = tile_to_world_center(Vector2i(house_anchor.x + 1, house_anchor.y + 3))
	SfxManager.play("ui_click")
	var do_enter := func():
		_set_interior_mode(true, true)
		EventBus.toast_requested.emit("推门进入了温馨农舍（室内恒温明亮，可在屋内自由布置工作台/熔炉/烹饪锅/储物箱）。", Color("#ffe082"))
	if EventBus.transition_requested.get_connections().is_empty():
		do_enter.call()
	else:
		EventBus.transition_requested.emit("door", {"action": do_enter})

func exit_farmhouse() -> void:
	if not in_interior or player == null:
		return
	SfxManager.play("ui_click")
	var do_exit := func():
		_set_interior_mode(false, true)
		EventBus.toast_requested.emit("走出了农舍木屋。", Color("#b2dfdb"))
	if EventBus.transition_requested.get_connections().is_empty():
		do_exit.call()
	else:
		EventBus.transition_requested.emit("door", {"action": do_exit})

func _set_interior_mode(enter: bool, relocate_player: bool) -> void:
	in_interior = enter
	atmosphere.visible = not enter
	terrain_root.visible = not enter
	_interior_terrain.visible = enter

	# 隐藏或恢复室外视图与生物
	for vk in _active_views.keys():
		if is_instance_valid(_active_views[vk]):
			_active_views[vk].visible = not enter
	for ck in _chunk_creatures.keys():
		for mob in _chunk_creatures[ck]:
			if is_instance_valid(mob):
				mob.visible = not enter
				mob.set_physics_process(not enter)

	# 清理旧室内视图并在进屋时重建
	for ivk in _interior_views.keys():
		if is_instance_valid(_interior_views[ivk]):
			_interior_views[ivk].queue_free()
	_interior_views.clear()

	if enter:
		for skey in interior_data["structures"].keys():
			var parts := String(skey).split(",")
			var tx := int(parts[0])
			var ty := int(parts[1])
			var v := WorldPropView.new()
			ysort_root.add_child(v)
			v.setup("structure", Vector2i(tx, ty), interior_data["structures"][skey])
			_interior_views["%d,%d:structure" % [tx, ty]] = v
		_interior_terrain.queue_redraw()
		if relocate_player and player != null:
			player.global_position = safe_standing_position(Vector2(7.0 * TILE_SIZE, (INTERIOR_H - 2.0) * TILE_SIZE))
		if player != null and player.has_method("configure_camera_bounds"):
			player.configure_camera_bounds(true)
	else:
		if relocate_player and player != null:
			player.global_position = safe_standing_position(outdoor_return_pos)
		if player != null and player.has_method("configure_camera_bounds"):
			player.configure_camera_bounds(false)
		_current_player_chunk = Vector2i(-999, -999)
		_update_active_chunks(true)

	EventBus.interior_changed.emit(in_interior)

func _draw_interior_terrain() -> void:
	if interior_data.is_empty():
		return
	var tiles: PackedStringArray = interior_data["tiles"]
	# 屋外深色背景衬底
	_interior_terrain.draw_rect(Rect2(-400, -300, INTERIOR_W * TILE_SIZE + 800, INTERIOR_H * TILE_SIZE + 600), Color(0.06, 0.06, 0.08, 1.0))
	for y in range(INTERIOR_H):
		for x in range(INTERIOR_W):
			var t := tiles[y * INTERIOR_W + x]
			var tex := ArtDB.get_tile_texture(t, x * 7 + y * 13)
			var p := Vector2(x * TILE_SIZE, y * TILE_SIZE)
			if tex != null:
				_interior_terrain.draw_texture(tex, p)
	var font := ThemeDB.fallback_font
	_interior_terrain.draw_string(font, Vector2(6 * TILE_SIZE - 8, (INTERIOR_H - 0.15) * TILE_SIZE + 14), "▼ 按 E 推门外出 ▼", HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color("#ffe082"))

func _get_effective_ambient() -> Color:
	if in_interior:
		return Color(1.0, 0.96, 0.88, 1.0)
	return TimeManager.get_ambient_color()

func refresh_all_active_visuals() -> void:
	for k in _active_terrains.keys():
		if is_instance_valid(_active_terrains[k]):
			_active_terrains[k].queue_redraw()
	for vk in _active_views.keys():
		if is_instance_valid(_active_views[vk]):
			_active_views[vk].refresh()

func _clear_all_active() -> void:
	for k in _active_terrains.keys():
		if is_instance_valid(_active_terrains[k]):
			_active_terrains[k].queue_free()
	_active_terrains.clear()

	for k in _active_views.keys():
		if is_instance_valid(_active_views[k]):
			_active_views[k].queue_free()
	_active_views.clear()

	for ivk in _interior_views.keys():
		if is_instance_valid(_interior_views[ivk]):
			_interior_views[ivk].queue_free()
	_interior_views.clear()

	for k in _chunk_creatures.keys():
		for c in _chunk_creatures[k]:
			if is_instance_valid(c):
				c.queue_free()
	_chunk_creatures.clear()
	_break_fx.clear()

func _process(delta: float) -> void:
	if not GameManager.in_game or player == null:
		return
	ambient_modulate.color = _get_effective_ambient()
	if not in_interior:
		_update_active_chunks(false)

	if not TimeManager.paused and not GameManager.ui_modal_open:
		_tick_campfires_and_furnaces(delta)
		_tick_burst_particles(delta)
		_tick_break_fx(delta)
		atmosphere.tick(delta)

	if not _floating_texts.is_empty():
		for i in range(_floating_texts.size() - 1, -1, -1):
			_floating_texts[i]["age"] += delta
			_floating_texts[i]["pos"].y -= 22.0 * delta
			if float(_floating_texts[i]["age"]) >= 1.1:
				_floating_texts.remove_at(i)
	overlay_root.queue_redraw()

func _tick_break_fx(delta: float) -> void:
	for i in range(_break_fx.size() - 1, -1, -1):
		_break_fx[i]["age"] = float(_break_fx[i]["age"]) + delta
		if float(_break_fx[i]["age"]) >= float(_break_fx[i]["dur"]):
			_break_fx.remove_at(i)

func _tick_burst_particles(delta: float) -> void:
	for i in range(_burst_particles.size() - 1, -1, -1):
		var pt: Dictionary = _burst_particles[i]
		pt["age"] = float(pt["age"]) + delta
		pt["pos"] += pt["vel"] * delta
		pt["vel"] = (pt["vel"] as Vector2).move_toward(Vector2(0, 75.0), 210.0 * delta)
		if float(pt["age"]) >= float(pt["max_age"]):
			_burst_particles.remove_at(i)

func spawn_hit_particles(wpos: Vector2, col: Color, count: int = 8) -> void:
	for _i in range(count):
		var ang := randf_range(-PI * 0.95, -0.05) if randf() < 0.7 else randf() * TAU
		var spd := randf_range(38.0, 115.0)
		_burst_particles.append({
			"pos": wpos + Vector2(randf_range(-6.0, 6.0), randf_range(-10.0, 2.0)),
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"col": col.lightened(randf_range(-0.1, 0.2)),
			"size": randf_range(2.0, 3.6),
			"age": 0.0,
			"max_age": randf_range(0.28, 0.52)
		})

func spawn_arrow(start_pos: Vector2, dir: Vector2, dmg: int) -> void:
	if in_interior:
		return
	var arr := ArrowProjectile.new()
	ysort_root.add_child(arr)
	arr.setup(start_pos, dir, dmg)

func _tick_campfires_and_furnaces(delta: float) -> void:
	var camp_rate := (1.35 if TimeManager.is_wet_weather() else 1.0) * TimeManager.speed_multiplier
	var furnace_idle_rate := 0.15 * TimeManager.speed_multiplier
	for ckey in _campfire_chunks.keys():
		var cdata: Dictionary = chunks.get(ckey, {})
		if cdata.is_empty():
			continue
		var structs: Dictionary = cdata["structures"]
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		for skey in structs.keys():
			var s: Dictionary = structs[skey]
			var sid := String(s.get("id", ""))
			if sid in ["campfire", "stone_furnace"]:
				var old_fuel := float(s.get("fuel", 0.0))
				if old_fuel > 0.0:
					var rate := camp_rate if sid == "campfire" else furnace_idle_rate
					var new_fuel := maxf(0.0, old_fuel - rate * delta)
					s["fuel"] = new_fuel
					if old_fuel > 0.0 and new_fuel <= 0.0:
						var sp := String(skey).split(",")
						_refresh_view(cx * CHUNK_SIZE + int(sp[0]), cy * CHUNK_SIZE + int(sp[1]), "structure")

	# 室内熔炉余火缓慢衰减
	for skey2 in interior_data.get("structures", {}).keys():
		var s2: Dictionary = interior_data["structures"][skey2]
		if s2.get("id", "") == "stone_furnace":
			var of2 := float(s2.get("fuel", 0.0))
			if of2 > 0.0:
				var nf2 := maxf(0.0, of2 - furnace_idle_rate * delta)
				s2["fuel"] = nf2
				if nf2 <= 0.0 and _interior_views.has(skey2 + ":structure"):
					_interior_views[skey2 + ":structure"].refresh()

func _ensure_chunk(cx: int, cy: int) -> Dictionary:
	if cx < 0 or cy < 0 or cx >= WorldGenerator.WORLD_CHUNKS_X or cy >= WorldGenerator.WORLD_CHUNKS_Y:
		return {}
	var key := "%d,%d" % [cx, cy]
	if not chunks.has(key):
		chunks[key] = generator.generate_chunk(cx, cy)
	return chunks[key]

func _update_active_chunks(force: bool) -> void:
	if in_interior:
		return
	var ptile := world_to_tile(player.global_position)
	var pchunk := Vector2i(int(floor(float(ptile.x) / CHUNK_SIZE)), int(floor(float(ptile.y) / CHUNK_SIZE)))
	if not force and pchunk == _current_player_chunk:
		return
	_current_player_chunk = pchunk

	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var ecx := pchunk.x + dx
			var ecy := pchunk.y + dy
			if ecx >= 0 and ecy >= 0 and ecx < WorldGenerator.WORLD_CHUNKS_X and ecy < WorldGenerator.WORLD_CHUNKS_Y:
				var ekey := "%d,%d" % [ecx, ecy]
				if not explored_chunks.has(ekey):
					explored_chunks[ekey] = true
					_ensure_chunk(ecx, ecy)
					EventBus.chunk_explored.emit(Vector2i(ecx, ecy))

	var needed := {}
	for dy in range(-ACTIVE_RADIUS, ACTIVE_RADIUS + 1):
		for dx in range(-ACTIVE_RADIUS, ACTIVE_RADIUS + 1):
			var cx := pchunk.x + dx
			var cy := pchunk.y + dy
			if cx >= 0 and cy >= 0 and cx < WorldGenerator.WORLD_CHUNKS_X and cy < WorldGenerator.WORLD_CHUNKS_Y:
				needed["%d,%d" % [cx, cy]] = Vector2i(cx, cy)

	for existing_key in _active_terrains.keys():
		if not needed.has(existing_key):
			_unload_chunk_visuals(existing_key)

	for nkey in needed.keys():
		if not _active_terrains.has(nkey):
			_load_chunk_visuals(needed[nkey])

func _load_chunk_visuals(coord: Vector2i) -> void:
	var key := "%d,%d" % [coord.x, coord.y]
	var cdata := _ensure_chunk(coord.x, coord.y)
	if cdata.is_empty():
		return

	var terrain := ChunkTerrain.new()
	terrain_root.add_child(terrain)
	terrain.setup(coord, cdata)
	_active_terrains[key] = terrain

	var base_tx := coord.x * CHUNK_SIZE
	var base_ty := coord.y * CHUNK_SIZE

	for pkey in cdata["props"].keys():
		var parts := String(pkey).split(",")
		_spawn_view("prop", Vector2i(base_tx + int(parts[0]), base_ty + int(parts[1])), cdata["props"][pkey])

	for ckey in cdata["crops"].keys():
		var parts := String(ckey).split(",")
		_spawn_view("crop", Vector2i(base_tx + int(parts[0]), base_ty + int(parts[1])), cdata["crops"][ckey])

	for skey in cdata["structures"].keys():
		var parts := String(skey).split(",")
		_spawn_view("structure", Vector2i(base_tx + int(parts[0]), base_ty + int(parts[1])), cdata["structures"][skey])

	_spawn_chunk_creatures(coord, cdata)

func _unload_chunk_visuals(key: String) -> void:
	if _active_terrains.has(key):
		if is_instance_valid(_active_terrains[key]):
			_active_terrains[key].queue_free()
		_active_terrains.erase(key)

	var parts := key.split(",")
	var cx := int(parts[0])
	var cy := int(parts[1])
	var x0 := cx * CHUNK_SIZE
	var x1 := x0 + CHUNK_SIZE
	var y0 := cy * CHUNK_SIZE
	var y1 := y0 + CHUNK_SIZE

	var to_remove: Array[String] = []
	for vkey in _active_views.keys():
		var v: WorldPropView = _active_views[vkey]
		if is_instance_valid(v):
			if v.tile_coord.x >= x0 and v.tile_coord.x < x1 and v.tile_coord.y >= y0 and v.tile_coord.y < y1:
				v.queue_free()
				to_remove.append(vkey)
		else:
			to_remove.append(vkey)
	for k in to_remove:
		_active_views.erase(k)

	if _chunk_creatures.has(key):
		for c in _chunk_creatures[key]:
			if is_instance_valid(c):
				c.queue_free()
		_chunk_creatures.erase(key)

func _spawn_chunk_creatures(coord: Vector2i, cdata: Dictionary) -> void:
	var key := "%d,%d" % [coord.x, coord.y]
	var center_biome := String(cdata["biomes"][8 * CHUNK_SIZE + 8])
	var bdef := ItemDB.get_biome(center_biome)
	if bdef.is_empty() or bool(bdef.get("safe_zone", false)):
		return
	var creature_defs: Array = bdef.get("creatures", [])
	creature_defs = creature_defs.duplicate()
	creature_defs = creature_defs.filter(func(row): return not row.id in ["wild_rabbit","rock_boar"])
	for c in ItemDB.animals.values():
		if c.zone==center_biome and c.weight>0:
			creature_defs.append({"id":c.animal_id,"chance_per_chunk":c.weight,"max_per_chunk":2 if c.animal_id in ["wolf","wild_rabbit"] else 1})

	var spawned: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(GameManager.world_seed, coord.x * 13 + TimeManager.day, coord.y * 29))

	var nest_rng := RandomNumberGenerator.new()
	nest_rng.seed = hash(Vector3i(GameManager.world_seed,coord.x,coord.y))
	if center_biome!="rocky_mine" and nest_rng.randf()<0.35:
		# 先在区块内找岸边空地，避免只有随机落点恰好临水才有水禽蛋。
		var offset := nest_rng.randi_range(0,195)
		for n in 196:
			var index := (n+offset)%196
			var shore := coord*CHUNK_SIZE+Vector2i(1+index%14,1+floori(index/14.0))
			if _near_water(shore.x,shore.y) and not is_tile_blocked(shore.x,shore.y,true):
				ranch.place_nest(center_biome,shore)
				break
	if nest_rng.randf()<0.46:
		for step in 12:
			var nt := coord*CHUNK_SIZE+Vector2i(nest_rng.randi_range(1,14),nest_rng.randi_range(1,14))
			if not is_tile_blocked(nt.x,nt.y,true):
				ranch.place_nest(center_biome,nt)
				break
	for cdef in creature_defs:
		if rng.randf() <= float(cdef.get("chance_per_chunk", 0.5)):
			var count := rng.randi_range(1, int(cdef.get("max_per_chunk", 1)))
			if cdef.id=="bison":
				count = rng.randi_range(3,5)
			if cdef.id=="bee":
				count = rng.randi_range(3,4)
			for _i in range(count):
				for _attempt in range(8):
					var lx := rng.randi_range(2, CHUNK_SIZE - 3)
					var ly := rng.randi_range(2, CHUNK_SIZE - 3)
					var tx := coord.x * CHUNK_SIZE + lx
					var ty := coord.y * CHUNK_SIZE + ly
					if not is_tile_blocked(tx, ty, false):
						var wpos := tile_to_world_center(Vector2i(tx, ty))
						if player != null and wpos.distance_to(player.global_position) < 180.0:
							continue
						var mob := CharacterBody2D.new()
						mob.set_script(CreatureScript)
						ysort_root.add_child(mob)
						mob.setup(String(cdef["id"]), wpos)
						spawned.append(mob)
						break
	_chunk_creatures[key] = spawned

func _spawn_view(kind: String, tile: Vector2i, data: Dictionary) -> void:
	if in_interior and kind == "structure":
		var ivkey := "%d,%d:structure" % [tile.x, tile.y]
		if _interior_views.has(ivkey) and is_instance_valid(_interior_views[ivkey]):
			_interior_views[ivkey].queue_free()
		var iv := WorldPropView.new()
		ysort_root.add_child(iv)
		iv.setup("structure", tile, data)
		_interior_views[ivkey] = iv
		return

	var vkey := "%d,%d:%s" % [tile.x, tile.y, kind]
	if _active_views.has(vkey) and is_instance_valid(_active_views[vkey]):
		_active_views[vkey].queue_free()
	var view := WorldPropView.new()
	ysort_root.add_child(view)
	view.setup(kind, tile, data)
	view.visible = not in_interior
	_active_views[vkey] = view

func _remove_view(tile: Vector2i, kind: String) -> void:
	if in_interior and kind == "structure":
		var ivkey := "%d,%d:structure" % [tile.x, tile.y]
		if _interior_views.has(ivkey):
			if is_instance_valid(_interior_views[ivkey]):
				_interior_views[ivkey].queue_free()
			_interior_views.erase(ivkey)
		return
	var vkey := "%d,%d:%s" % [tile.x, tile.y, kind]
	if _active_views.has(vkey):
		if is_instance_valid(_active_views[vkey]):
			_active_views[vkey].queue_free()
		_active_views.erase(vkey)

func _refresh_view(tx: int, ty: int, kind: String) -> void:
	if in_interior and kind == "structure":
		var ivkey := "%d,%d:structure" % [tx, ty]
		if _interior_views.has(ivkey) and is_instance_valid(_interior_views[ivkey]):
			_interior_views[ivkey].refresh()
		return
	var vkey := "%d,%d:%s" % [tx, ty, kind]
	if _active_views.has(vkey) and is_instance_valid(_active_views[vkey]):
		_active_views[vkey].refresh()

func _is_chunk_active(cx: int, cy: int) -> bool:
	return (not in_interior) and _active_terrains.has("%d,%d" % [cx, cy])

# ==================== 坐标与查询接口（自动适配室外世界 / 室内农舍） ====================

func world_to_tile(wpos: Vector2) -> Vector2i:
	return Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))

func tile_to_world_center(tile: Vector2i) -> Vector2:
	return Vector2((tile.x + 0.5) * TILE_SIZE, (tile.y + 0.5) * TILE_SIZE)

func _split_tile(tx: int, ty: int) -> Array:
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
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return "water"
	return cdata["tiles"][sp[3] * CHUNK_SIZE + sp[2]]

func get_biome_at(tx: int, ty: int) -> String:
	if in_interior:
		return "home_meadow"
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return "ocean"
	return cdata["biomes"][sp[3] * CHUNK_SIZE + sp[2]]

func set_tile_type(tx: int, ty: int, new_type: String) -> void:
	if in_interior:
		return
	set_outdoor_tile_type(tx, ty, new_type)

func set_outdoor_tile_type(tx: int, ty: int, new_type: String) -> void:
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return
	cdata["tiles"][sp[3] * CHUNK_SIZE + sp[2]] = new_type
	cdata["dirty"] = true
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var ckey := "%d,%d" % [sp[0] + dx, sp[1] + dy]
			if _active_terrains.has(ckey) and is_instance_valid(_active_terrains[ckey]):
				_active_terrains[ckey].queue_redraw()

func get_prop_at(tx: int, ty: int) -> Dictionary:
	if in_interior:
		return {}
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return {}
	return cdata["props"].get("%d,%d" % [sp[2], sp[3]], {})

func get_crop_at(tx: int, ty: int) -> Dictionary:
	if in_interior:
		return {}
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return {}
	return cdata["crops"].get("%d,%d" % [sp[2], sp[3]], {})

func get_structure_info_at(tx: int, ty: int) -> Dictionary:
	if in_interior:
		var istructs: Dictionary = interior_data.get("structures", {})
		for oy in range(0, -3, -1):
			for ox in range(0, -3, -1):
				var ax := tx + ox
				var ay := ty + oy
				var ikey := "%d,%d" % [ax, ay]
				if istructs.has(ikey):
					var s: Dictionary = istructs[ikey]
					var sz := _get_structure_size(String(s.get("id", "")))
					if tx >= ax and tx < ax + sz.x and ty >= ay and ty < ay + sz.y:
						return {"anchor": Vector2i(ax, ay), "data": s}
		return {}

	for oy in range(0, -4, -1):
		for ox in range(0, -4, -1):
			var ax2 := tx + ox
			var ay2 := ty + oy
			var sp := _split_tile(ax2, ay2)
			var cdata := _ensure_chunk(sp[0], sp[1])
			if cdata.is_empty():
				continue
			var lkey := "%d,%d" % [sp[2], sp[3]]
			if cdata["structures"].has(lkey):
				var s2: Dictionary = cdata["structures"][lkey]
				var sz2 := _get_structure_size(String(s2.get("id", "")))
				if tx >= ax2 and tx < ax2 + sz2.x and ty >= ay2 and ty < ay2 + sz2.y:
					return {"anchor": Vector2i(ax2, ay2), "data": s2}
	return {}

func _get_structure_size(sid: String) -> Vector2i:
	if sid == "shop_stall" or sid == "indoor_bed":
		return Vector2i(2, 2)
	if sid == "farmhouse":
		return Vector2i(3, 3)
	if sid == "ruin_chest":
		return Vector2i(1, 1)
	var def := ItemDB.get_item(sid)
	var arr: Array = def.get("size", [1, 1])
	return Vector2i(int(arr[0]), int(arr[1]))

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
	for vkey in _active_views.keys():
		var v: WorldPropView = _active_views[vkey]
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
	for vkey in _active_views.keys():
		var v: WorldPropView = _active_views[vkey]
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
	var view_dict: Dictionary = _interior_views if in_interior else _active_views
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

func inspect_tile(tx: int, ty: int) -> Dictionary:
	if in_interior and get_tile_type(tx, ty) == "indoor_mat":
		return {"title": "农舍木门", "detail": "按 右键 或 E 推门回到室外庄园", "hp_ratio": -1.0}

	var crop := get_crop_at(tx, ty)
	if not crop.is_empty():
		var cid := String(crop.get("id", "radish"))
		var cdef := ItemDB.get_crop(cid)
		var cname := String(cdef.get("name", cid))
		if cdef.is_empty():
			return {"title": cname, "detail": "未识别的旧作物", "hp_ratio": -1.0}
		var step := CropRules.stage_name(cdef, crop)
		var fertility := get_fertility(tx,ty)
		var heading := "%s · %s  |  %s" % [cname, step, SoilRules.label(fertility)]
		var delta := SoilRules.harvest_delta(cdef)
		if bool(crop.get("mature", false)):
			var detail := "%s · %s · 地力 %+d" % [SoilRules.harvest_tip(cdef), CropRules.repeat_text(cdef),delta]
			if crop.has("quality"):
				heading += "  " + SoilRules.quality_name(crop.quality)
			if int(crop.get("runner_picks",0)) == 1:
				detail += " · 分株 +1"
			if _flower_bonus(tx, ty, cdef):
				detail += " · 授粉 +1"
			elif cdef.growth == "flower" and ItemDB.is_crop_in_season(cid, TimeManager.get_season()):
				detail += "\n盛花引蜂 · 周围 2 格果菜 +1"
			return {"title": heading + "（成熟）", "detail": detail, "hp_ratio": 1.0}
		var ratio := float(SoilRules.progress(crop)) / (10.0*CropRules.cycle_length(cdef,crop))
		var status := "休眠中 · %s 恢复生长" % ItemDB.format_crop_seasons(cid)
		if ItemDB.is_crop_in_season(cid, TimeManager.get_season()):
			var water := "已浇水" if get_tile_type(tx, ty) == "tilled_wet" else "待浇水"
			if cdef.get("water_edge", false) and _near_water(tx, ty):
				water = "临水自灌"
			status = "%s · %s还需 %d 天" % [water, "复收" if crop.get("regrowing", false) else "首收", SoilRules.remaining(cdef, crop, fertility)]
			status += "\n地力需求 %s · 生长速度 %d%%" % [str(int(cdef.min_fertility)) if cdef.min_fertility>0 else "不限", SoilRules.rate(cdef,fertility)*10]
		if CropRules.needs_trellis(cdef):
			status += " · 已搭架"
		return {"title": heading, "detail": status, "hp_ratio": clampf(ratio, 0.04, 0.97)}

	var sinfo := get_structure_info_at(tx, ty)
	if not sinfo.is_empty():
		var sdata: Dictionary = sinfo["data"]
		var sid := String(sdata.get("id", ""))
		if ItemDB.preparations.has(sid):
			var text := KitchenRules.status(sdata)
			return {"title":ItemDB.get_item_name(sid), "detail":text+" · 右键 / E 使用 · K 食谱", "hp_ratio":-1.0}
		match sid:
			"campfire":
				var f := float(sdata.get("fuel", 0.0))
				return {
					"title": "篝火（燃烧中）" if f > 0.0 else "篝火（已熄灭）",
					"detail": "剩余燃料 %.0f / 180 秒 · 可添柴或烤食" % f,
					"hp_ratio": clampf(f / 180.0, 0.0, 1.0)
				}
			"stone_furnace":
				var ff := float(sdata.get("fuel", 0.0))
				return {
					"title": "石制熔炉（炉火充沛）" if ff > 0.0 else "石制熔炉（未添燃料）",
					"detail": "炉火热量 %.0f / 240 · 按 E 投入木头/木炭冶炼铜/铁/金锭与钻石" % ff,
					"hp_ratio": clampf(ff / 240.0, 0.0, 1.0)
				}
			"sprinkler_t1", "sprinkler_t2", "sprinkler_t3":
				var sp_sz := int(ItemDB.get_item(sid).get("sprinkler_size", 3))
				return {
					"title": ItemDB.get_item_name(sid),
					"detail": "每日清晨自动浇灌周围 %d×%d（%d格）耕地 · 按 E 可立即手动喷淋一次" % [sp_sz, sp_sz, sp_sz * sp_sz],
					"hp_ratio": -1.0
				}
			"farmhouse":
				return {"title": "温馨农舍木屋", "detail": "按 右键 或 E 推门进入 14×12 恒温室内小屋！", "hp_ratio": -1.0}
			"indoor_bed":
				return {"title": "农舍舒适大木床", "detail": "黄昏或夜晚按 E 睡觉至天亮（+70生命并自动存档）", "hp_ratio": -1.0}
			"ruin_chest":
				var opened := bool(sdata.get("opened", false))
				return {
					"title": "古老遗迹宝箱（已开启）" if opened else "古老遗迹宝箱（未开启！）",
					"detail": "已被搜刮一空" if opened else "靠近按 右键 或 E 开启战利品与稀有装备！",
					"hp_ratio": -1.0
				}
			"shop_stall":
				return {"title": "家园自助货摊", "detail": "按 右键 或 E 购买四季种子与扩容包 / 出售物资", "hp_ratio": -1.0}
			_:
				return {"title": ItemDB.get_item_name(sid), "detail": "可用斧头/镐子拆除", "hp_ratio": -1.0}

	var prop := get_prop_at(tx, ty)
	if not prop.is_empty():
		var ptype := String(prop.get("type", ""))
		var pnames := {
			"tree": "大树（需斧头）",
			"stump": "老树桩（需斧头）",
			"dead_tree": "枯树（需斧头）",
			"tree_sapling": "小树苗（成长中）",
			"rock": "岩石（石镐及以上）",
			"copper_vein": "黄铜矿脉（石镐及以上）",
			"iron_vein": "富铁矿脉（石镐及以上）",
			"gold_vein": "闪金矿脉（需铜镐/铁镐及以上）",
			"diamond_vein": "璀璨原钻矿脉（需铁镐/金镐及以上）",
			"ruin_pillar": "古老遗迹石柱（需镐子）",
			"berry_bush": "野生浆果丛",
			"grass_tuft": "野草丛",
			"wild_flower": "野花",
			"mushroom_patch": "野生蘑菇",
			"wild_radish": "野生萝卜",
			"twig_pile": "散落树枝（空手可捡）",
			"pebble_pile": "散落碎石（空手可捡）"
		}
		var hp := int(prop.get("hp", 1))
		var mhp := maxi(1, int(prop.get("max_hp", hp)))
		var title_s := String(pnames.get(ptype, ptype))
		if ptype == "tree":
			var species := WorldGenerator.tree_species(Vector2i(tx, ty), generator.seed_value, get_biome_at(tx, ty))
			title_s = {"pine": "松树", "maple": "枫树", "apple": "苹果树", "oak": "橡树"}[species] + "（需斧头）"
			if has_ripe_apple(tx, ty, prop):
				return {"title": "苹果树 · 已结果", "detail": "按 E 采摘，夏秋每 3 天结果一次", "hp_ratio": float(hp) / mhp}
		if mhp > 1:
			return {"title": title_s, "detail": "耐久：%d / %d" % [hp, mhp], "hp_ratio": clampf(float(hp) / float(mhp), 0.0, 1.0)}
		var detail_s := "按左键或 E 直接采集"
		if ptype == "berry_bush" and not bool(prop.get("has_fruit", true)):
			detail_s = "浆果已被采摘，过几天会重新结果"
		return {"title": title_s, "detail": detail_s, "hp_ratio": -1.0}

	if get_tile_type(tx,ty) in ["tilled_wet","tilled_dry"]:
		var fertility := get_fertility(tx,ty)
		var wet := "已浇水" if get_tile_type(tx,ty)=="tilled_wet" else "未浇水"
		return {"title":"耕地 · %s / 100" % SoilRules.label(fertility),
			"detail":wet+" · 左键播种或施肥 · G 查看作物需求", "hp_ratio":fertility/100.0}
	return {}

# ==================== 世界交互操作（四阶矿脉、三级洒水器、农舍建造） ====================

func spawn_dropped_item(wpos: Vector2, item_id: String, count: int, scatter: bool = true, quality: int = 0) -> void:
	if count <= 0:
		return
	var drop := DroppedItem.new()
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
	ysort_root.add_child(drop)
	drop.global_position = wpos
	drop.setup_player_drop(String(slot_data["id"]), qty, throw_dir, meta)

func hit_prop(tx: int, ty: int, tool_type: String, power: int, tool_tier: int = 1) -> bool:
	if in_interior:
		return false
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return false
	var lkey := "%d,%d" % [sp[2], sp[3]]
	if not cdata["props"].has(lkey):
		return false
	var prop: Dictionary = cdata["props"][lkey]
	var ptype := String(prop.get("type", ""))
	var center_pos := tile_to_world_center(Vector2i(tx, ty))

	if ptype in ["tree", "stump", "dead_tree", "tree_sapling"]:
		if tool_type != "axe":
			EventBus.toast_requested.emit("需要装备【斧头】才能砍伐树木。", Color("#ffb74d"))
			return false
		SfxManager.play("chop")
		var leaf_col := Color("#52ab56")
		if TimeManager.get_season() == "autumn":
			leaf_col = Color("#f28b30")
		elif TimeManager.get_season() == "winter":
			leaf_col = Color("#e0f2f1")
		spawn_hit_particles(center_pos, Color("#8d5a2b"), 5)
		if ptype == "tree":
			spawn_hit_particles(center_pos + Vector2(0, -18), leaf_col, 4)
	elif ptype in ["rock", "copper_vein", "iron_vein", "gold_vein", "diamond_vein", "ruin_pillar"]:
		if tool_type != "pickaxe":
			EventBus.toast_requested.emit("需要装备【镐子】才能开采岩石与矿脉。", Color("#ffb74d"))
			return false
		var req_tier := int(prop.get("min_tier", 1))
		if tool_tier < req_tier:
			var req_name := "铜镐/铁镐" if req_tier == 2 else "铁镐/金镐"
			SfxManager.play("error")
			EventBus.toast_requested.emit("当前镐子等级不足！开采该矿脉至少需要【%s】。" % req_name, Color("#ef5350"))
			return false
		SfxManager.play("mine")
		var pcol := Color("#9ba2ae")
		match ptype:
			"copper_vein": pcol = Color("#4db6ac")
			"iron_vein": pcol = Color("#d9824c")
			"gold_vein": pcol = Color("#ffd54f")
			"diamond_vein": pcol = Color("#00e5ff")
		spawn_hit_particles(center_pos, pcol, 7)
	elif ptype == "berry_bush":
		if tool_type != "axe":
			return harvest_or_pick(tx, ty)
		SfxManager.play("chop")
		spawn_hit_particles(center_pos, Color("#3a8c44"), 5)
	else:
		return harvest_or_pick(tx, ty)

	prop["hp"] = int(prop.get("hp", 25)) - power
	cdata["dirty"] = true
	var vkey := "%d,%d:prop" % [tx, ty]
	if _active_views.has(vkey) and is_instance_valid(_active_views[vkey]):
		_active_views[vkey].trigger_hit_shake()

	EventBus.floating_text_requested.emit(center_pos + Vector2(0, -18), "-%d" % power, Color("#ffcc80"))

	if int(prop["hp"]) <= 0:
		var break_tex: Texture2D = null
		if _active_views.has(vkey) and is_instance_valid(_active_views[vkey]):
			break_tex = _active_views[vkey].sprite
		if break_tex == null:
			break_tex = ArtDB.get_prop_texture(ptype)
		if break_tex != null:
			var base_pos := Vector2((tx + 0.5) * TILE_SIZE, (ty + 0.85) * TILE_SIZE)
			if ptype in ["tree", "dead_tree"]:
				var fall_dir := 1.0 if (player == null or center_pos.x >= player.global_position.x) else -1.0
				_break_fx.append({"kind": "tree", "tex": break_tex, "pos": base_pos, "dir": fall_dir, "age": 0.0, "dur": 0.38})
			else:
				_break_fx.append({"kind": "shatter", "tex": break_tex, "pos": base_pos, "age": 0.0, "dur": 0.28})
		cdata["props"].erase(lkey)
		_remove_view(Vector2i(tx, ty), "prop")
		match ptype:
			"tree":
				spawn_dropped_item(center_pos, "wood", randi_range(3, 4))
				spawn_dropped_item(center_pos, "tree_seed", randi_range(1, 2))
			"dead_tree", "stump":
				spawn_dropped_item(center_pos, "wood", randi_range(1, 2))
			"tree_sapling":
				spawn_dropped_item(center_pos, "fiber", 1)
			"rock", "ruin_pillar":
				spawn_dropped_item(center_pos, "stone", randi_range(2, 4))
			"copper_vein":
				spawn_dropped_item(center_pos, "copper_ore", randi_range(2, 3))
				spawn_dropped_item(center_pos, "stone", 1)
			"iron_vein":
				spawn_dropped_item(center_pos, "iron_ore", randi_range(2, 3))
				spawn_dropped_item(center_pos, "stone", 1)
			"gold_vein":
				spawn_dropped_item(center_pos, "gold_ore", randi_range(2, 3))
				spawn_dropped_item(center_pos, "stone", 1)
			"diamond_vein":
				spawn_dropped_item(center_pos, "raw_diamond", randi_range(1, 2))
				spawn_dropped_item(center_pos, "gold_ore", 1)
			"berry_bush":
				spawn_dropped_item(center_pos, "wood", 1)
				if randf() < 0.5:
					spawn_dropped_item(center_pos, "berry_seed", 1)
	return true

func has_ripe_apple(tx: int, ty: int, tree: Dictionary) -> bool:
	if tree.get("type") != "tree" or TimeManager.get_season() not in ["summer", "autumn"]:
		return false
	if TimeManager.day - int(tree.get("picked_day", -10)) < 3:
		return false
	return WorldGenerator.tree_species(Vector2i(tx, ty), generator.seed_value, get_biome_at(tx, ty)) == "apple"

func can_hand_gather(tx: int, ty: int) -> float:
	if in_interior:
		return 0.0
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return 0.0
	var lkey := "%d,%d" % [sp[2], sp[3]]
	if cdata["crops"].has(lkey):
		var crop: Dictionary = cdata["crops"][lkey]
		if bool(crop.get("mature", false)):
			var cdef := ItemDB.get_crop(String(crop.get("id", "")))
			if not cdef.is_empty() and String(cdef.get("harvest_tool", "")) == "hand":
				return 0.30
	if cdata["props"].has(lkey):
		var prop: Dictionary = cdata["props"][lkey]
		var ptype := String(prop.get("type", ""))
		match ptype:
			"tree":
				if has_ripe_apple(tx, ty, prop):
					return 0.34
			"berry_bush":
				if bool(prop.get("has_fruit", true)):
					return 0.34
			"grass_tuft", "wild_flower", "mushroom_patch":
				return 0.30
			"twig_pile", "pebble_pile":
				return 0.36
			"wild_radish":
				return 0.38
	return 0.0

func shake_gather_target(tx: int, ty: int) -> void:
	for k in ["%d,%d:crop" % [tx, ty], "%d,%d:prop" % [tx, ty]]:
		if _active_views.has(k) and is_instance_valid(_active_views[k]):
			_active_views[k].trigger_hit_shake()
	var center_pos := tile_to_world_center(Vector2i(tx, ty))
	var prop := get_prop_at(tx, ty)
	var pcol := Color("#81c784")
	var ptype := String(prop.get("type", ""))
	if ptype == "pebble_pile":
		pcol = Color("#b0bec5")
	elif ptype in ["twig_pile", "wild_radish"]:
		pcol = Color("#a17954")
	elif ptype == "berry_bush":
		pcol = Color("#e57373")
	spawn_hit_particles(center_pos + Vector2(0, -6), pcol, 3)

func harvest_or_pick(tx: int, ty: int, tool: String = "hand") -> bool:
	if in_interior:
		return false
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return false
	var lkey := "%d,%d" % [sp[2], sp[3]]
	var center_pos := tile_to_world_center(Vector2i(tx, ty))
	var autumn_bonus := 1 if (TimeManager.get_season() == "autumn" and randf() < 0.30) else 0

	if cdata["crops"].has(lkey):
		var crop: Dictionary = cdata["crops"][lkey]
		if bool(crop.get("mature", false)):
			var cid := String(crop["id"])
			var cdef := ItemDB.get_crop(cid)
			if cdef.is_empty():
				return false
			if tool != cdef.harvest_tool:
				if tool == "hand":
					EventBus.toast_requested.emit(cdef.name + "需要" + SoilRules.harvest_tip(cdef) + "。", Color("#ffe0a3"))
				return false
			var soil_value := get_fertility(tx,ty)
			var grade := int(crop.get("quality",0))
			if not crop.has("quality"):
				grade = SoilRules.grade(soil_value,randi_range(0,99))
			var pollinated := _flower_bonus(tx, ty, cdef)
			var qty := randi_range(int(cdef.yield_min), int(cdef.yield_max)) + autumn_bonus + int(pollinated)
			spawn_dropped_item(center_pos, String(cdef.produce_id), qty, true, grade)
			if cid=="wheat":
				spawn_dropped_item(center_pos,"fiber",2)
			var delta := SoilRules.harvest_delta(cdef)
			set_fertility(tx,ty,soil_value+delta)
			if delta > 0:
				EventBus.floating_text_requested.emit(center_pos - Vector2(0,24),"豆科养地 +%d" % (get_fertility(tx,ty)-soil_value),Color("#ccf392"))
			var runner: bool = cdef.growth == "runner"
			var new_plant := false
			if runner:
				# 走茎每两茬育出一株子苗。以同种种子入包，把种植位置留给玩家选择。
				var picks := int(crop.get("runner_picks", 0)) + 1
				crop["runner_picks"] = picks % 2
				new_plant = picks == 2
			if new_plant or (not runner and randf() < float(cdef.bonus_seed_chance)):
				spawn_dropped_item(center_pos, String(cdef.seed_id), 1)
				if new_plant:
					EventBus.floating_text_requested.emit(center_pos - Vector2(0,16), "走茎分株 +1", Color("#d4ffae"))
			if int(cdef.regrow_days) > 0:
				CropRules.start_regrowth(crop)
				_refresh_view(tx, ty, "crop")
			else:
				_remove_crop(tx, ty, cdata, lkey)
			cdata["dirty"] = true
			var soil := CropRules.underground(cdef)
			spawn_hit_particles(center_pos, Color("#c9874a") if soil else Color("#81c784"), 9 if soil else 6)
			if pollinated:
				EventBus.floating_text_requested.emit(center_pos, "授粉 +1", Color("#ffe190"))
			SfxManager.play("till" if soil else "pickup")
			return true

	if tool != "hand":
		return false
	if cdata["props"].has(lkey):
		var prop: Dictionary = cdata["props"][lkey]
		var ptype := String(prop.get("type", ""))
		match ptype:
			"tree":
				if has_ripe_apple(tx, ty, prop):
					prop["picked_day"] = TimeManager.day
					cdata["dirty"] = true
					_refresh_view(tx, ty, "prop")
					spawn_dropped_item(center_pos, "apple", 1 + autumn_bonus)
					spawn_hit_particles(center_pos + Vector2(0, -32), Color("#ff6945"), 4)
					SfxManager.play("pickup")
					return true
			"berry_bush":
				if bool(prop.get("has_fruit", true)):
					prop["has_fruit"] = false
					prop["regrow"] = 0
					cdata["dirty"] = true
					_refresh_view(tx, ty, "prop")
					spawn_dropped_item(center_pos, "berry", randi_range(2, 3) + autumn_bonus)
					if randf() < 0.22:
						spawn_dropped_item(center_pos, "berry_seed", 1)
					spawn_hit_particles(center_pos, Color("#e53935"), 5)
					SfxManager.play("pickup")
					return true
			"grass_tuft":
				cdata["props"].erase(lkey)
				cdata["dirty"] = true
				_remove_view(Vector2i(tx, ty), "prop")
				spawn_dropped_item(center_pos, "fiber", randi_range(1, 2))
				if randf() < 0.24:
					spawn_dropped_item(center_pos, ItemDB.random_seasonal_seed(TimeManager.get_season()), 1)
				spawn_hit_particles(center_pos, Color("#7cb342"), 5)
				SfxManager.play("pickup")
				return true
			"wild_flower":
				cdata["props"].erase(lkey)
				cdata["dirty"] = true
				_remove_view(Vector2i(tx, ty), "prop")
				spawn_dropped_item(center_pos, "wild_flower", 1)
				SfxManager.play("pickup")
				return true
			"mushroom_patch":
				cdata["props"].erase(lkey)
				cdata["dirty"] = true
				_remove_view(Vector2i(tx, ty), "prop")
				spawn_dropped_item(center_pos, "mushroom", randi_range(1, 2))
				SfxManager.play("pickup")
				return true
			"wild_radish":
				cdata["props"].erase(lkey)
				cdata["dirty"] = true
				_remove_view(Vector2i(tx, ty), "prop")
				spawn_dropped_item(center_pos, "radish", 1)
				spawn_dropped_item(center_pos, "radish_seed", 1)
				SfxManager.play("pickup")
				return true
			"twig_pile":
				cdata["props"].erase(lkey)
				cdata["dirty"] = true
				_remove_view(Vector2i(tx, ty), "prop")
				spawn_dropped_item(center_pos, "wood", randi_range(1, 2))
				SfxManager.play("pickup")
				return true
			"pebble_pile":
				cdata["props"].erase(lkey)
				cdata["dirty"] = true
				_remove_view(Vector2i(tx, ty), "prop")
				spawn_dropped_item(center_pos, "stone", randi_range(1, 2))
				SfxManager.play("pickup")
				return true
	return false

func open_ruin_chest(anchor: Vector2i, sdata: Dictionary) -> void:
	if bool(sdata.get("opened", false)):
		EventBus.toast_requested.emit("这个古老遗迹宝箱已经开启过了。", Color("#b0bec5"))
		return
	sdata["opened"] = true
	var sp := _split_tile(anchor.x, anchor.y)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if not cdata.is_empty():
		cdata["dirty"] = true
	_refresh_view(anchor.x, anchor.y, "structure")

	var cpos := tile_to_world_center(anchor)
	SfxManager.play("chest_open")
	spawn_hit_particles(cpos, Color("#ffd54f"), 14)

	var bonus_gold := randi_range(45, 95)
	GameManager.add_gold(bonus_gold)
	spawn_dropped_item(cpos, "copper_ingot", randi_range(1, 2))
	spawn_dropped_item(cpos, "gold_ore", randi_range(1, 3))
	if randf() < 0.35:
		spawn_dropped_item(cpos, "raw_diamond", 1)
	spawn_dropped_item(cpos, "arrow", randi_range(10, 16))
	spawn_dropped_item(cpos, ItemDB.random_seasonal_seed(TimeManager.get_season()), randi_range(2, 3))

	var rare_gears := ["miner_helmet", "glow_ring", "harvest_ring", "traveler_cloak", "ranger_leggings", "fur_mantle"]
	var prize_gear: String = rare_gears[randi() % rare_gears.size()]
	spawn_dropped_item(cpos, prize_gear, 1)

	EventBus.toast_requested.emit("开启遗迹宝箱！获得 +%d 金币、贵金属矿石与【%s】！" % [bonus_gold, ItemDB.get_item_name(prize_gear)], Color("#ffe082"))

## 三级自动洒水器执行喷灌（严格对应 3×3 / 4×4 / 5×5）
func trigger_sprinkler_at(tx: int, ty: int, sid: String, show_fx: bool = true) -> int:
	var offsets := ItemDB.get_sprinkler_offsets(sid)
	var watered_cnt := 0
	for off in offsets:
		var ntx := tx + off.x
		var nty := ty + off.y
		if get_outdoor_tile_type(ntx, nty) == "tilled_dry":
			set_outdoor_tile_type(ntx, nty, "tilled_wet")
			watered_cnt += 1
		if show_fx and not in_interior:
			var sp := _split_tile(ntx, nty)
			if _is_chunk_active(sp[0], sp[1]) and randf() < 0.55:
				spawn_hit_particles(tile_to_world_center(Vector2i(ntx, nty)), Color("#4fc3f7"), 2)
	if show_fx and not in_interior:
		SfxManager.play("water")
	return watered_cnt

# 未单独记录的耕格一律按 50 处理，这样旧地图也不需要重建或翻耕。
func get_fertility(tx: int, ty: int) -> int:
	var sp := _split_tile(tx,ty)
	var chunk := _ensure_chunk(sp[0],sp[1])
	var key := "%d,%d" % [sp[2],sp[3]]
	return clampi(int(chunk.get("fertility",{}).get(key,SoilRules.DEFAULT)),0,100)

func set_fertility(tx: int, ty: int, amount: int) -> void:
	if in_interior or get_outdoor_tile_type(tx,ty) not in ["tilled_dry","tilled_wet"]:
		return
	var sp := _split_tile(tx,ty)
	var chunk := _ensure_chunk(sp[0],sp[1])
	var key := "%d,%d" % [sp[2],sp[3]]
	var before := int(chunk.fertility.get(key,SoilRules.DEFAULT))
	var value := clampi(amount,0,100)
	chunk.fertility[key] = value
	chunk.dirty = true
	if _is_chunk_active(sp[0],sp[1]) and SoilRules.band(before) != SoilRules.band(value):
		_active_terrains["%d,%d" % [sp[0],sp[1]]].queue_redraw()

func fertilize(tx: int, ty: int, item_id: String) -> bool:
	var amount := int(ItemDB.get_item(item_id).get("fertility_bonus",0))
	if amount <= 0 or in_interior or get_tile_type(tx,ty) not in ["tilled_dry","tilled_wet"]:
		EventBus.toast_requested.emit("只能在室外耕地上施肥。",Color("#ffb74d"))
		return false
	var previous := get_fertility(tx,ty)
	if previous >= 100:
		EventBus.toast_requested.emit("地力已满，肥料已保留。",Color("#ffeaad"))
		return false
	set_fertility(tx,ty,previous+amount)
	if item_id=="wet_dung":
		water_tile(tx,ty,true)
	var here := tile_to_world_center(Vector2i(tx,ty))
	var now := get_fertility(tx,ty)
	EventBus.floating_text_requested.emit(here,"地力 +%d · %s" % [now-previous,SoilRules.label(now)],Color("#b8ff90"))
	spawn_hit_particles(here,Color("#d6b165"),7)
	SfxManager.play("till")
	return true

func till_tile(tx: int, ty: int, silent_fail: bool = false) -> bool:
	if in_interior:
		return false
	var ttype := get_tile_type(tx, ty)
	if not (ttype in ["grass", "savanna_grass", "forest_floor"]):
		return false
	if not get_prop_at(tx, ty).is_empty() or not get_structure_info_at(tx, ty).is_empty():
		if not silent_fail:
			EventBus.toast_requested.emit("请先清理该地块上的杂物再开垦。", Color("#ffb74d"))
		return false
	set_tile_type(tx, ty, "tilled_wet" if TimeManager.is_wet_weather() else "tilled_dry")
	spawn_hit_particles(tile_to_world_center(Vector2i(tx, ty)), Color("#8b5d36"), 5)
	if not silent_fail:
		SfxManager.play("till")
	return true

func water_tile(tx: int, ty: int, silent_sfx: bool = false) -> bool:
	if in_interior:
		return false
	var ttype := get_tile_type(tx, ty)
	if ttype == "tilled_dry":
		set_tile_type(tx, ty, "tilled_wet")
		spawn_hit_particles(tile_to_world_center(Vector2i(tx, ty)), Color("#4fc3f7"), 5)
		if not silent_sfx:
			SfxManager.play("water")
		return true
	return false

func _near_water(tx: int, ty: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and tx + dx >= 0 and ty + dy >= 0 and tx + dx < WorldGenerator.WORLD_TILES_X and ty + dy < WorldGenerator.WORLD_TILES_Y:
				if get_outdoor_tile_type(tx + dx, ty + dy) in ["water", "waterfall"]:
					return true
	return false

# 按采摘时周围盛开的应季花卉判定。多株不叠加，跨区块也生效。
func _flower_bonus(tx: int, ty: int, cdef: Dictionary) -> bool:
	if not CropRules.benefits_from_flowers(cdef):
		return false
	var r := CropRules.FLOWER_RANGE
	for y in range(ty - r, ty + r + 1):
		for x in range(tx - r, tx + r + 1):
			var neighbor := get_crop_at(x, y)
			if not neighbor.get("mature", false):
				continue
			var flower := ItemDB.get_crop(neighbor.id)
			if flower.get("growth") == "flower" and flower.seasons.has(TimeManager.get_season()):
				return true
	return false

func _remove_crop(tx: int, ty: int, cdata: Dictionary, key: String) -> void:
	var plant: Dictionary = cdata.crops[key]
	cdata.crops.erase(key)
	cdata["dirty"] = true
	_remove_view(Vector2i(tx, ty), "crop")
	if plant.get("trellis", false) and GameManager.add_item("trellis", 1) > 0:
		spawn_dropped_item(tile_to_world_center(Vector2i(tx, ty)), "trellis", 1)

func clear_crop(tx: int, ty: int) -> bool:
	var plant := get_crop_at(tx, ty)
	if plant.is_empty():
		return false
	# 成熟植株先结算本次收成，单收品种此时已经移除。
	if plant.get("mature", false):
		if not harvest_or_pick(tx, ty):
			return false
		if get_crop_at(tx, ty).is_empty():
			return true
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	_remove_crop(tx, ty, cdata, "%d,%d" % [sp[2], sp[3]])
	spawn_hit_particles(tile_to_world_center(Vector2i(tx, ty)), Color("#be824d"), 7)
	SfxManager.play("till")
	if plant.get("trellis", false):
		EventBus.toast_requested.emit("已清株，收回藤架 ×1。", Color("#c5e18c"))
	return true

func sowing_error(tx: int, ty: int, cdef: Dictionary) -> String:
	if in_interior or get_tile_type(tx, ty) not in ["tilled_dry", "tilled_wet"]:
		return "请先用锄头开垦室外土地。"
	if not get_crop_at(tx, ty).is_empty() or not get_prop_at(tx, ty).is_empty() or not get_structure_info_at(tx, ty).is_empty():
		return "这块耕地已被占用。"
	if not cdef.seasons.has(TimeManager.get_season()):
		return "%s 适合在%s播种，种子已保留。" % [cdef.name, ItemDB.format_crop_seasons(cdef.id)]
	if CropRules.needs_trellis(cdef) and player != null:
		var rack_rect := Rect2(Vector2(tx,ty)*TILE_SIZE,Vector2.ONE*TILE_SIZE)
		if rack_rect.grow(8.5).has_point(player.global_position):
			return "藤架会挡路，请先离开这块地再播种。"
	if CropRules.needs_trellis(cdef) and GameManager.count_item("trellis") < 1:
		return "需要 1 座藤架。按 Tab 用木头 ×2 和干草 ×1 制作，或去货摊购买。"
	return ""

func plant_seed(tx: int, ty: int, seed_item_id: String) -> bool:
	if in_interior:
		EventBus.toast_requested.emit("农舍室内地板上无法播种，请前往室外农田。", Color("#ffb74d"))
		return false
	var idef := ItemDB.get_item(seed_item_id)
	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return false
	var lkey := "%d,%d" % [sp[2], sp[3]]

	if bool(idef.get("plant_tree", false)):
		var ttype := get_tile_type(tx, ty)
		if not (ttype in ["grass", "savanna_grass", "forest_floor"]):
			EventBus.toast_requested.emit("树种需要种在草地或林地上。", Color("#ffb74d"))
			return false
		if is_tile_blocked(tx, ty, true):
			return false
		var sapling := WorldGenerator.make_prop_dict("tree_sapling")
		cdata["props"][lkey] = sapling
		cdata["dirty"] = true
		if _is_chunk_active(sp[0], sp[1]):
			_spawn_view("prop", Vector2i(tx, ty), sapling)
		SfxManager.play("till")
		return true

	var crop_id := String(idef.get("crop_id", ""))
	if crop_id.is_empty():
		return false
	var cdef := ItemDB.get_crop(crop_id)
	if cdef.is_empty():
		return false
	var reason := sowing_error(tx, ty, cdef)
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason, Color("#ffb74d"))
		return false
	var rack := CropRules.needs_trellis(cdef)
	if rack and not GameManager.remove_item("trellis", 1):
		return false
	var crop_dict := {"id": crop_id, "days_grown": 0, "mature": false, "trellis": rack}
	if cdef.get("water_edge", false) and _near_water(tx, ty):
		set_outdoor_tile_type(tx, ty, "tilled_wet")
	cdata["crops"][lkey] = crop_dict
	cdata["dirty"] = true
	if _is_chunk_active(sp[0], sp[1]):
		_spawn_view("crop", Vector2i(tx, ty), crop_dict)
	SfxManager.play("pickup")
	return true

func can_place_structure(tx: int, ty: int, item_id: String) -> bool:
	var idef := ItemDB.get_item(item_id)
	if idef.is_empty() or idef.get("category", "") != "structure":
		return false
	if in_interior and idef.get("ranch",false):
		return false
	if in_interior:
		# 室内禁止再套娃放置木屋、露天篝火、洒水器或地板
		if item_id in ["farmhouse", "campfire", "sprinkler_t1", "sprinkler_t2", "sprinkler_t3", "wood_floor", "tent"]:
			return false
	if bool(idef.get("is_floor_tile", false)):
		var ttype := get_tile_type(tx, ty)
		return get_crop_at(tx, ty).is_empty() and ttype not in ["water", "waterfall", "cliff", "bridge", "wood_floor"]
	var sz := _get_structure_size(item_id)
	for dy in range(sz.y):
		for dx in range(sz.x):
			var cx_t := tx + dx
			var cy_t := ty + dy
			if is_tile_blocked(cx_t, cy_t, true):
				return false
			if player != null and bool(idef.get("blocks", true)):
				var tile_rect := Rect2(Vector2(cx_t * TILE_SIZE, cy_t * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
				var p_rect := Rect2(player.global_position - Vector2(8, 8), Vector2(16, 16))
				if tile_rect.intersects(p_rect):
					return false
	return true

func place_structure(tx: int, ty: int, item_id: String) -> bool:
	if not can_place_structure(tx, ty, item_id):
		return false
	var idef := ItemDB.get_item(item_id)
	if bool(idef.get("is_floor_tile", false)):
		set_tile_type(tx, ty, "wood_floor")
		SfxManager.play("chop")
		return true

	var sdict := {"id": item_id}
	if item_id == "campfire":
		sdict["fuel"] = 120.0
	elif item_id == "stone_furnace":
		sdict["fuel"] = 0.0
	elif item_id == "chest":
		var inv := []
		inv.resize(16)
		sdict["inventory"] = inv
	elif ItemDB.preparations.has(item_id):
		sdict["slots"] = [null, null, null, null]
	elif item_id == "wood_fence":
		sdict["gate_open"] = false

	# 室内放置家具设施
	if in_interior:
		interior_data["structures"]["%d,%d" % [tx, ty]] = sdict
		_spawn_view("structure", Vector2i(tx, ty), sdict)
		SfxManager.play("chop")
		return true

	var sp := _split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	var lkey := "%d,%d" % [sp[2], sp[3]]
	var ckey := "%d,%d" % [sp[0], sp[1]]

	if item_id in ["campfire", "stone_furnace"]:
		_campfire_chunks[ckey] = true
	elif int(idef.get("sprinkler_size", 0)) > 0:
		_sprinkler_chunks[ckey] = true
	elif item_id == "tent" and player != null:
		player.respawn_position = tile_to_world_center(Vector2i(tx, ty + 2))
		EventBus.toast_requested.emit("帐篷已搭建，复活点已更新至此！", Color("#81c784"))
	elif item_id == "farmhouse" and player != null:
		player.respawn_position = tile_to_world_center(Vector2i(tx + 1, ty + 3))
		EventBus.toast_requested.emit("温馨农舍木屋已落成！靠近按 E 即可推门进屋，复活点已绑定至门前。", Color("#ffe082"))

	if idef.get("ranch",false):
		ranch.build(item_id,Vector2i(tx,ty))
	cdata["structures"][lkey] = sdict
	cdata["dirty"] = true
	if _is_chunk_active(sp[0], sp[1]):
		_spawn_view("structure", Vector2i(tx, ty), sdict)

	# 洒水器放置当天立即自动喷淋一次周围农田
	if int(idef.get("sprinkler_size", 0)) > 0:
		trigger_sprinkler_at(tx, ty, item_id, true)
	else:
		SfxManager.play("chop")
	return true

func dismantle_structure(tx: int, ty: int) -> bool:
	var sinfo := get_structure_info_at(tx, ty)
	if sinfo.is_empty():
		if not in_interior and get_tile_type(tx, ty) == "wood_floor":
			var b := get_biome_at(tx, ty)
			var g := String(ItemDB.get_biome(b).get("ground_tile", "grass"))
			set_tile_type(tx, ty, g)
			spawn_dropped_item(tile_to_world_center(Vector2i(tx, ty)), "wood_floor", 1)
			SfxManager.play("chop")
			return true
		return false
	var sdata: Dictionary = sinfo["data"]
	if bool(sdata.get("indestructible", false)):
		EventBus.toast_requested.emit("固定设施无法拆除。", Color("#ffb74d"))
		return false

	var anchor: Vector2i = sinfo["anchor"]
	var sid := String(sdata.get("id", ""))

	if not in_interior and not ranch.can_remove(ranch.key_at(anchor)):
		return false
	if sdata.has("job"):
		EventBus.toast_requested.emit("请先等加工完成并领取成品，再拆除设备。", Color("#ffb74d"))
		return false
	if sid == "farmhouse" and interior_data.get("structures", {}).size() > 1:
		EventBus.toast_requested.emit("请先取走农舍木屋内部摆放的家具与木箱后再拆除木屋！", Color("#ef5350"))
		return false

	var center_pos := tile_to_world_center(anchor)
	if sdata.has("inventory"):
		for slot in sdata["inventory"]:
			if slot != null:
				spawn_dropped_item(center_pos, String(slot["id"]), int(slot["count"]), true, int(slot.get("quality",0)))
	if sdata.has("slots"):
		for slot in sdata["slots"]:
			if slot != null:
				spawn_dropped_item(center_pos, String(slot["id"]), int(slot["count"]), true, int(slot.get("quality",0)))

	if in_interior:
		interior_data["structures"].erase("%d,%d" % [anchor.x, anchor.y])
		_remove_view(anchor, "structure")
		# 室内拆除整件返还建筑道具，方便自由挪位置摆家具！
		spawn_dropped_item(center_pos, sid, 1)
		SfxManager.play("chop")
		EventBus.toast_requested.emit("已收回室内设施：%s" % ItemDB.get_item_name(sid), Color("#81c784"))
		return true

	var sp := _split_tile(anchor.x, anchor.y)
	var cdata := _ensure_chunk(sp[0], sp[1])
	var lkey := "%d,%d" % [sp[2], sp[3]]
	cdata["structures"].erase(lkey)
	cdata["dirty"] = true
	_remove_view(anchor, "structure")

	# 洒水器整件收回方便调整田地布局；普通室外建筑返还部分材料
	if sid in ["sprinkler_t1", "sprinkler_t2", "sprinkler_t3"]:
		spawn_dropped_item(center_pos, sid, 1)
		SfxManager.play("chop")
		EventBus.toast_requested.emit("已收回 %s" % ItemDB.get_item_name(sid), Color("#81d4fa"))
		return true

	var recipe := ItemDB.get_recipe_for_structure(sid)
	if not recipe.is_empty():
		var ings: Dictionary = recipe.get("ingredients", {})
		var count_out := maxi(1, int(recipe.get("count", 1)))
		for mat_id in ings.keys():
			var ret := maxi(1, int(ings[mat_id]) / (2 * count_out))
			spawn_dropped_item(center_pos, String(mat_id), ret)
	else:
		spawn_dropped_item(center_pos, "wood", 2)

	SfxManager.play("chop")
	EventBus.toast_requested.emit("已拆除 %s（返还部分材料）" % ItemDB.get_item_name(sid), Color("#ffcc80"))
	return true

# ==================== 每日清晨世界推进（含季节判定 + 三级自动洒水器清晨喷灌） ====================

func on_new_day(new_day: int, wet_weather: bool, season: String) -> void:
	# 第 N 天的浇水在 N+1 日清晨结算，跨季也按浇水当天判断。
	ranch.daily(new_day)
	var yesterday := TimeManager.season_on(new_day - 1)
	for ckey in chunks.keys():
		var cdata: Dictionary = chunks[ckey]
		if not bool(cdata.get("dirty", false)) and not _active_terrains.has(ckey):
			continue
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		var active := _is_chunk_active(cx, cy)
		var tiles: PackedStringArray = cdata["tiles"]
		var terrain_changed := false

		# 1. 先结算昨日湿耕地成长，并重置干湿状态
		for ly in range(CHUNK_SIZE):
			for lx in range(CHUNK_SIZE):
				var idx := ly * CHUNK_SIZE + lx
				var t := tiles[idx]
				if t != "tilled_wet" and t != "tilled_dry":
					continue
				var lkey := "%d,%d" % [lx, ly]
				var tx := cx * CHUNK_SIZE + lx
				var ty := cy * CHUNK_SIZE + ly
				var irrigated := false
				if cdata["crops"].has(lkey):
					var crop: Dictionary = cdata["crops"][lkey]
					var cdef := ItemDB.get_crop(crop.id)
					irrigated = cdef.get("water_edge", false) and _near_water(tx, ty)
					if t == "tilled_wet" and not crop.mature and cdef.get("seasons", []).has(yesterday):
						SoilRules.grow(cdef,crop,int(cdata.fertility.get(lkey,SoilRules.DEFAULT)),crop.id=="rice" and ranch.paddy_bonus(Vector2i(tx,ty)))
						cdata["dirty"] = true
						# 室内过夜也要刷新仍驻留在内存中的室外作物。
						if _active_terrains.has(ckey):
							_refresh_view(tx, ty, "crop")
				var target := "tilled_wet" if wet_weather or irrigated else "tilled_dry"
				if t != target:
					tiles[idx] = target
					terrain_changed = true
					cdata["dirty"] = true

		# 2. 树苗与浆果丛自然生长
		for pkey in cdata["props"].keys():
			var prop: Dictionary = cdata["props"][pkey]
			var ptype := String(prop.get("type", ""))
			var pp := String(pkey).split(",")
			var tx2 := cx * CHUNK_SIZE + int(pp[0])
			var ty2 := cy * CHUNK_SIZE + int(pp[1])
			if active and ptype == "tree" and prop.has("picked_day") and new_day - int(prop["picked_day"]) == 3:
				_refresh_view(tx2, ty2, "prop")
			if ptype == "tree_sapling" and season != "winter":
				prop["grow_days"] = int(prop.get("grow_days", 0)) + 1
				if int(prop["grow_days"]) >= 4:
					cdata["props"][pkey] = WorldGenerator.make_prop_dict("tree")
					if active:
						_spawn_view("prop", Vector2i(tx2, ty2), cdata["props"][pkey])
			elif ptype == "berry_bush" and not bool(prop.get("has_fruit", true)) and season != "winter":
				prop["regrow"] = int(prop.get("regrow", 0)) + 1
				if int(prop["regrow"]) >= 3:
					prop["has_fruit"] = true
					prop["regrow"] = 0
					if active:
						_refresh_view(tx2, ty2, "prop")

		# 3. 生态自然资源再生
		var center_b := String(cdata["biomes"][8 * CHUNK_SIZE + 8])
		var bdef := ItemDB.get_biome(center_b)
		var regen_days := int(bdef.get("regen_days", 3))
		if season == "spring":
			regen_days = maxi(1, regen_days - 1)
		if regen_days > 0 and (new_day % regen_days == 0) and cdata["props"].size() < 26:
			var lx2 := randi_range(1, CHUNK_SIZE - 2)
			var ly2 := randi_range(1, CHUNK_SIZE - 2)
			var lkey2 := "%d,%d" % [lx2, ly2]
			var tx3 := cx * CHUNK_SIZE + lx2
			var ty3 := cy * CHUNK_SIZE + ly2
			var t3 := tiles[ly2 * CHUNK_SIZE + lx2]
			if not cdata["props"].has(lkey2) and not cdata["crops"].has(lkey2) and not cdata["structures"].has(lkey2):
				if t3 in ["grass", "savanna_grass", "forest_floor", "rock_ground"]:
					var weights: Dictionary = bdef.get("prop_weights", {})
					var wkeys := weights.keys()
					if not wkeys.is_empty():
						var cand := String(wkeys[randi() % wkeys.size()])
						if cand != "tree":
							var new_prop := WorldGenerator.make_prop_dict(cand)
							cdata["props"][lkey2] = new_prop
							if active:
								_spawn_view("prop", Vector2i(tx3, ty3), new_prop)

		if terrain_changed and _active_terrains.has(ckey):
			_active_terrains[ckey].queue_redraw()

	# 4. 执行全图三级自动洒水器清晨喷灌（3×3 / 4×4 / 5×5）
	var total_sprinkled := 0
	for sckey in _sprinkler_chunks.keys():
		var scdata: Dictionary = chunks.get(sckey, {})
		if scdata.is_empty():
			continue
		var sparts := String(sckey).split(",")
		var scx := int(sparts[0])
		var scy := int(sparts[1])
		for skey in scdata["structures"].keys():
			var sdict: Dictionary = scdata["structures"][skey]
			var sid := String(sdict.get("id", ""))
			if int(ItemDB.get_item(sid).get("sprinkler_size", 0)) > 0:
				var lp := String(skey).split(",")
				total_sprinkled += trigger_sprinkler_at(scx * CHUNK_SIZE + int(lp[0]), scy * CHUNK_SIZE + int(lp[1]), sid, false)

	if total_sprinkled > 0:
		EventBus.toast_requested.emit("自动洒水器已为你清晨浇灌 %d 块农田！" % total_sprinkled, Color("#81d4fa"))

# ==================== 增量序列化（含农舍室内空间家具与箱子） ====================

func serialize_world_deltas() -> Dictionary:
	var mod_chunks := {}
	for ckey in chunks.keys():
		var cdata: Dictionary = chunks[ckey]
		if not bool(cdata.get("dirty", false)):
			continue
		mod_chunks[ckey] = {
			"tiles": Array(cdata["tiles"]),
			"props": cdata["props"].duplicate(true),
			"crops": cdata["crops"].duplicate(true),
			"fertility": cdata.fertility.duplicate(),
			"structures": cdata["structures"].duplicate(true)
		}
	return {
		"ranch": ranch.snapshot(),
		"landscape_version": generator.landscape_version,
		"explored_chunks": explored_chunks.keys(),
		"modified_chunks": mod_chunks,
		"in_interior": in_interior,
		"outdoor_return_pos": [outdoor_return_pos.x, outdoor_return_pos.y],
		"interior_structures": interior_data.get("structures", {}).duplicate(true)
	}

func apply_world_deltas(wdict: Dictionary) -> void:
	explored_chunks.clear()
	for ekey in wdict.get("explored_chunks", []):
		explored_chunks[String(ekey)] = true

	if wdict.has("interior_structures"):
		interior_data["structures"] = wdict["interior_structures"].duplicate(true)
		if not interior_data["structures"].has("2,1"):
			interior_data["structures"]["2,1"] = {"id": "indoor_bed", "indestructible": true}

	var mod_chunks: Dictionary = wdict.get("modified_chunks", {})
	for ckey in mod_chunks.keys():
		var parts := String(ckey).split(",")
		if parts.size() != 2:
			continue
		var cx := int(parts[0])
		var cy := int(parts[1])
		var base_c := _ensure_chunk(cx, cy)
		if base_c.is_empty():
			continue
		var saved_c: Dictionary = mod_chunks[ckey]
		var saved_tiles: Array = saved_c.get("tiles", [])
		if saved_tiles.size() == CHUNK_SIZE * CHUNK_SIZE:
			var psa := PackedStringArray()
			psa.resize(saved_tiles.size())
			for i in range(saved_tiles.size()):
				psa[i] = String(saved_tiles[i])
			base_c["tiles"] = psa
		base_c["props"] = saved_c.get("props", {}).duplicate(true)
		base_c["crops"] = saved_c.get("crops", {}).duplicate(true)
		for plant in base_c.crops.values():
			if not plant.has("trellis"):
				plant["trellis"] = CropRules.needs_trellis(ItemDB.get_crop(plant.id))
			if plant.get("mature",false) and not plant.has("quality"):
				plant["quality"] = 0
		base_c["fertility"] = {}
		for plot in saved_c.get("fertility", {}):
			base_c.fertility[plot] = clampi(int(saved_c.fertility[plot]),0,100)
		base_c["structures"] = saved_c.get("structures", {}).duplicate(true)
		base_c["dirty"] = true
		for skey in base_c["structures"].keys():
			var sid := String(base_c["structures"][skey].get("id", ""))
			if sid in ["campfire", "stone_furnace"]:
				_campfire_chunks[ckey] = true
			elif int(ItemDB.get_item(sid).get("sprinkler_size", 0)) > 0:
				_sprinkler_chunks[ckey] = true

# ==================== 世界粒子、萤火虫、天气与秋叶冬雪覆盖 ====================

func _on_floating_text_requested(wpos: Vector2, text: String, col: Color) -> void:
	_floating_texts.append({
		"pos": wpos,
		"text": text,
		"col": col,
		"age": 0.0
	})

func _draw_world_overlay() -> void:
	for fx in _break_fx:
		var tex: Texture2D = fx["tex"]
		if tex == null:
			continue
		var u := clampf(float(fx["age"]) / maxf(0.01, float(fx["dur"])), 0.0, 1.0)
		var sz := tex.get_size()
		var pos: Vector2 = fx["pos"]
		if fx["kind"] == "tree":
			var angle := float(fx["dir"]) * (u * u) * 1.38
			var alpha := 1.0 - maxf(0.0, (u - 0.62) / 0.38)
			overlay_root.draw_set_transform(pos, angle, Vector2.ONE)
			overlay_root.draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y + 4.0), Color(1, 1, 1, alpha))
			overlay_root.draw_set_transform(Vector2.ZERO)
		else:
			var hw := sz.x * 0.5
			var hh := sz.y * 0.5
			var alpha2 := 1.0 - u
			for qy in 2:
				for qx in 2:
					var sx := -1.0 if qx == 0 else 1.0
					var drift := Vector2(sx * (9.0 + qy * 4.0) * u, (-14.0 * u + 32.0 * u * u) - (1 - qy) * 5.0 * u)
					var src := Rect2(qx * hw, qy * hh, hw, hh)
					var dst := Rect2(pos + Vector2(-sz.x * 0.5 + qx * hw, -sz.y + 4.0 + qy * hh) + drift, Vector2(hw, hh))
					overlay_root.draw_texture_rect_region(tex, dst, src, Color(1, 1, 1, alpha2))

	ranch.draw_overlay(overlay_root)
	if player != null and player.has_method("draw_placement_preview"):
		player.draw_placement_preview(overlay_root)

	for pt in _burst_particles:
		var a := clampf(1.0 - float(pt["age"]) / float(pt["max_age"]), 0.0, 1.0)
		var c: Color = pt["col"]
		c.a = a
		var sz := float(pt["size"])
		overlay_root.draw_rect(Rect2((pt["pos"] as Vector2) - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), c)

	var font := ThemeDB.fallback_font
	for ft in _floating_texts:
		var alpha := clampf(1.1 - float(ft["age"]), 0.0, 1.0)
		var c2: Color = ft["col"]
		c2.a = alpha
		overlay_root.draw_string(font, ft["pos"] + Vector2(-42, 1), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color(0, 0, 0, alpha * 0.8))
		overlay_root.draw_string(font, ft["pos"] + Vector2(-43, 0), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 96, 13, c2)
