extends RefCounted
## 铁砧修补台的装备筛选与修补操作。
const View := preload("res://scenes/ui/facility_view.gd")
var view: View

func _init(layout: View) -> void:
	view = layout

func build() -> void:
	view.title.text = "铁砧修补台 — 修复残血与破损的工具、武器、鱼竿"
	view.subtitle.text = "耐久归零的工具不会消失，在这里用少量对应石材或金属锭即可一键修满耐久！"

	var l_lbl := Label.new()
	l_lbl.text = "我的背包（亮色为待修补的工具/武器）："
	l_lbl.add_theme_color_override("font_color", Color("#ffe082"))
	view.left.add_child(l_lbl)

	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 4)
	inv_grid.add_theme_constant_override("v_separation", 4)
	view.left.add_child(inv_grid)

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
	view.right.add_child(r_head)
	var r_lbl := Label.new()
	r_lbl.text = "待修补装备列表（共 %d 件）：" % repairable_indices.size()
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_lbl.add_theme_color_override("font_color", Color("#fff59d"))
	r_head.add_child(r_lbl)

	var fix_all_btn := Button.new()
	fix_all_btn.text = "全部一键修补"
	fix_all_btn.disabled = repairable_indices.is_empty()
	UIHelper.style_button(fix_all_btn, Color("#32674e"), Color("#4d8762"))
	fix_all_btn.pressed.connect(GameManager.loadout.repair_many.bind(repairable_indices))
	r_head.add_child(fix_all_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.right.add_child(scroll)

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
		var card := view.make_action_row(
			ArtDB.get_item_icon(iid),
			title_t,
			desc_t,
			"修满耐久" if can_fix else "材料不足",
			can_fix,
			func(): GameManager.repair_inventory_slot(ridx)
		)
		list.add_child(card)
