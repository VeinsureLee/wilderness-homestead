class_name InventoryCraftModal
extends Control
## 行囊、6部位穿戴纸娃娃、丝滑鼠标拖拽（Drag & Drop）、一键整理合并与多站点分类制作面板（Tab / B 打开）

var _selected_inv_index: int = -1
var _current_category: String = "all"
var _preview_dir_idx: int = 0
const PREVIEW_DIRS := ["down", "right", "up", "left"]

# 鼠标拖拽状态
var _dragging: bool = false
var _drag_from_type: String = "" # "inv" | "equip"
var _drag_from_inv: int = -1
var _drag_from_equip: String = ""
var _drag_ghost: TextureRect

var _style_buttons: Dictionary = {}
var _preview_time := 0.0
var _paperdoll_canvas: Control
var _equip_stat_label: Label
var _equip_slot_panels: Dictionary = {} # slot_name -> PanelContainer
var _inv_slot_panels: Array[PanelContainer] = []

var _grid: GridContainer
var _trash_panel: PanelContainer
var _pending_trash_idx: int = -1
var _detail_label: Label
var _station_label: Label
var _recipe_list: VBoxContainer
var _cat_buttons: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

	EventBus.inventory_changed.connect(func():
		if visible:
			refresh()
	)
	EventBus.equipment_changed.connect(func():
		if visible:
			refresh()
	)
	EventBus.nearby_stations_changed.connect(func(_st: Dictionary):
		if visible:
			refresh()
	)

func _process(delta: float) -> void:
	if visible:
		var old_tick := floori(_preview_time * 10.0)
		_preview_time += delta
		if floori(_preview_time * 10.0) != old_tick:
			_paperdoll_canvas.queue_redraw()
	if visible and _dragging and _drag_ghost != null:
		_drag_ghost.global_position = get_viewport().get_mouse_position() - Vector2(18, 18)

func _input(event: InputEvent) -> void:
	if not visible or not _dragging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_finish_drag(get_viewport().get_mouse_position())

func open_modal(default_cat: String = "all") -> void:
	_selected_inv_index = -1
	_cancel_drag()
	_current_category = default_cat
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func close_modal() -> void:
	if not visible:
		return
	_cancel_drag()
	visible = false
	_selected_inv_index = -1
	GameManager.ui_modal_open = false

