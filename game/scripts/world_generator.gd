class_name WorldGenerator
extends RefCounted
## 可扩展分块随机世界生成器
## 包含：中心平地家园安全区保底 + 四大生态区 + 外围古老遗迹与野外宝箱生成

const TILE_SIZE := 32
const CHUNK_SIZE := 16
const WORLD_CHUNKS_X := 12
const WORLD_CHUNKS_Y := 12
const WORLD_TILES_X := WORLD_CHUNKS_X * CHUNK_SIZE # 192
const WORLD_TILES_Y := WORLD_CHUNKS_Y * CHUNK_SIZE # 192
const HOME_RADIUS := 22.0

var seed_value: int
var _elev_noise: FastNoiseLite
var _moist_noise: FastNoiseLite
var _coast_noise: FastNoiseLite
var _angle_offset: float

## 地貌先按世界坐标一次性生成，跨区块河流不会因为加载顺序而断裂。
## 石壁、水道和桥面占格，乡间小径只影响外观，犁地、铺地板可覆盖。
const LANDSCAPE_VERSION := 2
const BRIDGE_ROWS := [15, 40, 64, 94]
const HOME_GROVE := {
	Vector2i(-5, -3): "pine", Vector2i(-3, 2): "maple",
	Vector2i(4, 2): "apple", Vector2i(2, -4): "oak",
	Vector2i(-11, 0): "pine", Vector2i(-10, 6): "maple",
	Vector2i(9, 4): "pine", Vector2i(10, 3): "oak"
}
var landscape_version: int
var _landforms: Dictionary = {}
var _bridge_approach: Dictionary = {}

func _build_landforms() -> void:
	var c := get_center_tile()
	var river_x := c.x - 9
	# 上游随种子摆动，临近桥面收束为两格宽。
	for y in range(c.y + 2, 5, -1):
		var span := clampf((c.y - 9.0 - y) / 20.0, 0.0, 1.0)
		var target := c.x - 9 + roundi(span * (8.0 * sin(y * 0.108 + _angle_offset) + 6.0 * _coast_noise.get_noise_2d(40, y)))
		var crossing := false
		var approach := false
		for row in BRIDGE_ROWS:
			crossing = crossing or y == row or y == row + 1
			approach = approach or absi(y - row) <= 2
		if not approach:
			river_x += clampi(target - river_x, -1, 1)
		if crossing:
			for dx in range(-1, 3):
				_landforms[Vector2i(river_x + dx, y)] = "bridge"
			for dx in [-3, -2, 3, 4]:
				_bridge_approach[Vector2i(river_x + dx, y)] = true
		else:
			var wide := not approach and y < c.y - 12 and _moist_noise.get_noise_2d(river_x, y) > 0.08
			for dx in range(3 if wide else 2):
				_landforms[Vector2i(river_x + dx, y)] = "water"
		if y in [27, 56, c.y + 1]:
			for dx in range(-3, 5):
				_landforms[Vector2i(river_x + dx, y)] = "waterfall" if dx in [0, 1] else "cliff"
			for dx in [0, 1]:
				_landforms[Vector2i(river_x + dx, y + 1)] = "water"
	# 采石区的短崖有两端可绕行，避开水系、桥头和出生地。
	for y in range(12, WORLD_TILES_Y - 9, 13):
		for x in range(12, WORLD_TILES_X - 10, 17):
			var p := Vector2i(x, y + posmod(hash(Vector3i(seed_value, x, y)), 6))
			if get_biome_at_tile(p.x, p.y) != "rocky_mine" or absi(p.x - c.x) < 24:
				continue
			var length := 3 + posmod(hash(p), 5)
			for dx in range(length):
				_landforms[p + Vector2i(dx - 2, 0)] = "cliff"

static func tree_species(tile: Vector2i, seed_val: int, biome: String) -> String:
	var off := tile - get_center_tile()
	if HOME_GROVE.has(off):
		return HOME_GROVE[off]
	var h := posmod(hash(Vector3i(tile.x, tile.y, seed_val)), 100)
	if h < (38 if biome == "deep_forest" else 18):
		return "pine"
	if h < 58:
		return "maple"
	if h < 72:
		return "apple"
	return "oak"

