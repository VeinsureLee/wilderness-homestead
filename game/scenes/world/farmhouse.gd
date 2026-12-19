extends RefCounted
## 室内地形、进出农舍和室内外视图切换。
var world: MainWorld

func _init(owner: MainWorld) -> void:
	world = owner

func init_default_interior() -> void:
	var tiles := PackedStringArray()
	tiles.resize(MainWorld.INTERIOR_W * MainWorld.INTERIOR_H)
	for y in range(MainWorld.INTERIOR_H):
		for x in range(MainWorld.INTERIOR_W):
			var idx := y * MainWorld.INTERIOR_W + x
			if (x == 6 or x == 7) and y == MainWorld.INTERIOR_H - 1:
				tiles[idx] = "indoor_mat" # 底部双格出门红地毯
			elif x == 0 or y == 0 or x == MainWorld.INTERIOR_W - 1 or y == MainWorld.INTERIOR_H - 1:
				tiles[idx] = "indoor_wall"
			else:
				tiles[idx] = "wood_floor"
	var structs := {
		"2,1": {"id": "indoor_bed", "indestructible": true}
	}
	world.interior_data = {
		"tiles": tiles,
		"structures": structs
	}

func enter_farmhouse(house_anchor: Vector2i) -> void:
	if world.in_interior or world.player == null:
		return
	world.outdoor_return_pos = world.tile_to_world_center(Vector2i(house_anchor.x + 1, house_anchor.y + 3))
	SfxManager.play("ui_click")
	var do_enter := func():
		set_interior_mode(true, true)
		EventBus.toast_requested.emit("推门进入了温馨农舍（室内恒温明亮，可在屋内自由布置工作台/熔炉/烹饪锅/储物箱）。", Color("#ffe082"))
	if EventBus.transition_requested.get_connections().is_empty():
		do_enter.call()
	else:
		EventBus.transition_requested.emit("door", {"action": do_enter})

func exit_farmhouse() -> void:
	if not world.in_interior or world.player == null:
		return
	SfxManager.play("ui_click")
	var do_exit := func():
		set_interior_mode(false, true)
		EventBus.toast_requested.emit("走出了农舍木屋。", Color("#b2dfdb"))
	if EventBus.transition_requested.get_connections().is_empty():
		do_exit.call()
	else:
		EventBus.transition_requested.emit("door", {"action": do_exit})

func set_interior_mode(enter: bool, relocate_player: bool) -> void:
	world.in_interior = enter
	world.atmosphere.visible = not enter
	world.terrain_root.visible = not enter
	world._interior_terrain.visible = enter
	for entity in world.ysort_root.get_children():
		if entity is DroppedItem:
			entity.set_location_active(enter)
		elif entity is ArrowProjectile:
			entity.queue_free()

	world.views.switch_room(enter, world.interior_data.get("structures", {}))
	world.chunk_stream.set_creatures_indoors(enter)

	if enter:
		world._interior_terrain.queue_redraw()
		if relocate_player and world.player != null:
			world.player.global_position = world.safe_standing_position(Vector2(7.0 * MainWorld.TILE_SIZE, (MainWorld.INTERIOR_H - 2.0) * MainWorld.TILE_SIZE))
		if world.player != null and world.player.has_method("configure_camera_bounds"):
			world.player.configure_camera_bounds(true)
	else:
		if relocate_player and world.player != null:
			world.player.global_position = world.safe_standing_position(world.outdoor_return_pos)
		if world.player != null and world.player.has_method("configure_camera_bounds"):
			world.player.configure_camera_bounds(false)
		world.chunk_stream.update_active_chunks(true)

	EventBus.interior_changed.emit(world.in_interior)

func draw_interior_terrain() -> void:
	if world.interior_data.is_empty():
		return
	var tiles: PackedStringArray = world.interior_data["tiles"]
	# 屋外深色背景衬底
	world._interior_terrain.draw_rect(Rect2(-4096, -4096, 8192, 8192), Color(0.06, 0.06, 0.08, 1.0))
	for y in range(MainWorld.INTERIOR_H):
		for x in range(MainWorld.INTERIOR_W):
			var t := tiles[y * MainWorld.INTERIOR_W + x]
			var tex := ArtDB.get_tile_texture(t, x * 7 + y * 13)
			var p := Vector2(x * MainWorld.TILE_SIZE, y * MainWorld.TILE_SIZE)
			if tex != null:
				world._interior_terrain.draw_texture(tex, p)
	var font := ThemeDB.fallback_font
	world._interior_terrain.draw_string(font, Vector2(6 * MainWorld.TILE_SIZE - 8, (MainWorld.INTERIOR_H - 0.15) * MainWorld.TILE_SIZE + 14), "▼ 按 E 推门外出 ▼", HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color("#ffe082"))
