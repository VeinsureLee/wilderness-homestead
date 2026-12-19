extends RefCounted
## 保存和恢复已修改区块、地力、牧场与农舍。
var world: MainWorld

func _init(owner: MainWorld) -> void:
	world = owner

func serialize_world_deltas() -> Dictionary:
	var mod_chunks := {}
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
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
		"drops": DroppedItem.snapshot_all(world.ysort_root),
		"ranch": world.ranch.snapshot(),
		"landscape_version": world.generator.landscape_version,
		"explored_chunks": world.explored_chunks.keys(),
		"modified_chunks": mod_chunks,
		"in_interior": world.in_interior,
		"outdoor_return_pos": [world.outdoor_return_pos.x, world.outdoor_return_pos.y],
		"interior_structures": world.interior_data.get("structures", {}).duplicate(true)
	}

func apply_world_deltas(wdict: Dictionary) -> void:
	world.explored_chunks.clear()
	for ekey in wdict.get("explored_chunks", []):
		world.explored_chunks[String(ekey)] = true

	if wdict.has("interior_structures"):
		world.interior_data["structures"] = wdict["interior_structures"].duplicate(true)
		if not world.interior_data["structures"].has("2,1"):
			world.interior_data["structures"]["2,1"] = {"id": "indoor_bed", "indestructible": true}

	var mod_chunks: Dictionary = wdict.get("modified_chunks", {})
	for ckey in mod_chunks.keys():
		var parts := String(ckey).split(",")
		if parts.size() != 2:
			continue
		var cx := int(parts[0])
		var cy := int(parts[1])
		var base_c := world.chunk_stream.ensure_chunk(cx, cy)
		if base_c.is_empty():
			continue
		var saved_c: Dictionary = mod_chunks[ckey]
		var saved_tiles: Array = saved_c.get("tiles", [])
		if saved_tiles.size() == MainWorld.CHUNK_SIZE * MainWorld.CHUNK_SIZE:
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
		for structure in base_c.structures.values():
			world.construction.index_structure(ckey, structure.id)
