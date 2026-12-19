extends RefCounted
## 区块地表与地物视图的创建、更新和释放。室内建筑与室外地物使用不同索引。
var world: MainWorld
var terrains := {}
var outdoor := {}
var indoor := {}

func _init(scene: MainWorld) -> void:
	world = scene

# 仅在 MainWorld 已移除所有世界节点后清空索引。
func reset() -> void:
	terrains.clear()
	outdoor.clear()
	indoor.clear()

func attach_chunk(coord: Vector2i, data: Dictionary) -> void:
	var terrain := ChunkTerrain.new()
	world.terrain_root.add_child(terrain)
	terrain.setup(coord, data)
	terrains["%d,%d" % [coord.x, coord.y]] = terrain
	var origin := coord * MainWorld.CHUNK_SIZE
	for kind in ["prop", "crop", "structure"]:
		var entries: Dictionary = data[kind + "s"]
		for key in entries:
			spawn(kind, origin + _tile(key), entries[key])

func detach_chunk(key: String) -> void:
	_free_view(terrains, key)
	var size := Vector2i.ONE * MainWorld.CHUNK_SIZE
	var area := Rect2i(_tile(key) * MainWorld.CHUNK_SIZE, size)
	for id in outdoor.keys():
		var view: WorldPropView = outdoor[id]
		if not is_instance_valid(view) or area.has_point(view.tile_coord):
			_free_view(outdoor, id)

func switch_room(enter: bool, structures: Dictionary) -> void:
	for view in outdoor.values():
		if is_instance_valid(view):
			view.visible = not enter
	for key in indoor.keys():
		_free_view(indoor, key)
	if enter:
		for key in structures:
			spawn("structure", _tile(key), structures[key])

func _tile(key: String) -> Vector2i:
	return Vector2i(int(key.get_slice(",", 0)), int(key.get_slice(",", 1)))

func _index(kind: String) -> Dictionary:
	return indoor if world.in_interior and kind == "structure" else outdoor

func _free_view(index: Dictionary, key: String) -> void:
	var view = index.get(key)
	if is_instance_valid(view):
		view.queue_free()
	index.erase(key)

func spawn(kind: String, tile: Vector2i, data: Dictionary) -> void:
	var index := _index(kind)
	var key := "%d,%d:%s" % [tile.x, tile.y, kind]
	_free_view(index, key)
	var view := WorldPropView.new()
	world.ysort_root.add_child(view)
	view.setup(kind, tile, data)
	view.visible = not world.in_interior or kind == "structure"
	index[key] = view

func remove(tile: Vector2i, kind: String) -> void:
	_free_view(_index(kind), "%d,%d:%s" % [tile.x, tile.y, kind])

func refresh_at(tx: int, ty: int, kind: String) -> void:
	var view = _index(kind).get("%d,%d:%s" % [tx, ty, kind])
	if is_instance_valid(view):
		view.refresh()

func refresh_indoor_structure(key: String) -> void:
	var view = indoor.get(key + ":structure")
	if is_instance_valid(view):
		view.refresh()

func shake(tx: int, ty: int, kind: String) -> Texture2D:
	var view = outdoor.get("%d,%d:%s" % [tx, ty, kind])
	if not is_instance_valid(view):
		return null
	view.trigger_hit_shake()
	return view.sprite

func redraw_terrain(key: String) -> void:
	var terrain = terrains.get(key)
	if is_instance_valid(terrain):
		terrain.queue_redraw()

func refresh_indoor() -> void:
	for view in indoor.values():
		if is_instance_valid(view):
			view.refresh()

func refresh_outdoor() -> void:
	for key in terrains:
		redraw_terrain(key)
	for view in outdoor.values():
		if is_instance_valid(view):
			view.refresh()
