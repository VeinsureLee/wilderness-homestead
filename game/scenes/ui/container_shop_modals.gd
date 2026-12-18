class_name ContainerShopModals
extends Control
## 集成三大交互界面：
## 1. 储物木箱（支持鼠标拖拽、一键存入同类物资、箱内与背包一键整理）
## 2. 出货箱（次日结算，拦截特殊不可售物品）
## 3. 四格烹饪锅、堆肥和加工设施，配方根据已放入的材料动态筛选。
## 4. 家园自助货摊（购买四季种子/箭矢/扩容包 + 即时出售可售物资）

var mode: String = "none" # "none" | "chest" | "shipping" | "shop" | "cookpot" | "furnace" | "repair"
signal seed_info_requested(crop_id: String, season: String)

var _active_struct_data: Dictionary = {}

# 拖拽状态（木箱/出货箱/烹饪锅共用）
var _dragging: bool = false
var _drag_src_arr: Array = []
var _drag_src_idx: int = -1
var _drag_ghost: TextureRect
var _left_slot_panels: Array[PanelContainer] = []
var _right_slot_panels: Array[PanelContainer] = []
var _chest_trash_panel: PanelContainer = null
var _pending_trash_sig: String = ""

var _kitchen := preload("res://scenes/ui/kitchen_panel.gd").new()
var _frame: PanelContainer
var _kitchen_pending := false
var _shop_tab := ""
var _shop_dirty := false
var _shop_scroll: ScrollContainer
var _title_label: Label
var _sub_label: Label
var _left_box: VBoxContainer
var _right_box: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_shell()
	EventBus.inventory_changed.connect(func():
		if visible and mode == "shop":
			_queue_shop_refresh()
		elif visible and mode=="cookpot":
			_queue_kitchen_refresh()
		elif visible:
			refresh()
	)
	EventBus.day_settled.connect(func(_day, _weather, _income):
		if visible and mode=="cookpot":
			_queue_kitchen_refresh()
	)

func _queue_kitchen_refresh() -> void:
	if not _kitchen_pending:
		_kitchen_pending = true
		_refresh_kitchen.call_deferred()

func _refresh_kitchen() -> void:
	_kitchen_pending = false
	if visible and mode=="cookpot":
		refresh()

func _process(_delta: float) -> void:
	if visible and _dragging and _drag_ghost != null:
		_drag_ghost.global_position = get_viewport().get_mouse_position() - Vector2(18, 18)

func _input(event: InputEvent) -> void:
	if not visible or not _dragging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_finish_container_drag(get_viewport().get_mouse_position())

func open_chest(chest_data: Dictionary) -> void:
	mode = "chest"
	_active_struct_data = chest_data
	if not _active_struct_data.has("inventory"):
		var arr := []
		arr.resize(16)
		_active_struct_data["inventory"] = arr
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func open_cookpot(cookpot_data: Dictionary) -> void:
	mode = "cookpot"
	_active_struct_data = cookpot_data
	_kitchen.reset()
	if not _active_struct_data.has("id"):
		_active_struct_data["id"] = "cookpot"
	if not _active_struct_data.has("slots"):
		_active_struct_data["slots"] = [null, null, null, null]
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func inspect_recipe() -> void:
	var station := String(_active_struct_data.id)
	var target: Dictionary = _active_struct_data.get("job",{})
	if target.is_empty():
		target = KitchenRules.result(station, _active_struct_data.slots)
	if target.is_empty() or target.output=="wet_goop":
		var matches := KitchenRules.choices(station, _active_struct_data.slots)
		target = {} if matches.is_empty() else matches[0].recipe
	EventBus.open_recipe_requested.emit(station,target)

func resume_kitchen() -> void:
	if mode=="cookpot":
		show()
		GameManager.ui_modal_open = true

func open_furnace(furnace_data: Dictionary) -> void:
	mode = "furnace"
	_active_struct_data = furnace_data
	if not _active_struct_data.has("fuel"):
		_active_struct_data["fuel"] = 0.0
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func open_repair() -> void:
	mode = "repair"
	_active_struct_data = {}
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func open_shipping_bin() -> void:
	mode = "shipping"
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func open_shop() -> void:
	mode = "shop"
	_shop_tab = TimeManager.get_season()
	_shop_scroll = null
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func close_modal() -> void:
	if not visible:
		return
	_cancel_drag()
	visible = false
	mode = "none"
	_active_struct_data = {}
	GameManager.ui_modal_open = false