func _build_ui() -> void:
	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.58)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_panel := PanelContainer.new()
	main_panel.custom_minimum_size = Vector2(1140, 610)
	main_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	center.add_child(main_panel)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 8)
	main_panel.add_child(outer_vbox)

	# 顶栏
	var header := HBoxContainer.new()
	outer_vbox.add_child(header)
	var title := Label.new()
	title.text = "行囊、纸娃娃与制作工坊（拖拽移位/穿戴/拖入垃圾桶销毁 · 右键空位一键整理 · 室外 Q 丢弃 / H 吃药 / J 干粮）"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Tab/Esc]"
	UIHelper.style_button(close_btn)
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	header.add_child(close_btn)

	# 三栏布局：左（纸娃娃与6部位装备） | 中（背包与一键整理） | 右（多站点分类制作）
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_child(body)

	# === 左栏：角色纸娃娃与 6 部位穿戴 ===
	var equip_panel := PanelContainer.new()
	equip_panel.custom_minimum_size.x = 228
	equip_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color(0.11, 0.10, 0.09, 0.92), Color(0.42, 0.34, 0.22)))
	body.add_child(equip_panel)

	var eq_vbox := VBoxContainer.new()
	eq_vbox.add_theme_constant_override("separation", 6)
	equip_panel.add_child(eq_vbox)

	var eq_head := HBoxContainer.new()
	eq_vbox.add_child(eq_head)
	var eq_lbl := Label.new()
	eq_lbl.text = "角色穿戴 (6部位)"
	eq_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_lbl.add_theme_font_size_override("font_size", 13)
	eq_lbl.add_theme_color_override("font_color", Color("#fff59d"))
	eq_head.add_child(eq_lbl)

	var rot_btn := Button.new()
	rot_btn.text = "旋转朝向"
	UIHelper.style_button(rot_btn)
	rot_btn.pressed.connect(func():
		_preview_dir_idx = (_preview_dir_idx + 1) % PREVIEW_DIRS.size()
		_paperdoll_canvas.queue_redraw()
	)
	eq_head.add_child(rot_btn)

	_paperdoll_canvas = Control.new()
	_paperdoll_canvas.custom_minimum_size = Vector2(200, 130)
	_paperdoll_canvas.draw.connect(_draw_paperdoll_preview)
	eq_vbox.add_child(_paperdoll_canvas)

	var style_grid := GridContainer.new()
	style_grid.columns = 2
	eq_vbox.add_child(style_grid)
	var names := {"style":"发型", "hair":"发色", "skin":"肤色", "shirt":"衣色"}
	for part: String in GameManager.LOOK_OPTIONS:
		var button := Button.new()
		button.set_meta("label",names[part])
		button.custom_minimum_size.x = 96
		button.add_theme_font_size_override("font_size",12)
		button.tooltip_text = "点击切换基础外观，装备会覆盖部分款式"
		UIHelper.style_button(button)
		button.pressed.connect(func():
			var options: Array = GameManager.LOOK_OPTIONS[part]
			GameManager.appearance[part] = (int(GameManager.appearance[part])+1)%options.size()
			_refresh_style()
			if is_instance_valid(GameManager.player_node):
				GameManager.player_node.queue_redraw()
			SfxManager.play("ui_click")
		)
		_style_buttons[part] = button
		style_grid.add_child(button)

	var eq_grid := GridContainer.new()
	eq_grid.columns = 2
	eq_grid.add_theme_constant_override("h_separation", 8)
	eq_grid.add_theme_constant_override("v_separation", 6)
	eq_vbox.add_child(eq_grid)

	_equip_slot_panels.clear()
	for sname in GameManager.EQUIP_SLOTS:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		eq_grid.add_child(cell)

		var sp := PanelContainer.new()
		sp.custom_minimum_size = Vector2(48, 48)
		var slot_key := String(sname)
		sp.gui_input.connect(func(ev: InputEvent): _on_equip_slot_input(ev, slot_key))
		cell.add_child(sp)
		_equip_slot_panels[slot_key] = sp

		var tag := Label.new()
		tag.text = String(ItemDB.EQUIP_SLOT_NAMES.get(slot_key, slot_key))
		tag.add_theme_font_size_override("font_size", 12)
		tag.add_theme_color_override("font_color", Color("#cfd8dc"))
		cell.add_child(tag)

	_equip_stat_label = Label.new()
	_equip_stat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_stat_label.add_theme_font_size_override("font_size", 12)
	_equip_stat_label.add_theme_color_override("font_color", Color("#a5d6a7"))
	eq_vbox.add_child(_equip_stat_label)

	# === 中栏：背包网格 + 一键整理 + 详情/丢弃 ===
	var mid_vbox := VBoxContainer.new()
	mid_vbox.custom_minimum_size.x = 445
	mid_vbox.add_theme_constant_override("separation", 8)
	body.add_child(mid_vbox)

	var inv_bar := HBoxContainer.new()
	mid_vbox.add_child(inv_bar)
	var inv_sub := Label.new()
	inv_sub.text = "背包空间（首行为快捷栏 1~8）"
	inv_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_sub.add_theme_font_size_override("font_size", 13)
	inv_sub.add_theme_color_override("font_color", Color("#b0bec5"))
	inv_bar.add_child(inv_sub)

	var sort_btn := Button.new()
	sort_btn.text = "一键整理合并"
	UIHelper.style_button(sort_btn, Color(0.20, 0.34, 0.24), Color(0.28, 0.46, 0.32))
	sort_btn.pressed.connect(func():
		GameManager.sort_and_merge_inventory()
	)
	inv_bar.add_child(sort_btn)

	_grid = GridContainer.new()
	_grid.columns = 8
	_grid.add_theme_constant_override("h_separation", 5)
	_grid.add_theme_constant_override("v_separation", 5)
	mid_vbox.add_child(_grid)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color(0.10, 0.09, 0.08, 0.9), Color(0.38, 0.30, 0.20)))
	mid_vbox.add_child(detail_panel)

	var detail_vbox := VBoxContainer.new()
	detail_panel.add_child(detail_vbox)

	_detail_label = Label.new()
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_label.add_theme_font_size_override("font_size", 12)
	detail_vbox.add_child(_detail_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	detail_vbox.add_child(btn_row)

	var equip_btn := Button.new()
	equip_btn.text = "穿戴防具"
	equip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIHelper.style_button(equip_btn)
	equip_btn.pressed.connect(func():
		if _selected_inv_index >= 0:
			if GameManager.equip_from_inventory(_selected_inv_index):
				_selected_inv_index = -1
	)
	btn_row.add_child(equip_btn)

	var drop_btn := Button.new()
	drop_btn.text = "丢到地面"
	drop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIHelper.style_button(drop_btn)
	drop_btn.pressed.connect(_on_drop_selected)
	btn_row.add_child(drop_btn)

	_trash_panel = PanelContainer.new()
	_trash_panel.custom_minimum_size = Vector2(138, 34)
	var trash_st := UIHelper.make_panel_style(Color(0.32, 0.11, 0.12, 0.95), Color("#ef5350"), 5)
	trash_st.set_content_margin_all(5)
	_trash_panel.add_theme_stylebox_override("panel", trash_st)
	_trash_panel.tooltip_text = "把物品拖到这里直接销毁，或选中物品后点击销毁（特殊工具/装备需二次确认）"
	_trash_panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _selected_inv_index >= 0:
				_try_trash_inv_slot(_selected_inv_index)
	)
	var trash_lbl := Label.new()
	trash_lbl.text = "垃圾桶 · 销毁"
	trash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trash_lbl.add_theme_font_size_override("font_size", 12)
	trash_lbl.add_theme_color_override("font_color", Color("#ffcdd2"))
	trash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trash_panel.add_child(trash_lbl)
	btn_row.add_child(_trash_panel)

	# === 右栏：多站点分类制作 ===
	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 8)
	body.add_child(right_vbox)

	_station_label = Label.new()
	_station_label.add_theme_font_size_override("font_size", 12)
	right_vbox.add_child(_station_label)

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 3)
	right_vbox.add_child(cat_row)

	var cats := [
		["all", "全部"],
		["tool", "工具弓剑"],
		["equip", "防具饰品"],
		["structure", "建筑烹饪锅"],
		["material", "材料箭矢"],
		["supply", "补给"],
		["roast", "烤制"]
	]
	for pair in cats:
		var cid: String = pair[0]
		var cname: String = pair[1]
		var b := Button.new()
		b.text = cname
		b.add_theme_font_size_override("font_size", 12)
		UIHelper.style_button(b)
		b.pressed.connect(func():
			SfxManager.play("ui_click")
			_current_category = cid
			refresh()
		)
		cat_row.add_child(b)
		_cat_buttons[cid] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(scroll)

	_recipe_list = VBoxContainer.new()
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_recipe_list)

	# 拖拽跟随浮标图标
	_drag_ghost = TextureRect.new()
	_drag_ghost.custom_minimum_size = Vector2(36, 36)
	_drag_ghost.size = Vector2(36, 36)
	_drag_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drag_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.visible = false
	add_child(_drag_ghost)

