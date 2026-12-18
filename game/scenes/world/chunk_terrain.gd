class_name ChunkTerrain
extends Node2D
## 底图仅在区块载入、耕地变化和换季时重画。流水和水生植物由环境层采样。

const TILE_SIZE := WorldGenerator.TILE_SIZE
const CHUNK_SIZE := WorldGenerator.CHUNK_SIZE
const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const TURF := ["grass", "savanna_grass", "forest_floor"]
const RANK := {"rock_ground": 0, "savanna_grass": 1, "grass": 2, "forest_floor": 3}
const STREAM := ["water", "bridge", "waterfall"]
var chunk_coord: Vector2i
var chunk_data: Dictionary
var waters: Array[Dictionary] = []
var puddles: Array[Vector2] = []
var _border := {}

func setup(coord: Vector2i, data: Dictionary) -> void:
	chunk_coord = coord
	chunk_data = data
	position = Vector2(coord * CHUNK_SIZE * TILE_SIZE)
	queue_redraw()

func _tile(local: Vector2i) -> String:
	if local.x >= 0 and local.y >= 0 and local.x < CHUNK_SIZE and local.y < CHUNK_SIZE:
		return chunk_data.tiles[local.y * CHUNK_SIZE + local.x]
	# 进屋期间仍可能更新室外地表。不能通过室内查询接口取相邻区块。
	if not _border.has(local):
		var t := chunk_coord * CHUNK_SIZE + local
		_border[local] = GameManager.world_node.get_outdoor_tile_type(t.x, t.y)
	return _border[local]

func _surface(tile: String, season: String) -> String:
	if tile in TURF:
		if season == "winter":
			return "snow"
		if season == "autumn":
			return "fall"
	return tile

func _tint(tile: String, season: String) -> Color:
	if tile not in TURF:
		return Color.WHITE
	if season == "summer":
		return Color(0.91, 1.0, 0.9)
	if season in ["autumn", "winter"]:
		if tile == "forest_floor":
			return Color(0.87, 0.9, 0.96)
		if tile == "savanna_grass":
			return Color(1.04, 1.02, 0.9)
	return Color.WHITE

func _draw() -> void:
	if chunk_data.is_empty():
		return
	waters.clear()
	puddles.clear()
	_border.clear()
	var season := TimeManager.get_season()
	var center := WorldGenerator.get_center_tile()
	var raised: Array = []
	var tiles: PackedStringArray = chunk_data.tiles
	for idx in range(tiles.size()):
		var local := Vector2i(idx % CHUNK_SIZE, idx / CHUNK_SIZE)
		var t := chunk_coord * CHUNK_SIZE + local
		var pos := Vector2(local * TILE_SIZE)
		var tile := tiles[idx]
		var variant := hash(Vector3i(t.x, t.y, GameManager.world_seed))
		var surface := _surface(tile, season)
		var tex: Texture2D
		match tile:
			"tilled_dry","tilled_wet":
				var fertility := int(chunk_data.fertility.get("%d,%d" % [local.x,local.y],SoilRules.DEFAULT))
				var key := "soil/%s_%d_%d" % [tile.get_slice("_",1),SoilRules.band(fertility),posmod(variant,5)]
				tex = ArtDB.kitchen[key]
			"water": tex = ArtDB.valley["stream_%d" % (variant % 8)]
			"waterfall": tex = ArtDB.valley["fall_0"]
			"cliff": tex = ArtDB.valley["crag_%d" % (variant % 6)]
			"bridge": tex = ArtDB.valley["bridge_%d" % (variant % 4)]
			"rock_ground": tex = ArtDB.valley["shale_%d" % (variant % 6)]
			_: tex = ArtDB.get_tile_texture(surface, variant)
		draw_texture(tex, pos, _tint(tile, season))

		if tile == "bridge":
			if _tile(local + Vector2i.UP) != "bridge":
				raised.append(pos + Vector2(0, -12))
			if _tile(local + Vector2i.DOWN) != "bridge":
				raised.append(pos + Vector2(0, 14))
			continue
		if tile == "cliff":
			draw_texture(ArtDB.valley["ledge_" + season], pos)
			continue
		if tile in ["water", "waterfall"]:
			_water(local, pos, tile, variant, season)
			continue

		if tile in TURF:
			var relative := t - center
			var track: Texture2D = null
			if absi(relative.x) <= 17 and absi(relative.y) <= 7:
				track = ArtDB.valley.get("trail_%d_%d" % [relative.x, relative.y])
			if track != null:
				var road_color := Color(0.9, 0.88, 0.96, 0.53) if season == "winter" else Color.WHITE
				draw_texture(track, pos, road_color)
			elif variant % 9 < 2:
				var key := "patch_%s_%d" % [season, (variant / 9) % 4]
				if tile == "forest_floor" and season != "winter" and variant % 3 == 0:
					key = "fern_%d" % (variant % 4)
				draw_texture(ArtDB.valley[key], pos)
			if _tile(local+Vector2i.LEFT) == "bridge" or _tile(local+Vector2i.RIGHT) == "bridge":
				draw_texture(ArtDB.valley.bridge_entry, pos)
			if variant % 15 == 0 and not chunk_data.props.has("%d,%d" % [local.x, local.y]):
				puddles.append(position + pos + Vector2(16, 16))
		_edges(local, pos, tile, variant, season)
	for p in raised:
		draw_texture(ArtDB.valley.rail, p)

func _water(local: Vector2i, pos: Vector2, tile: String, variant: int, season: String) -> void:
	var banks := 0
	for side in range(4):
		var next := _tile(local + DIRS[side])
		if next in STREAM:
			continue
		banks |= 1 << side
		if tile == "water":
			draw_set_transform(pos + Vector2(16,16), side * PI * 0.5)
			var tint := Color(0.86, 0.94, 1.16) if season == "winter" else Color.WHITE
			draw_texture(ArtDB.valley["bank_%d" % ((variant + side) % 8)], Vector2(-16,-16), tint)
	draw_set_transform(Vector2.ZERO)
	var plant := ""
	if tile == "water" and banks != 0 and _tile(local + Vector2i.UP) != "waterfall":
		if variant % 4 == 0:
			plant = "shore_rock"
		elif variant % 3 == 0:
			plant = "reeds"
		elif variant % 3 == 1 and season != "winter":
			plant = "lily"
	var depth := 0
	# A bridge, waterfall or patch of land stops the reflected column.
	while depth < 3 and _tile(local - Vector2i(0,depth+1)) == "water":
		depth += 1
	waters.append({"depth":depth, "pos": position + pos, "v": variant, "banks": banks, "plant": plant, "fall": tile == "waterfall"})

func _edges(local: Vector2i, pos: Vector2, tile: String, variant: int, season: String) -> void:
	var rank: int = RANK.get(tile, -1)
	var plowed := tile.begins_with("tilled")
	for side in range(4):
		var next := _tile(local + DIRS[side])
		if next == tile:
			continue
		var edge := ""
		if rank >= 0 and int(RANK.get(next, -1)) > rank:
			edge = _surface(next, season)
		elif plowed and not next.begins_with("tilled"):
			edge = tile
		elif tile != "wood_floor":
			continue
		draw_set_transform(pos + Vector2(16, 16), side * PI * 0.5)
		if edge.is_empty():
			draw_rect(Rect2(-16, -16, 32, 2), Color("#602f2777"))
		else:
			draw_texture(ArtDB.valley["edge_%s_%d" % [edge, (variant + side) % 3]], Vector2(-16,-16), _tint(next, season))
		draw_set_transform(Vector2.ZERO)