func _build_shell() -> void:
	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.56)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	_frame = panel
	panel.custom_minimum_size = Vector2(960, 560)
	panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 16)
	_title_label.add_theme_color_override("font_color", Color("#ffe082"))
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Esc]"
	UIHelper.style_button(close_btn)
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	header.add_child(close_btn)

	_sub_label = Label.new()
	_sub_label.add_theme_font_size_override("font_size", 13)
	_sub_label.add_theme_color_override("font_color", Color("#b2dfdb"))
	vbox.add_child(_sub_label)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(cols)

	_left_box = VBoxContainer.new()
	_left_box.custom_minimum_size.x = 452
	_left_box.add_theme_constant_override("separation", 6)
	cols.add_child(_left_box)

	_right_box = VBoxContainer.new()
	_right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_box.add_theme_constant_override("separation", 6)
	cols.add_child(_right_box)

	_drag_ghost = TextureRect.new()
	_drag_ghost.custom_minimum_size = Vector2(36, 36)
	_drag_ghost.size = Vector2(36, 36)
	_drag_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drag_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.visible = false
	add_child(_drag_ghost)

func refresh() -> void:
	_frame.custom_minimum_size = Vector2(1050,602) if mode=="cookpot" else Vector2(960,560)
	_left_slot_panels.clear()
	_right_slot_panels.clear()
	_chest_trash_panel = null
	for c in _left_box.get_children():
		c.queue_free()
	for c in _right_box.get_children():
		c.queue_free()

	match mode:
		"chest", "shipping":
			_build_container_view()
		"cookpot":
			_kitchen.build(_active_struct_data,_title_label,_sub_label,_left_box,_right_box)
		"furnace":
			_build_furnace_view()
		"repair":
			_build_repair_view()
		"shop":
			_build_shop_view()

# ==================== 1. 储物木箱 & 出货箱（支持拖拽 + 一键存入同类） ====================

func _build_container_view() -> void:
	var is_ship := (mode == "shipping")
	_title_label.text = "出货箱（放入可售物资，次日清晨自动汇总结算金币）" if is_ship else "储物木箱（支持拖拽换位、点击存取与一键存入同类物资）"

	if _active_struct_data.get("mount_bag",false):
		_title_label.text = "坐骑驮包"
	var target_arr: Array = GameManager.shipping_bin if is_ship else _active_struct_data["inventory"]
	if is_ship:
		var pending := 0
		for s in target_arr:
			if s != null:
				pending += ItemDB.slot_price(s) * int(s["count"])
		_sub_label.text = "预计明日清晨结算收入：+%d 金币  |  工具、武器、防具、火把与建筑不可出售" % pending
	else:
		_sub_label.text = "右键转移 1 个。室外木箱/驮包食物存 12 天，农舍室内/冰袋鞍存 24 天；同保鲜档自动堆叠。"

	var l_head := HBoxContainer.new()
	_left_box.add_child(l_head)
	var l_lbl := Label.new()
	l_lbl.text = "我的背包（金币：%d）" % GameManager.gold
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_head.add_child(l_lbl)

	var sort_bag_btn := Button.new()
	sort_bag_btn.text = "整理背包"
	UIHelper.style_button(sort_bag_btn)
	sort_bag_btn.pressed.connect(func(): GameManager.sort_and_merge_inventory())
	l_head.add_child(sort_bag_btn)

	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 4)
	inv_grid.add_theme_constant_override("v_separation", 4)
	_left_box.add_child(inv_grid)

	GameManager.ensure_inventory_size()
	var slot_px := 44 if GameManager.inventory.size() > 32 else 48
	for i in range(GameManager.inventory.size()):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(slot_px, slot_px)
		UIHelper.populate_slot_visual(p, GameManager.inventory[i], str(i + 1) if i < 8 else "", false, is_ship)
		var idx := i
		p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed:
				if ev.button_index == MOUSE_BUTTON_LEFT:
					if GameManager.inventory[idx] != null:
						_start_drag(GameManager.inventory, idx, String(GameManager.inventory[idx]["id"]))
				elif ev.button_index == MOUSE_BUTTON_RIGHT:
					if GameManager.inventory[idx] == null:
						GameManager.sort_and_merge_inventory()
					else:
						_transfer_single(GameManager.inventory, idx, target_arr, is_ship)
		)
		inv_grid.add_child(p)
		_left_slot_panels.append(p)

	var r_head := HBoxContainer.new()
	r_head.add_theme_constant_override("separation", 6)
	_right_box.add_child(r_head)

	var r_lbl := Label.new()
	r_lbl.text = "出货箱（16 格）" if is_ship else (("坐骑驮包" if _active_struct_data.get("mount_bag",false) else "储物木箱")+"（%d 格）"%target_arr.size())
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_head.add_child(r_lbl)

	if not is_ship:
		var qstack_btn := Button.new()
		qstack_btn.text = "一键存入同类物资"
		UIHelper.style_button(qstack_btn, Color(0.20, 0.36, 0.24), Color(0.28, 0.48, 0.32))
		qstack_btn.pressed.connect(func(): GameManager.quick_stack_to_container(target_arr))
		r_head.add_child(qstack_btn)

		var sort_box_btn := Button.new()
		sort_box_btn.text = "整理木箱"
		UIHelper.style_button(sort_box_btn)
		sort_box_btn.pressed.connect(func(): GameManager.sort_container_array(target_arr))
		r_head.add_child(sort_box_btn)

	var box_grid := GridContainer.new()
	box_grid.columns = 4
	box_grid.add_theme_constant_override("h_separation", 8)
	box_grid.add_theme_constant_override("v_separation", 8)
	_right_box.add_child(box_grid)

	for j in range(target_arr.size()):
		var cp := PanelContainer.new()
		cp.custom_minimum_size = Vector2(54, 54)
		UIHelper.populate_slot_visual(cp, target_arr[j])
		var cidx := j
		cp.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed:
				if ev.button_index == MOUSE_BUTTON_LEFT:
					if target_arr[cidx] != null:
						_start_drag(target_arr, cidx, String(target_arr[cidx]["id"]))
				elif ev.button_index == MOUSE_BUTTON_RIGHT:
					if target_arr[cidx] == null and not is_ship:
						GameManager.sort_container_array(target_arr)
					else:
						_transfer_single(target_arr, cidx, GameManager.inventory, false)
		)
		box_grid.add_child(cp)
		_right_slot_panels.append(cp)

	if not is_ship:
		_chest_trash_panel = PanelContainer.new()
		_chest_trash_panel.custom_minimum_size = Vector2(240, 38)
		var tst := UIHelper.make_panel_style(Color(0.28, 0.11, 0.12, 0.92), Color("#ef5350"), 5)
		tst.set_content_margin_all(6)
		_chest_trash_panel.add_theme_stylebox_override("panel", tst)
		var tlbl := Label.new()
		tlbl.text = "垃圾桶：拖拽杂物至此销毁（特殊物品需拖两次确认）"
		tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tlbl.add_theme_font_size_override("font_size", 12)
		tlbl.add_theme_color_override("font_color", Color("#ffcdd2"))
		tlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_chest_trash_panel.add_child(tlbl)
		_right_box.add_child(_chest_trash_panel)