func _refresh_style() -> void:
	for part in _style_buttons:
		var btn: Button = _style_buttons[part]
		btn.text = "%s · %s" % [btn.get_meta("label"),GameManager.LOOK_OPTIONS[part][GameManager.appearance[part]]]
	_paperdoll_canvas.queue_redraw()

func _draw_paperdoll_preview() -> void:
	var sz := _paperdoll_canvas.size
	_paperdoll_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.15, 0.17, 0.15, 1.0))
	var dname: String = PREVIEW_DIRS[_preview_dir_idx]
	ArtDB.farmer.paint(_paperdoll_canvas, Vector2(sz.x * 0.5, sz.y - 15), dname, GameManager.equipment, GameManager.appearance, 2.5, Color.WHITE, {"time":_preview_time})
	_paperdoll_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.45, 0.36, 0.24), false, 1.2)

func refresh() -> void:
	GameManager.ensure_inventory_size()
	_refresh_style()

	for sname in GameManager.EQUIP_SLOTS:
		var sp: PanelContainer = _equip_slot_panels[sname]
		var edata = GameManager.equipment.get(sname, null)
		UIHelper.populate_slot_visual(sp, edata, String(ItemDB.EQUIP_SLOT_NAMES.get(sname, "")))

	var eq := GameManager.get_equip_totals()
	_equip_stat_label.text = "总防御：%d  |  移速：+%d%%\n保暖：%d (≥25免冬冻)  |  消暑：%d (≥20免夏暑)\n饱食减耗：%d%%  |  随身照明：%.1f格" % [
		int(eq["defense"]),
		int(round(float(eq["speed_bonus"]) * 100.0)),
		int(eq["warmth"]),
		int(eq["coolness"]),
		int(round(float(eq["hunger_save"]) * 100.0)),
		float(eq["glow_radius"])
	]

	for c in _grid.get_children():
		c.queue_free()
	_inv_slot_panels.clear()

	var slot_px := 43 if GameManager.inventory.size() > 40 else (46 if GameManager.inventory.size() > 32 else 48)
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	for i in range(GameManager.inventory.size()):
		var slot_p := PanelContainer.new()
		slot_p.custom_minimum_size = Vector2(slot_px, slot_px)
		var badge := str(i + 1) if i < 8 else ""
		UIHelper.populate_slot_visual(slot_p, GameManager.inventory[i], badge, i == _selected_inv_index)
		var idx := i
		slot_p.gui_input.connect(func(ev: InputEvent): _on_inv_slot_input(ev, idx))
		_grid.add_child(slot_p)
		_inv_slot_panels.append(slot_p)

	if _selected_inv_index >= 0 and _selected_inv_index < GameManager.inventory.size() and GameManager.inventory[_selected_inv_index] != null:
		_detail_label.text = UIHelper.format_item_tooltip(GameManager.inventory[_selected_inv_index])
	else:
		_detail_label.text = "提示：拖拽可移位/穿戴/拖入垃圾桶销毁；右键空位直接整理背包，右键防具穿戴，右键材料对半拆分。"

	var stations := {"hand": true, "workbench": false, "campfire": false}
	if GameManager.player_node != null and GameManager.player_node.has_method("get_nearby_stations"):
		stations = GameManager.player_node.get_nearby_stations()

	var wb_txt := "✓木工工作台" if stations.get("workbench", false) else "✗工作台(未靠近)"
	var cf_txt := "✓燃烧篝火" if stations.get("campfire", false) else "✗篝火(未靠近)"
	_station_label.text = "制作站：✓随身手搓 | %s | %s" % [wb_txt, cf_txt]

	for cid in _cat_buttons.keys():
		var btn: Button = _cat_buttons[cid]
		btn.modulate = Color(1.0, 0.92, 0.55) if cid == _current_category else Color(0.82, 0.82, 0.82)

	for c in _recipe_list.get_children():
		c.queue_free()

	for recipe in ItemDB.recipes:
		var rcat := String(recipe.get("category", "material"))
		if _current_category != "all" and rcat != _current_category:
			continue
		_recipe_list.add_child(_build_recipe_card(recipe, stations))