func _dress_valley(chunk: Dictionary) -> void:
	var origin := Vector2i(chunk.cx, chunk.cy) * CHUNK_SIZE
	var c := get_center_tile()
	var props: Dictionary = chunk.props
	for i in range(CHUNK_SIZE * CHUNK_SIZE):
		var local := Vector2i(i % CHUNK_SIZE, i / CHUNK_SIZE)
		var p := origin + local
		var offset := p - c
		var id := "%d,%d" % [local.x, local.y]
		if _landforms.has(p):
			chunk.tiles[i] = _landforms[p]
			props.erase(id)
			continue
		if _bridge_approach.has(p):
			props.erase(id)
			continue
		if chunk.tiles[i] == "water" or chunk.tiles[i] == "wood_floor":
			continue
		if HOME_GROVE.has(offset):
			props[id] = make_prop_dict("tree")
		elif offset == Vector2i(-5, 5):
			props[id] = make_prop_dict("stump")
		elif offset in [Vector2i(-4, -3), Vector2i(5, 3)]:
			props[id] = make_prop_dict("mushroom_patch")
		elif offset in [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(0, -4)]:
			continue # 保留四份开局材料
		elif offset.x >= -6 and offset.x <= 5 and offset.y in [-2, -1, 0]:
			props.erase(id)
		elif absi(offset.x) <= 10 and absi(offset.y) <= 5 and props.has(id) and props[id].type == "tree":
			# 开局视野保留树间空地，减少树冠相互遮挡。
			props[id] = make_prop_dict("wild_flower" if i % 2 == 0 else "grass_tuft")
		elif props.has(id) and props[id].type in ["dead_tree", "tree"] and posmod(hash(Vector3i(p.x, p.y, seed_value ^ 61)), 15) == 0:
			props[id] = make_prop_dict("stump")


func _init(p_seed: int, version: int = LANDSCAPE_VERSION) -> void:
	landscape_version = version
	seed_value = p_seed
	_elev_noise = FastNoiseLite.new()
	_elev_noise.seed = p_seed
	_elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_elev_noise.frequency = 0.022

	_moist_noise = FastNoiseLite.new()
	_moist_noise.seed = p_seed ^ 0x5A5A5A
	_moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_moist_noise.frequency = 0.024

	_coast_noise = FastNoiseLite.new()
	_coast_noise.seed = p_seed ^ 0x1F2E3D
	_coast_noise.frequency = 0.05

	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	_angle_offset = rng.randf_range(0.0, TAU)
	if landscape_version >= 2:
		_build_landforms()

static func get_center_tile() -> Vector2i:
	return Vector2i(WORLD_TILES_X / 2, WORLD_TILES_Y / 2)

static func get_spawn_world_pos() -> Vector2:
	var c := get_center_tile()
	return Vector2((c.x + 0.5) * TILE_SIZE, (c.y + 0.5) * TILE_SIZE)

func get_biome_at_tile(tx: int, ty: int) -> String:
	if _is_ocean_border(tx, ty):
		return "ocean"
	var center := Vector2(get_center_tile())
	var pos := Vector2(tx, ty)
	var dist := pos.distance_to(center)
	if dist <= HOME_RADIUS:
		return "home_meadow"

	var angle := atan2(pos.y - center.y, pos.x - center.x) + _angle_offset
	var elev := _elev_noise.get_noise_2d(tx, ty) * 0.72 + cos(angle) * 0.34
	var moist := _moist_noise.get_noise_2d(tx, ty) * 0.72 + sin(angle) * 0.36

	for b in ItemDB.biome_list:
		var bid := String(b["id"])
		if bid == "home_meadow":
			continue
		var er: Array = b.get("elevation_range", [-1.0, 1.0])
		var mr: Array = b.get("moisture_range", [-1.0, 1.0])
		if elev >= float(er[0]) and elev <= float(er[1]) and moist >= float(mr[0]) and moist <= float(mr[1]):
			return bid

	if elev > 0.30:
		return "rocky_mine"
	elif moist > 0.08:
		return "deep_forest"
	return "grassland"

func _is_ocean_border(tx: int, ty: int) -> bool:
	if tx < 4 or ty < 4 or tx >= WORLD_TILES_X - 4 or ty >= WORLD_TILES_Y - 4:
		return true
	var edge_dist := mini(mini(tx, WORLD_TILES_X - 1 - tx), mini(ty, WORLD_TILES_Y - 1 - ty))
	if edge_dist < 8:
		var n := _coast_noise.get_noise_2d(tx, ty)
		return float(edge_dist) + n * 2.2 < 6.0
	return false

func _is_home_pond(tx: int, ty: int) -> bool:
	var c := get_center_tile()
	var pond_center := Vector2(c.x - 8, c.y + 4)
	var dx := (float(tx) - pond_center.x) / 3.2
	var dy := (float(ty) - pond_center.y) / 2.4
	return (dx * dx + dy * dy) <= 1.0