func _start_drag(arr: Array, idx: int, item_id: String) -> void:
	_dragging = true
	_drag_src_arr = arr
	_drag_src_idx = idx
	_drag_ghost.texture = ArtDB.get_item_icon(item_id)
	_drag_ghost.global_position = get_viewport().get_mouse_position() - Vector2(18, 18)
	_drag_ghost.visible = true

func _cancel_drag() -> void:
	_dragging = false
	_drag_src_idx = -1
	if _drag_ghost != null:
		_drag_ghost.visible = false

func _finish_container_drag(release_pos: Vector2) -> void:
	var src_arr := _drag_src_arr
	var src_idx := _drag_src_idx
	_cancel_drag()
	if src_idx < 0 or not (mode in ["chest", "shipping"]):
		return

	var is_ship := (mode == "shipping")
	var target_arr: Array = GameManager.shipping_bin if is_ship else _active_struct_data["inventory"]

	if _chest_trash_panel != null and is_instance_valid(_chest_trash_panel) and _chest_trash_panel.get_global_rect().has_point(release_pos):
		var tslot = src_arr[src_idx]
		if tslot != null:
			var tid := String(tslot["id"])
			var sig := "%s:%d:%s" % [str(src_arr.hash()), src_idx, tid]
			if not ItemDB.is_sellable(tid) and _pending_trash_sig != sig:
				_pending_trash_sig = sig
				SfxManager.play("error")
				EventBus.toast_requested.emit("【%s】属于特殊装备/工具，再拖一次到垃圾桶确认销毁！" % ItemDB.get_item_name(tid), Color("#ffb74d"))
				return
			_pending_trash_sig = ""
			var tname := ItemDB.get_item_name(tid)
			var tcnt := int(tslot.get("count", 1))
			src_arr[src_idx] = null
			SfxManager.play("ui_click")
			EventBus.inventory_changed.emit()
			EventBus.toast_requested.emit("已销毁 %s ×%d" % [tname, tcnt], Color("#ef9a9a"))
		return

	for i in range(_left_slot_panels.size()):
		if _left_slot_panels[i].get_global_rect().has_point(release_pos):
			if src_arr == GameManager.inventory and src_idx == i:
				# 原地轻点 = 快速转入右侧容器
				if GameManager.transfer_slot_to_array(GameManager.inventory, src_idx, target_arr, is_ship):
					SfxManager.play("ui_click")
			else:
				GameManager.swap_slots(src_arr, src_idx, GameManager.inventory, i)
				SfxManager.play("ui_click")
			return

	for j in range(_right_slot_panels.size()):
		if _right_slot_panels[j].get_global_rect().has_point(release_pos):
			if src_arr == target_arr and src_idx == j:
				# 原地轻点 = 快速取回背包
				if GameManager.transfer_slot_to_array(target_arr, src_idx, GameManager.inventory, false):
					SfxManager.play("ui_click")
			else:
				var slot = src_arr[src_idx]
				if is_ship and slot != null and not ItemDB.is_sellable(String(slot["id"])):
					SfxManager.play("error")
					EventBus.toast_requested.emit("【%s】不可出售！" % ItemDB.get_item_name(String(slot["id"])), Color("#ef5350"))
					return
				GameManager.swap_slots(src_arr, src_idx, target_arr, j)
				SfxManager.play("ui_click")
			return