# ==================== 鼠标拖拽（Drag & Drop）与点击交互 ====================

func _on_inv_slot_input(ev: InputEvent, idx: int) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	var slot = GameManager.inventory[idx]
	if ev.button_index == MOUSE_BUTTON_LEFT:
		if Input.is_key_pressed(KEY_SHIFT):
			_quick_move_hotbar_bag(idx)
			return
		_selected_inv_index = idx if slot != null else -1
		if slot != null:
			_start_drag("inv", idx, "", String(slot["id"]))
		refresh()
	elif ev.button_index == MOUSE_BUTTON_RIGHT:
		if slot == null:
			GameManager.sort_and_merge_inventory()
			return
		var idef := ItemDB.get_item(String(slot["id"]))
		if String(idef.get("category", "")) == "equipment":
			GameManager.equip_from_inventory(idx)
			_selected_inv_index = -1
			return
		GameManager.split_slot_half(GameManager.inventory, idx)
		SfxManager.play("ui_click")

func _on_equip_slot_input(ev: InputEvent, slot_key: String) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	var edata = GameManager.equipment.get(slot_key, null)
	if ev.button_index == MOUSE_BUTTON_LEFT and edata != null:
		_start_drag("equip", -1, slot_key, String(edata["id"]))
	elif ev.button_index == MOUSE_BUTTON_RIGHT and edata != null:
		GameManager.unequip_to_inventory(slot_key)