func generate_chunk(cx: int, cy: int) -> Dictionary:
	var tiles := PackedStringArray()
	tiles.resize(CHUNK_SIZE * CHUNK_SIZE)
	var biomes_grid := PackedStringArray()
	biomes_grid.resize(CHUNK_SIZE * CHUNK_SIZE)
	var props := {}
	var structures := {}
	var crops := {}

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value, cx, cy))
	var center := get_center_tile()
	var shop_anchor := Vector2i(center.x + 6, center.y - 4)

	for ly in range(CHUNK_SIZE):
		for lx in range(CHUNK_SIZE):
			var tx := cx * CHUNK_SIZE + lx
			var ty := cy * CHUNK_SIZE + ly
			var idx := ly * CHUNK_SIZE + lx
			var biome_id := get_biome_at_tile(tx, ty)
			biomes_grid[idx] = biome_id

			if biome_id == "ocean" or _is_home_pond(tx, ty):
				tiles[idx] = "water"
				continue

			if tx >= shop_anchor.x - 1 and tx <= shop_anchor.x + 2 and ty >= shop_anchor.y - 1 and ty <= shop_anchor.y + 2:
				tiles[idx] = "wood_floor"
			else:
				var bdef := ItemDB.get_biome(biome_id)
				tiles[idx] = String(bdef.get("ground_tile", "grass"))

			if tx == shop_anchor.x and ty == shop_anchor.y:
				structures["%d,%d" % [lx, ly]] = {
					"id": "shop_stall",
					"indestructible": true
				}
				continue

			if tx >= shop_anchor.x - 1 and tx <= shop_anchor.x + 2 and ty >= shop_anchor.y - 1 and ty <= shop_anchor.y + 2:
				continue
			var dist_center := Vector2(tx, ty).distance_to(Vector2(center))
			if dist_center < 3.5:
				continue

			if int(tx - center.x) in [-4, 4] and int(ty - center.y) == 0:
				props["%d,%d" % [lx, ly]] = make_prop_dict("twig_pile")
				continue
			if int(ty - center.y) in [-4, 4] and int(tx - center.x) == 0:
				props["%d,%d" % [lx, ly]] = make_prop_dict("pebble_pile")
				continue

			var bdef2 := ItemDB.get_biome(biome_id)
			var weights: Dictionary = bdef2.get("prop_weights", {})
			var roll := rng.randf()
			var acc := 0.0
			for prop_type in weights.keys():
				acc += float(weights[prop_type])
				if roll < acc:
					props["%d,%d" % [lx, ly]] = make_prop_dict(String(prop_type))
					break

	# 外围生态随机生成古老遗迹与野外宝箱奇遇（约 16% 外围陆地区块生成 1 处）
	var chunk_center_tile := Vector2(cx * CHUNK_SIZE + 8, cy * CHUNK_SIZE + 8)
	var c_biome := biomes_grid[8 * CHUNK_SIZE + 8]
	var reserved := false
	if landscape_version >= 2:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var t := Vector2i(chunk_center_tile) + Vector2i(dx, dy)
				reserved = reserved or _landforms.has(t) or _bridge_approach.has(t)
	if not reserved and c_biome != "ocean" and c_biome != "home_meadow" and chunk_center_tile.distance_to(Vector2(center)) > 28.0:
		if rng.randf() < 0.16 and tiles[8 * CHUNK_SIZE + 8] != "water":
			for ry in range(7, 10):
				for rx in range(7, 10):
					var ridx := ry * CHUNK_SIZE + rx
					if tiles[ridx] != "water":
						props.erase("%d,%d" % [rx, ry])
						if (rx + ry) % 2 == 0:
							tiles[ridx] = "wood_floor"
			structures["8,8"] = {
				"id": "ruin_chest",
				"opened": false,
				"indestructible": true
			}
			if tiles[7 * CHUNK_SIZE + 7] != "water":
				props["7,7"] = make_prop_dict("ruin_pillar")
			if tiles[7 * CHUNK_SIZE + 9] != "water":
				props["9,7"] = make_prop_dict("ruin_pillar")

	var chunk := {
		"cx": cx,
		"cy": cy,
		"tiles": tiles,
		"biomes": biomes_grid,
		"props": props,
		"structures": structures,
		"crops": crops,
		"fertility": {},
		"dirty": false
	}

	if landscape_version >= 2:
		_dress_valley(chunk)
	return chunk

static func make_prop_dict(prop_type: String) -> Dictionary:
	match prop_type:
		"tree":
			return {"type": "tree", "hp": 100, "max_hp": 100}
		"stump":
			return {"type": "stump", "hp": 35, "max_hp": 35}
		"dead_tree":
			return {"type": "dead_tree", "hp": 50, "max_hp": 50}
		"tree_sapling":
			return {"type": "tree_sapling", "hp": 25, "max_hp": 25, "grow_days": 0}
		"rock":
			return {"type": "rock", "hp": 100, "max_hp": 100, "min_tier": 1}
		"copper_vein":
			return {"type": "copper_vein", "hp": 95, "max_hp": 95, "min_tier": 1}
		"iron_vein":
			return {"type": "iron_vein", "hp": 145, "max_hp": 145, "min_tier": 1}
		"gold_vein":
			return {"type": "gold_vein", "hp": 200, "max_hp": 200, "min_tier": 2}
		"diamond_vein":
			return {"type": "diamond_vein", "hp": 260, "max_hp": 260, "min_tier": 3}
		"ruin_pillar":
			return {"type": "ruin_pillar", "hp": 120, "max_hp": 120, "min_tier": 1}
		"berry_bush":
			return {"type": "berry_bush", "hp": 40, "max_hp": 40, "has_fruit": true, "regrow": 0}
		_:
			return {"type": prop_type, "hp": 1, "max_hp": 1}