func _transfer_single(from_arr: Array, idx: int, to_arr: Array, require_sellable: bool) -> void:
	var slot = from_arr[idx]
	if slot == null:
		return
	var item_id := String(slot["id"])
	if require_sellable and not ItemDB.is_sellable(item_id):
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】属于特殊物品，不可出售！" % ItemDB.get_item_name(item_id), Color("#ef5350"))
		return
	var max_s := ItemDB.get_max_stack(item_id)
	var placed := false
	if max_s > 1:
		for i in range(to_arr.size()):
			if to_arr[i] != null and GameManager.same_stack(slot,to_arr[i]) and int(to_arr[i]["count"]) < max_s:
				GameManager.merge_stack_age(to_arr[i], 1, float(slot.get("age", 0.0)))
				to_arr[i]["count"] += 1
				placed = true
				break
	if not placed:
		for i in range(to_arr.size()):
			if to_arr[i] == null:
				var single: Dictionary = slot.duplicate(true)
				single["count"] = 1
				to_arr[i] = single
				placed = true
				break
	if placed:
		slot["count"] -= 1
		if int(slot["count"]) <= 0:
			from_arr[idx] = null
		SfxManager.play("ui_click")
		EventBus.inventory_changed.emit()

# ==================== 2.5 石制熔炉（木头/木炭生火 + 四阶矿物冶炼成锭） ====================

