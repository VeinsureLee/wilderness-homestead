extends RefCounted
## 只绘制瞄准、采集、蓄力和放置提示，直接复用农具与世界的判定。
const TILE_SIZE := WorldGenerator.TILE_SIZE
var actor: FarmPlayer

func _init(owner: FarmPlayer) -> void:
	actor = owner

func draw(canvas: Node2D) -> void:
	var world = GameManager.world_node
	if GameManager.ui_modal_open or world == null or world.ranch.flying:
		return
	var selected = GameManager.get_selected_item()
	if selected!=null and selected.id=="fishing_rod":
		if actor.fishing.state.is_empty() and not world.in_interior:
			var spot: Vector2i = world.world_to_tile(actor.get_global_mouse_position())
			var at: Vector2 = world.tile_to_world_center(spot)
			if world.get_tile_type(spot.x,spot.y)=="water":
				var ok := at.distance_to(actor.global_position) <= TILE_SIZE*5
				canvas.draw_arc(at,9.0,0,TAU,16,Color("#feecad") if ok else Color("#f46955"),1.4)
		return

	var pending := actor.primary_action.pending
	if pending.get("action", "") == "gather":
		var gpos: Vector2 = world.tile_to_world_center(pending.tile) + Vector2(0, -14)
		var gprog := clampf(1.0 - float(pending.remaining) / maxf(0.05, float(pending.duration)), 0.0, 1.0)
		canvas.draw_arc(gpos, 11.0, 0.0, TAU, 20, Color(0.08, 0.08, 0.10, 0.65), 3.2)
		canvas.draw_arc(gpos, 11.0, -PI * 0.5, -PI * 0.5 + TAU * gprog, 20, Color("#a5d6a7").lerp(Color("#ffd54f"), gprog), 2.4)

	# 1. 鼠标悬停已放置洒水器时：显示其 3×3 / 4×4 / 5×5 精准蓝色覆盖网格
	var mpos := actor.get_global_mouse_position()
	if mpos.distance_to(actor.global_position) <= 7.5 * TILE_SIZE:
		var mt: Vector2i = world.world_to_tile(mpos)
		var hover_struct: Dictionary = world.get_structure_info_at(mt.x, mt.y)
		if not hover_struct.is_empty():
			var hsid := String(hover_struct["data"].get("id", ""))
			var sp_offsets := ItemDB.get_sprinkler_offsets(hsid)
			if not sp_offsets.is_empty():
				var h_anchor: Vector2i = hover_struct["anchor"]
				for off in sp_offsets:
					var srect := Rect2(Vector2((h_anchor.x + off.x) * TILE_SIZE, (h_anchor.y + off.y) * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
					canvas.draw_rect(srect, Color(0.20, 0.75, 1.0, 0.20), true)
					canvas.draw_rect(srect, Color(0.35, 0.88, 1.0, 0.70), false, 1.1)
		elif not world.get_crop_at(mt.x, mt.y).is_empty() or not world.get_prop_at(mt.x, mt.y).is_empty():
			var hrect := Rect2(Vector2(mt.x * TILE_SIZE, mt.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			canvas.draw_rect(hrect, Color(1.0, 1.0, 1.0, 0.25), false, 1.0)

	# 2. 正在蓄力的高阶锄头 / 水壶金色多格预览框
	if actor.charged_tools.charging:
		var aoe_tiles := actor.charged_tools.get_charged_aoe_tiles()
		var charged := actor.charged_tools.elapsed >= actor.charged_tools.READY_TIME
		var fill_c := Color(1.0, 0.85, 0.22, 0.30) if charged else Color(1.0, 0.96, 0.70, 0.16)
		var line_c := Color(1.0, 0.90, 0.30, 0.92) if charged else Color(1.0, 0.95, 0.65, 0.55)
		for at in aoe_tiles:
			var arect := Rect2(Vector2(at.x * TILE_SIZE, at.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			canvas.draw_rect(arect, fill_c, true)
			canvas.draw_rect(arect, line_c, false, 1.5)
		return

	# 3. 建筑放置（含手持三级洒水器时的 3×3 / 4×4 / 5×5 覆盖网格预览！）
	var tt := actor.get_target_tile()
	if selected != null:
		var item_id := String(selected["id"])
		var idef := ItemDB.get_item(item_id)
		var cat := String(idef.get("category", ""))
		if cat == "structure":
			var held_sp_offsets := ItemDB.get_sprinkler_offsets(item_id)
			for off2 in held_sp_offsets:
				var wrect := Rect2(Vector2((tt.x + off2.x) * TILE_SIZE, (tt.y + off2.y) * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
				canvas.draw_rect(wrect, Color(0.20, 0.75, 1.0, 0.22), true)
				canvas.draw_rect(wrect, Color(0.40, 0.90, 1.0, 0.72), false, 1.1)

			var ok: bool = world.can_place_structure(tt.x, tt.y, item_id)
			var sz_arr: Array = idef.get("size", [1, 1])
			var rect := Rect2(Vector2(tt.x * TILE_SIZE, tt.y * TILE_SIZE), Vector2(int(sz_arr[0]) * TILE_SIZE, int(sz_arr[1]) * TILE_SIZE))
			var fill := Color(0.2, 0.95, 0.35, 0.30) if ok else Color(0.95, 0.25, 0.25, 0.32)
			var border := Color(0.3, 1.0, 0.45, 0.90) if ok else Color(1.0, 0.35, 0.35, 0.90)
			canvas.draw_rect(rect, fill, true)
			canvas.draw_rect(rect, border, false, 1.6)
			return
		elif cat in ["tool", "seed"] or idef.has("fertility_bonus"):
			var rect2 := Rect2(Vector2(tt.x * TILE_SIZE, tt.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			var color := Color(1.0, 0.95, 0.65, 0.46)
			if idef.has("fertility_bonus"):
				var allowed: bool = world.get_tile_type(tt.x,tt.y) in ["tilled_wet","tilled_dry"] and world.get_fertility(tt.x,tt.y) < 100
				color = Color("#c1f872") if allowed else Color("#f88570")
			if cat == "seed" and idef.has("crop_id"):
				var c := ItemDB.get_crop(idef.crop_id)
				var valid: bool = world.sowing_error(tt.x, tt.y, c).is_empty()
				color = Color("#aff288") if valid else Color("#f88570")
				if valid:
					var spr := ArtDB.get_crop_texture(c.id, 1)
					canvas.draw_texture(spr, rect2.position + Vector2(16 - spr.get_width()/2, 31 - spr.get_height()), Color(1, 1, 1, 0.58))
			canvas.draw_rect(rect2, color, false, 1.3)