func _start_drag(from_type: String, inv_idx: int, equip_key: String, item_id: String) -> void:
	_dragging = true
	_drag_from_type = from_type
	_drag_from_inv = inv_idx
	_drag_from_equip = equip_key
	_drag_ghost.texture = ArtDB.get_item_icon(item_id)
	_drag_ghost.global_position = get_viewport().get_mouse_position() - Vector2(18, 18)
	_drag_ghost.visible = true

func _cancel_drag() -> void:
	_dragging = false
	_drag_from_type = ""
	_drag_from_inv = -1
	_drag_from_equip = ""
	if _drag_ghost != null:
		_drag_ghost.visible = false

func _finish_drag(release_pos: Vector2) -> void:
	var src_type := _drag_from_type
	var src_inv := _drag_from_inv
	var src_eq := _drag_from_equip
	_cancel_drag()

	# 0. 检查是否松开在垃圾桶上
	if _trash_panel != null and is_instance_valid(_trash_panel) and _trash_panel.get_global_rect().has_point(release_pos):
		if src_type == "inv" and src_inv >= 0:
			_try_trash_inv_slot(src_inv)
		return

	# 1. 检查是否松开在某个穿戴槽上
	for sname in _equip_slot_panels.keys():
		var sp: PanelContainer = _equip_slot_panels[sname]
		if sp.get_global_rect().has_point(release_pos):
			if src_type == "inv" and src_inv >= 0:
				var slot = GameManager.inventory[src_inv]
				if slot != null:
					var eslot := String(ItemDB.get_item(String(slot["id"])).get("equip_slot", ""))
					if eslot == sname:
						GameManager.equip_from_inventory(src_inv)
					else:
						SfxManager.play("error")
						EventBus.toast_requested.emit("该物品不能穿戴在【%s】部位！" % ItemDB.EQUIP_SLOT_NAMES.get(sname, sname), Color("#ef5350"))
			elif src_type == "equip" and src_eq == sname:
				# 原位轻点卸下装备
				GameManager.unequip_to_inventory(src_eq)
			return

	# 2. 检查是否松开在某个背包格上
	for i in range(_inv_slot_panels.size()):
		var ip: PanelContainer = _inv_slot_panels[i]
		if ip.get_global_rect().has_point(release_pos):
			if src_type == "inv" and src_inv >= 0 and src_inv != i:
				GameManager.swap_slots(GameManager.inventory, src_inv, GameManager.inventory, i)
				_selected_inv_index = i
				SfxManager.play("ui_click")
				refresh()
			elif src_type == "equip" and not src_eq.is_empty():
				GameManager.unequip_to_inventory(src_eq, i)
			return

	# 若从装备槽轻点原地释放也允许直接卸下
	if src_type == "equip" and not src_eq.is_empty():
		GameManager.unequip_to_inventory(src_eq)

func _quick_move_hotbar_bag(idx: int) -> void:
	var slot = GameManager.inventory[idx]
	if slot == null:
		return
	var start_i := 8 if idx < 8 else 0
	var end_i := GameManager.inventory.size() if idx < 8 else 8
	for dst in range(start_i, end_i):
		if GameManager.inventory[dst] == null:
			GameManager.swap_slots(GameManager.inventory, idx, GameManager.inventory, dst)
			SfxManager.play("ui_click")
			return