func _build_furnace_view() -> void:
	var cur_fuel := float(_active_struct_data.get("fuel", 0.0))
	_title_label.text = "石制熔炉 — 矿物冶炼与烧炭（当前炉火热量：%.0f / 240 · %s）" % [cur_fuel, KitchenRules.status(_active_struct_data)]
	_sub_label.text = "投入矿石后合上面板即可自由活动，烧炼完成后炉顶会弹出气泡，路过按 E 直接取锭（Shift+点击一次连投最多 5 份）！"

	# 左栏：炉火进度条 + 快捷添柴/添炭按钮 + 背包物资总览
	var fuel_bar := ProgressBar.new()
	fuel_bar.max_value = 240.0
	fuel_bar.value = cur_fuel
	fuel_bar.custom_minimum_size.y = 20
	var f_fg := StyleBoxFlat.new()
	f_fg.bg_color = Color("#ff7043")
	f_fg.set_corner_radius_all(4)
	fuel_bar.add_theme_stylebox_override("fill", f_fg)
	_left_box.add_child(fuel_bar)

	var fuel_btns := HBoxContainer.new()
	fuel_btns.add_theme_constant_override("separation", 6)
	_left_box.add_child(fuel_btns)

	for f_pair in [
		["wood", "添木头 (+45热)"],
		["charcoal", "添木炭 (+115热)"],
		["slime_gel", "添凝胶 (+60热)"]
	]:
		var fid: String = f_pair[0]
		var have_f := GameManager.count_item(fid)
		var fb := Button.new()
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.text = "%s [%d]" % [f_pair[1], have_f]
		fb.disabled = (have_f <= 0 or cur_fuel >= 235.0)
		UIHelper.style_button(fb, Color(0.36, 0.20, 0.12), Color(0.48, 0.28, 0.16))
		fb.pressed.connect(func(): _add_furnace_fuel(fid))
		fuel_btns.add_child(fb)

	var bag_lbl := Label.new()
	bag_lbl.text = "背包矿石与燃料（点击燃料物品也可直接投入炉膛）："
	bag_lbl.add_theme_font_size_override("font_size", 12)
	bag_lbl.add_theme_color_override("font_color", Color("#b0bec5"))
	_left_box.add_child(bag_lbl)

	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 4)
	inv_grid.add_theme_constant_override("v_separation", 4)
	_left_box.add_child(inv_grid)

	GameManager.ensure_inventory_size()
	var f_slot_px := 44 if GameManager.inventory.size() > 32 else 48
	for i in range(GameManager.inventory.size()):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(f_slot_px, f_slot_px)
		var slot = GameManager.inventory[i]
		UIHelper.populate_slot_visual(p, slot, str(i + 1) if i < 8 else "")
		var idx := i
		p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if GameManager.inventory[idx] != null:
					var iid := String(GameManager.inventory[idx]["id"])
					if ItemDB.get_item(iid).has("fuel_value"):
						_add_furnace_fuel(iid)
		)
		inv_grid.add_child(p)

	# 右栏：当前烧炼进度卡片（若有） + 可拓展冶炼配方列表（来自 data/furnace_recipes.json）
	var has_job := _active_struct_data.has("job")
	if has_job:
		var job: Dictionary = _active_struct_data["job"]
		var left_m := KitchenRules.minutes_left(_active_struct_data)
		var jcard := PanelContainer.new()
		var jst := UIHelper.make_panel_style(Color(0.22, 0.16, 0.12, 0.95), Color("#ffb74d") if left_m > 0 else Color("#81c784"), 6)
		jst.set_content_margin_all(8)
		jcard.add_theme_stylebox_override("panel", jst)
		_right_box.add_child(jcard)

		var jv := VBoxContainer.new()
		jv.add_theme_constant_override("separation", 6)
		jcard.add_child(jv)

		var jh := HBoxContainer.new()
		jh.add_theme_constant_override("separation", 10)
		jv.add_child(jh)

		var jicon := TextureRect.new()
		jicon.texture = ArtDB.get_item_icon(String(job.output))
		jicon.custom_minimum_size = Vector2(36, 36)
		jicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		jicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		jh.add_child(jicon)

		var jlbl := Label.new()
		jlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jlbl.text = "%s ×%d  —  %s" % [ItemDB.get_item_name(String(job.output)), int(job.count), "烧炼完成！" if left_m == 0 else ("还需 " + KitchenRules.duration(left_m) + "（关闭界面后继续烧炼）")]
		jlbl.add_theme_color_override("font_color", Color("#a5d6a7") if left_m == 0 else Color("#ffe082"))
		jh.add_child(jlbl)

		var claim_b := Button.new()
		claim_b.text = "领取成品" if left_m == 0 else "烧炼中..."
		claim_b.disabled = left_m > 0
		UIHelper.style_button(claim_b, Color("#32674e"), Color("#4d8762"))
		claim_b.pressed.connect(func():
			if KitchenRules.collect(_active_struct_data):
				_sync_furnace_world_visual()
				refresh()
		)
		jh.add_child(claim_b)

		var jbar := ProgressBar.new()
		jbar.max_value = maxf(1.0, float(job.get("minutes", 20)))
		jbar.value = jbar.max_value - float(left_m)
		jbar.custom_minimum_size.y = 14
		jv.add_child(jbar)

	var r_lbl := Label.new()
	r_lbl.text = "选择要烧炼的金属锭或木炭："
	r_lbl.add_theme_color_override("font_color", Color("#fff59d"))
	_right_box.add_child(r_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_box.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	for frec in ItemDB.furnace_recipes:
		var out_id := String(frec["output"])
		var out_cnt := int(frec.get("count", 1))
		var fcost := float(frec.get("fuel_cost", 20.0))
		var umins := int(frec.get("minutes", 24))
		var ings: Dictionary = frec.get("ingredients", {})
		var mat_ok := GameManager.has_ingredients(ings)
		var fuel_ok := cur_fuel >= fcost
		var can_smelt := mat_ok and fuel_ok and not has_job

		var parts: Array[String] = []
		for ing_id in ings.keys():
			parts.append("%s %d/%d" % [ItemDB.get_item_name(String(ing_id)), GameManager.count_item(String(ing_id)), int(ings[ing_id])])
		var req_line := "原料：%s  |  炉火：%.0f  |  耗时：%s" % [" + ".join(parts), fcost, KitchenRules.duration(umins)]
		var desc_line := "%s\n%s" % [req_line, String(frec.get("desc", ""))]

		var btn_txt := "投入烧炼"
		if has_job:
			btn_txt = "炉膛占用"
		elif not fuel_ok:
			btn_txt = "需添炉火"
		elif not mat_ok:
			btn_txt = "矿石不足"

		var card := _make_shop_row(
			ArtDB.get_item_icon(out_id),
			"%s ×%d" % [ItemDB.get_item_name(out_id), out_cnt],
			desc_line,
			btn_txt,
			can_smelt,
			func(): _smelt_furnace_recipe(frec, 5 if Input.is_key_pressed(KEY_SHIFT) else 1)
		)
		list.add_child(card)

func _add_furnace_fuel(fuel_item_id: String) -> void:
	var idef := ItemDB.get_item(fuel_item_id)
	if not idef.has("fuel_value"):
		return
	var cur_f := float(_active_struct_data.get("fuel", 0.0))
	if cur_f >= 235.0:
		EventBus.toast_requested.emit("石制熔炉的炉火已经非常旺盛了！", Color("#ffcc80"))
		return
	if not GameManager.remove_item(fuel_item_id, 1):
		return
	_active_struct_data["fuel"] = minf(240.0, cur_f + float(idef["fuel_value"]))
	_sync_furnace_world_visual()
	SfxManager.play("craft")
	refresh()

func _smelt_furnace_recipe(frec: Dictionary, times: int) -> void:
	if _active_struct_data.has("job"):
		return
	var out_id := String(frec["output"])
	var out_cnt := int(frec.get("count", 1))
	var fcost := float(frec.get("fuel_cost", 20.0))
	var unit_mins := int(frec.get("minutes", 24))
	var ings: Dictionary = frec.get("ingredients", {})
	var done := 0

	for _k in range(times):
		var cur_f := float(_active_struct_data.get("fuel", 0.0))
		if cur_f < fcost or not GameManager.has_ingredients(ings):
			break
		for ing_id in ings.keys():
			GameManager.remove_item(String(ing_id), int(ings[ing_id]))
		_active_struct_data["fuel"] = maxf(0.0, cur_f - fcost)
		done += 1

	if done > 0:
		var total_mins := unit_mins + (done - 1) * maxi(8, unit_mins / 2)
		_active_struct_data["job"] = {
			"output": out_id,
			"count": done * out_cnt,
			"finish": TimeManager.game_minutes() + float(total_mins),
			"minutes": total_mins
		}
		_sync_furnace_world_visual()
		SfxManager.play("craft")
		EventBus.toast_requested.emit("已投入烧炼：%s ×%d（合上面板后自动冶炼，完成后按 E 领取）" % [ItemDB.get_item_name(out_id), done * out_cnt], Color("#ffe082"))
		refresh()

func _sync_furnace_world_visual() -> void:
	if GameManager.world_node != null:
		GameManager.world_node.refresh_all_active_visuals()
		for ivk in GameManager.world_node._interior_views.keys():
			if is_instance_valid(GameManager.world_node._interior_views[ivk]):
				GameManager.world_node._interior_views[ivk].refresh()

# ==================== 2.8 铁砧修补台（低成本修复残血/破损工具与武器） ====================

func _build_repair_view() -> void:
	_title_label.text = "铁砧修补台 — 修复残血与破损的工具、武器、鱼竿"
	_sub_label.text = "耐久归零的工具不会消失，在这里用少量对应石材或金属锭即可一键修满耐久！"

	var l_lbl := Label.new()
	l_lbl.text = "我的背包（亮色为待修补的工具/武器）："
	l_lbl.add_theme_color_override("font_color", Color("#ffe082"))
	_left_box.add_child(l_lbl)

	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 4)
	inv_grid.add_theme_constant_override("v_separation", 4)
	_left_box.add_child(inv_grid)

	GameManager.ensure_inventory_size()
	var slot_px := 44 if GameManager.inventory.size() > 32 else 48
	var repairable_indices: Array[int] = []
	for i in range(GameManager.inventory.size()):
		var slot = GameManager.inventory[i]
		var need_fix := false
		if slot != null and slot.has("durability"):
			var max_d := int(ItemDB.get_item(String(slot["id"])).get("durability", 0))
			need_fix = max_d > 0 and int(slot["durability"]) < max_d
			if need_fix:
				repairable_indices.append(i)
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(slot_px, slot_px)
		UIHelper.populate_slot_visual(p, slot, str(i + 1) if i < 8 else "", false, slot != null and not need_fix)
		if need_fix:
			var idx := i
			p.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					GameManager.repair_inventory_slot(idx)
			)
		inv_grid.add_child(p)

	var r_head := HBoxContainer.new()
	_right_box.add_child(r_head)
	var r_lbl := Label.new()
	r_lbl.text = "待修补装备列表（共 %d 件）：" % repairable_indices.size()
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_lbl.add_theme_color_override("font_color", Color("#fff59d"))
	r_head.add_child(r_lbl)

	var fix_all_btn := Button.new()
	fix_all_btn.text = "全部一键修补"
	fix_all_btn.disabled = repairable_indices.is_empty()
	UIHelper.style_button(fix_all_btn, Color("#32674e"), Color("#4d8762"))
	fix_all_btn.pressed.connect(func():
		var fixed := 0
		for idx in repairable_indices:
			if GameManager.repair_inventory_slot(idx):
				fixed += 1
		if fixed == 0:
			EventBus.toast_requested.emit("背包内修补材料不足。", Color("#ffb74d"))
	)
	r_head.add_child(fix_all_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_box.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	if repairable_indices.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "当前背包里所有工具和武器都是满耐久状态，无需修补。"
		empty_lbl.add_theme_color_override("font_color", Color("#a5d6a7"))
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(empty_lbl)
		return

	for idx in repairable_indices:
		var slot: Dictionary = GameManager.inventory[idx]
		var iid := String(slot["id"])
		var def := ItemDB.get_item(iid)
		var cur_d := int(slot["durability"])
		var max_d := int(def.get("durability", 45))
		var cost := GameManager.get_repair_cost(slot)
		var can_fix := GameManager.has_ingredients(cost)
		var parts: Array[String] = []
		for ing_id in cost.keys():
			parts.append("%s %d/%d" % [ItemDB.get_item_name(String(ing_id)), GameManager.count_item(String(ing_id)), int(cost[ing_id])])
		var status_tag := "【已破损】" if cur_d <= 0 else ""
		var title_t := "%s%s  (%d / %d)" % [status_tag, def.get("name", iid), cur_d, max_d]
		var desc_t := "修满所需材料：%s" % " + ".join(parts)
		var ridx := idx
		var card := _make_shop_row(
			ArtDB.get_item_icon(iid),
			title_t,
			desc_t,
			"修满耐久" if can_fix else "材料不足",
			can_fix,
			func(): GameManager.repair_inventory_slot(ridx)
		)
		list.add_child(card)

# ==================== 3. 家园自助货摊 ====================

# Shift 连买多份时仅重建一次。等新列表完成布局后再恢复滚动位置。
func _queue_shop_refresh() -> void:
	if _shop_dirty:
		return
	_shop_dirty = true
	_refresh_after_purchase.call_deferred()

func _refresh_after_purchase() -> void:
	_shop_dirty = false
	if visible and mode == "shop":
		refresh()

func _restore_shop_scroll(list: ScrollContainer, offset: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(list) and list == _shop_scroll:
		list.scroll_vertical = offset

func inspect_seed(cid: String = "") -> void:
	if not visible or mode != "shop":
		return
	var s := _shop_tab if _shop_tab != "supplies" else TimeManager.get_season()
	hide()
	seed_info_requested.emit(cid, s)

func resume_shop() -> void:
	if mode == "shop" and not visible:
		show()
		GameManager.ui_modal_open = true

func _select_shop_tab(tab: String) -> void:
	_shop_tab = tab
	_shop_scroll = null
	SfxManager.play("ui_click")
	refresh()

func _build_shop_view() -> void:
	_title_label.text = "家园自助货摊   ·   %s %d 日   ·   持有 %d 金" % [TimeManager.get_season_cn(), TimeManager.get_season_day(), GameManager.gold]
	_sub_label.text = "按 V 进入动物商队，按 G 查看作物图鉴。Shift + 点击可买 5 份种子或卖整组物品。"
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	_left_box.add_child(tabs)
	for key in TimeManager.SEASONS + ["supplies"]:
		var tab := Button.new()
		tab.text = ItemDB.SEASON_NAMES.get(key, "物资")
		tab.add_theme_font_size_override("font_size", 14)
		if key == TimeManager.get_season():
			tab.text += " · 当前"
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_NONE
		UIHelper.style_button(tab, Color("#397358") if key == _shop_tab else Color("#79432f"))
		tab.pressed.connect(_select_shop_tab.bind(key))
		tabs.add_child(tab)
	var previous_y := _shop_scroll.scroll_vertical if is_instance_valid(_shop_scroll) else 0
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_box.add_child(scroll)
	_shop_scroll = scroll
	if previous_y > 0:
		_restore_shop_scroll(scroll, previous_y)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for sitem in ItemDB.shop_items:
		var item_key := String(sitem.get("item_id", ""))
		var cid := String(ItemDB.get_item(item_key).get("crop_id", ""))
		if not cid.is_empty():
			if not ItemDB.is_crop_in_season(cid, _shop_tab):
				continue
		elif item_key != "trellis" and _shop_tab != "supplies":
			continue
		var stype := String(sitem.get("type", "item"))
		var sid := String(sitem["id"])
		var price := int(sitem["price"])

		if stype == "upgrade":
			var up_id := String(sitem["upgrade_id"])
			var owned := GameManager.purchased_upgrades.has(up_id)
			var req := String(sitem.get("requires_upgrade", ""))
			if not req.is_empty() and not GameManager.purchased_upgrades.has(req) and not owned:
				continue
			var card := _make_shop_row(
				ArtDB.get_item_icon("chest"),
				String(sitem["name"]),
				String(sitem.get("desc", "")),
				"已拥有" if owned else "%d 金" % price,
				(not owned) and GameManager.gold >= price,
				func():
					if GameManager.gold >= price and not GameManager.purchased_upgrades.has(up_id):
						GameManager.add_gold(-price)
						GameManager.purchased_upgrades.append(up_id)
						GameManager.ensure_inventory_size()
						SfxManager.play("coin")
						EventBus.inventory_changed.emit()
						EventBus.toast_requested.emit("购买成功：%s！" % sitem["name"], Color("#ffd54f"))
			)
			list.add_child(card)
		else:
			var item_id := String(sitem["item_id"])
			var unit_cnt := int(sitem.get("count", 1))
			var limit := int(sitem.get("daily_limit", 0))
			var bought_today := int(GameManager.daily_shop_counts.get(sid, 0))
			var sold_out := (limit > 0 and bought_today >= limit)
			var title_t := "%s%s" % [ItemDB.get_item_name(item_id), (" ×%d" % unit_cnt) if unit_cnt > 1 else ""]
			if limit > 0:
				title_t += " [今日剩余 %d/%d]" % [maxi(0, limit - bought_today), limit]
			var card2 := _make_shop_row(
				ArtDB.get_item_icon(item_id),
				title_t,
				String(sitem.get("desc", "")),
				"今日售罄" if sold_out else "%d 金" % price,
				(not sold_out) and GameManager.gold >= price,
				func():
					var mult := 5 if (Input.is_key_pressed(KEY_SHIFT) and limit == 0) else 1
					var actual := 0
					for _k in range(mult):
						if GameManager.gold < price:
							break
						var rem := GameManager.add_item(item_id, unit_cnt)
						if rem > 0 and GameManager.world_node != null and GameManager.player_node != null:
							GameManager.world_node.spawn_dropped_item(GameManager.player_node.global_position, item_id, rem)
						GameManager.add_gold(-price)
						if limit > 0:
							GameManager.daily_shop_counts[sid] = int(GameManager.daily_shop_counts.get(sid, 0)) + 1
						actual += 1
					if actual > 0:
						SfxManager.play("coin")
						_queue_shop_refresh()
			)
			if not cid.is_empty():
				var c := ItemDB.get_crop(cid)
				var info := Button.new()
				info.text = "图鉴"
				info.focus_mode = Control.FOCUS_NONE
				info.add_theme_font_size_override("font_size", 13)
				UIHelper.style_button(info, Color("#3d624c"), Color("#55845f"))
				info.pressed.connect(inspect_seed.bind(cid))
				var row := card2.get_child(0)
				row.add_child(info)
				row.move_child(info, 2)
				card2.tooltip_text = "%s · 每次 %s 个 · 无星单价 %d 金\n%s\n%s" % [CropRules.KINDS[c.growth], CropRules.yield_text(c), ItemDB.get_sell_price(c.produce_id), SoilRules.crop_requirements(c), c.tip]
			list.add_child(card2)

	var animals := Button.new()
	animals.text = "动物商队  [V]    购买家畜、伙伴与坐骑"
	UIHelper.style_button(animals,Color("#356549"),Color("#498360"))
	animals.pressed.connect(func(): GameManager.world_node.ranch.requested.emit("shop",""))
	_right_box.add_child(animals)
	var sell_lbl := Label.new()
	sell_lbl.text = "点击背包物品即时出售（置灰项为不可出售特殊物品）"
	_right_box.add_child(sell_lbl)

	var sell_grid := GridContainer.new()
	sell_grid.columns = 8
	sell_grid.add_theme_constant_override("h_separation", 4)
	sell_grid.add_theme_constant_override("v_separation", 4)
	_right_box.add_child(sell_grid)

	GameManager.ensure_inventory_size()
	var s_slot_px := 44 if GameManager.inventory.size() > 32 else 48
	for i in range(GameManager.inventory.size()):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(s_slot_px, s_slot_px)
		var slot = GameManager.inventory[i]
		UIHelper.populate_slot_visual(p, slot, "", false, true)
		var idx := i
		p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
				_sell_inventory_slot(idx, Input.is_key_pressed(KEY_SHIFT) or ev.button_index == MOUSE_BUTTON_RIGHT)
		)
		sell_grid.add_child(p)

func _sell_inventory_slot(idx: int, sell_all: bool) -> void:
	var slot = GameManager.inventory[idx]
	if slot == null:
		return
	var item_id := String(slot["id"])
	if not ItemDB.is_sellable(item_id):
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】属于工具/防具/建筑等特殊物品，不可出售！" % ItemDB.get_item_name(item_id), Color("#ef5350"))
		return
	var unit_price := ItemDB.slot_price(slot)
	var qty := int(slot["count"]) if sell_all else 1
	var earned := unit_price * qty
	slot["count"] -= qty
	if int(slot["count"]) <= 0:
		GameManager.inventory[idx] = null
	GameManager.add_gold(earned)
	SfxManager.play("coin")
	EventBus.inventory_changed.emit()
	EventBus.toast_requested.emit("售出 %s ×%d，获得 +%d 金币" % [ItemDB.get_item_name(item_id), qty, earned], Color("#ffd54f"))

func _make_shop_row(tex: Texture2D, title_t: String, desc_t: String, btn_t: String, enabled: bool, on_buy: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	var st := UIHelper.make_panel_style(Color(0.17, 0.15, 0.12, 0.92), Color(0.45, 0.36, 0.24), 6)
	st.set_content_margin_all(7)
	card.add_theme_stylebox_override("panel", st)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(icon)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)

	var nl := Label.new()
	nl.text = title_t
	nl.add_theme_font_size_override("font_size", 13)
	nl.add_theme_color_override("font_color", Color("#fff8e1"))
	vb.add_child(nl)

	var dl := Label.new()
	dl.text = desc_t
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.add_theme_font_size_override("font_size", 12)
	dl.add_theme_color_override("font_color", Color("#b0bec5"))
	vb.add_child(dl)

	var btn := Button.new()
	btn.text = btn_t
	btn.disabled = not enabled
	btn.custom_minimum_size.x = 82
	UIHelper.style_button(btn)
	btn.pressed.connect(on_buy)
	hb.add_child(btn)
	return card