func _try_trash_inv_slot(idx: int) -> void:
	if idx < 0 or idx >= GameManager.inventory.size():
		return
	var slot = GameManager.inventory[idx]
	if slot == null:
		return
	var iid := String(slot["id"])
	if not ItemDB.is_sellable(iid) and _pending_trash_idx != idx:
		_pending_trash_idx = idx
		_selected_inv_index = idx
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】属于特殊工具/装备，再点一次或再拖一次垃圾桶确认销毁！" % ItemDB.get_item_name(iid), Color("#ffb74d"))
		return
	_pending_trash_idx = -1
	GameManager.destroy_inventory_slot(idx)
	if _selected_inv_index == idx:
		_selected_inv_index = -1

func _on_drop_selected() -> void:
	if _selected_inv_index < 0 or _selected_inv_index >= GameManager.inventory.size():
		return
	var slot = GameManager.inventory[_selected_inv_index]
	if slot == null:
		return
	if GameManager.world_node != null and GameManager.player_node != null:
		var drop_pos: Vector2 = GameManager.player_node.global_position + GameManager.player_node.facing * 26.0
		GameManager.world_node.spawn_player_dropped_slot(drop_pos, slot, int(slot["count"]), GameManager.player_node.facing)
		GameManager.inventory[_selected_inv_index] = null
		_selected_inv_index = -1
		SfxManager.play("ui_click")
		EventBus.inventory_changed.emit()

func _build_recipe_card(recipe: Dictionary, stations: Dictionary) -> PanelContainer:
	var out_id := String(recipe["output"])
	var out_cnt := int(recipe.get("count", 1))
	var out_def := ItemDB.get_item(out_id)
	var station := String(recipe.get("station", "hand"))
	var station_ok := (station == "hand") or bool(stations.get(station, false))
	var mat_ok := GameManager.has_ingredients(recipe.get("ingredients", {}))
	var craftable := station_ok and mat_ok

	var card := PanelContainer.new()
	var bg := Color(0.18, 0.22, 0.16, 0.92) if craftable else Color(0.15, 0.14, 0.13, 0.85)
	var bd := Color(0.52, 0.78, 0.45) if craftable else Color(0.35, 0.30, 0.26)
	var st := UIHelper.make_panel_style(bg, bd, 6)
	st.set_content_margin_all(7)
	card.add_theme_stylebox_override("panel", st)
	card.tooltip_text = String(out_def.get("desc", ""))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	card.add_child(hbox)

	var icon := TextureRect.new()
	icon.texture = ArtDB.get_item_icon(out_id)
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(icon)

	var mid_col := VBoxContainer.new()
	mid_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(mid_col)

	var station_cn := "手搓"
	if station == "workbench":
		station_cn = "工作台"
	elif station == "campfire":
		station_cn = "篝火"

	var name_lbl := Label.new()
	var cnt_str := (" ×%d" % out_cnt) if out_cnt > 1 else ""
	name_lbl.text = "%s%s [%s]" % [out_def.get("name", out_id), cnt_str, station_cn]
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color("#fff8e1") if station_ok else Color("#9e9e9e"))
	mid_col.add_child(name_lbl)

	var ings: Dictionary = recipe.get("ingredients", {})
	var parts: Array[String] = []
	for ing_id in ings.keys():
		var need := int(ings[ing_id])
		var have := GameManager.count_item(String(ing_id))
		parts.append("%s %d/%d" % [ItemDB.get_item_name(String(ing_id)), have, need])

	var ing_lbl := Label.new()
	ing_lbl.text = " + ".join(parts)
	ing_lbl.add_theme_font_size_override("font_size", 11)
	ing_lbl.add_theme_color_override("font_color", Color("#a5d6a7") if mat_ok else Color("#ef9a9a"))
	mid_col.add_child(ing_lbl)

	var btn := Button.new()
	btn.text = "制作" if station_ok else "需%s" % station_cn
	btn.disabled = not craftable
	UIHelper.style_button(btn)
	btn.pressed.connect(func():
		GameManager.craft_recipe(recipe, stations)
	)
	hbox.add_child(btn)
	return card
