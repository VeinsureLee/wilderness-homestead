class_name UIHelper
extends RefCounted
## 统一木质/羊皮纸生存种田风 UI 样式与物品格构建工具

static func make_panel_style(bg: Color = Color("#44262bf2"), border: Color = Color("#eca554"), radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(mini(radius, 4))
	sb.anti_aliasing = false
	sb.shadow_color = Color("#34192899")
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 2)
	sb.set_content_margin_all(10)
	return sb

static func make_slot_style(selected: bool = false, disabled_look: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if disabled_look:
		sb.bg_color = Color(0.11, 0.10, 0.10, 0.70)
		sb.border_color = Color(0.30, 0.26, 0.24, 0.8)
	elif selected:
		sb.bg_color = Color("#ad5929")
		sb.border_color = Color(1.0, 0.82, 0.28, 1.0)
	else:
		sb.bg_color = Color("#63372bf5")
		sb.border_color = Color("#ce8143")
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(3)
	return sb

static func style_button(btn: Button, bg: Color = Color("#894328"), hover: Color = Color("#aa582e")) -> void:
	var normal := make_panel_style(bg, Color(0.62, 0.48, 0.30, 1.0), 5)
	normal.set_content_margin_all(6)
	var hov := make_panel_style(hover, Color(0.95, 0.78, 0.40, 1.0), 5)
	hov.set_content_margin_all(6)
	var dis := make_panel_style(Color(0.16, 0.15, 0.14, 0.7), Color(0.32, 0.30, 0.28, 0.7), 5)
	dis.set_content_margin_all(6)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("disabled", dis)

static func format_item_tooltip(slot_data: Variant) -> String:
	if slot_data == null or typeof(slot_data) != TYPE_DICTIONARY:
		return ""
	var item_id := String(slot_data.get("id", ""))
	var def := ItemDB.get_item(item_id)
	if def.is_empty():
		return item_id
	var lines: Array[String] = []
	lines.append("【%s】 ×%d" % [def.get("name", item_id), int(slot_data.get("count", 1))])
	if def.has("harvest") or def.has("animal_product"):
		var quality := clampi(int(slot_data.get("quality", 0)),0,3)
		lines.append("品质 %s · 售价 %d%%" % [SoilRules.quality_name(quality),SoilRules.PRICES[quality]])
	lines.append(String(def.get("desc", "")))
	if slot_data.has("age"):
		var age_v := float(slot_data.age)
		var tier: String = ["新鲜", "尚可", "临期"][GameManager.fresh_band(age_v)]
		lines.append("保鲜状态：%s · 约剩 %.1f 天（同档自动合并堆叠）" % [tier, maxf(0.0, 12.0 - age_v)])
	if slot_data.has("durability"):
		var cur_d := int(slot_data["durability"])
		var max_d := int(def.get("durability", 45))
		if cur_d <= 0:
			lines.append("耐久度：0 / %d（已破损！可在【铁砧修补台】修补恢复）" % max_d)
		else:
			lines.append("耐久度：%d / %d" % [cur_d, max_d])
	if slot_data.has("water"):
		lines.append("剩余水量：%d / %d" % [int(slot_data["water"]), int(def.get("max_water", 12))])
	if slot_data.has("burn_left"):
		lines.append("剩余燃烧：%.0f 秒" % float(slot_data["burn_left"]))
	if ItemDB.is_sellable(item_id):
		lines.append("单价：%d 金币（可出售）" % ItemDB.slot_price(slot_data))
	else:
		lines.append("特殊物品：不可出售")
	return "\n".join(lines)

static func populate_slot_visual(container: PanelContainer, slot_data: Variant, key_badge: String = "", selected: bool = false, dim_unsellable: bool = false) -> void:
	# 物品字典经常原地改数量与耐久。缓存快照，避免每次重建未变化的图标和文字。
	var state := [slot_data, key_badge, selected, dim_unsellable, container.custom_minimum_size]
	if container.has_meta("slot_visual") and container.get_meta("slot_visual") == state:
		return
	container.set_meta("slot_visual", state.duplicate(true))
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()

	var unsellable := false
	if dim_unsellable and slot_data != null:
		unsellable = not ItemDB.is_sellable(String(slot_data["id"]))

	container.add_theme_stylebox_override("panel", make_slot_style(selected, unsellable))
	container.tooltip_text = format_item_tooltip(slot_data)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(root)

	if not key_badge.is_empty():
		var kl := Label.new()
		kl.text = key_badge
		kl.position = Vector2(3, 1)
		kl.add_theme_font_size_override("font_size", 10)
		kl.add_theme_color_override("font_color", Color(0.85, 0.78, 0.62, 0.85))
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(kl)

	if slot_data == null:
		return

	var item_id := String(slot_data["id"])
	var def := ItemDB.get_item(item_id)
	var broken: bool = slot_data.has("durability") and int(slot_data["durability"]) <= 0
	var box_w := maxf(40.0, container.custom_minimum_size.x)
	var box_h := maxf(40.0, container.custom_minimum_size.y)
	var icon_sz := clampf(box_w - 16.0, 24.0, 32.0)
	var icon := TextureRect.new()
	icon.texture = ArtDB.get_item_icon(item_id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2((box_w - icon_sz) * 0.5, (box_h - icon_sz) * 0.5 - 2.0)
	icon.size = Vector2(icon_sz, icon_sz)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if broken:
		icon.modulate = Color(0.95, 0.38, 0.38, 0.72)
	elif unsellable:
		icon.modulate = Color(0.55, 0.55, 0.55, 0.75)
	root.add_child(icon)
	if broken:
		var bl := Label.new()
		bl.text = "损"
		bl.position = Vector2(box_w - 17.0, 1.0)
		bl.add_theme_font_size_override("font_size", 11)
		bl.add_theme_color_override("font_color", Color("#ff5252"))
		bl.add_theme_color_override("font_outline_color", Color.BLACK)
		bl.add_theme_constant_override("outline_size", 3)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bl)

	var quality := int(slot_data.get("quality", 0))
	if quality > 0:
		var stars := Label.new()
		stars.text = SoilRules.quality_name(quality)
		stars.add_theme_font_size_override("font_size", 11)
		stars.add_theme_color_override("font_color", Color("#ffdc58"))
		stars.add_theme_color_override("font_outline_color", Color("#542432"))
		stars.add_theme_constant_override("outline_size", 3)
		stars.position = Vector2(13,-1)
		stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(stars)
	var cnt := int(slot_data.get("count", 1))
	if cnt > 1:
		var cl := Label.new()
		cl.text = str(cnt)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cl.position = Vector2(2, box_h - 19.0)
		cl.size = Vector2(box_w - 6.0, 16)
		cl.add_theme_font_size_override("font_size", 11 if box_w < 46.0 else 12)
		cl.add_theme_color_override("font_color", Color.WHITE)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(cl)

	# 耐久 / 水量 / 火把进度条
	var ratio := -1.0
	var bar_col := Color("#66bb6a")
	if slot_data.has("durability") and def.has("durability"):
		ratio = float(slot_data["durability"]) / float(max(1, int(def["durability"])))
		bar_col = Color("#66bb6a") if ratio > 0.35 else Color("#ef5350")
	elif slot_data.has("water") and def.has("max_water"):
		ratio = float(slot_data["water"]) / float(max(1, int(def["max_water"])))
		bar_col = Color("#4fc3f7")
	elif slot_data.has("burn_left") and def.has("burn_duration"):
		ratio = float(slot_data["burn_left"]) / float(max(1.0, float(def["burn_duration"])))
		bar_col = Color("#ffb74d")
	elif slot_data.has("age"):
		var age_v := float(slot_data["age"])
		ratio = clampf((12.0 - age_v) / 12.0, 0.0, 1.0)
		bar_col = [Color("#66bb6a"), Color("#ffd54f"), Color("#ef5350")][GameManager.fresh_band(age_v)]

	if ratio >= 0.0:
		var bar_w := box_w - 10.0
		var bg_bar := ColorRect.new()
		bg_bar.color = Color(0, 0, 0, 0.65)
		bg_bar.position = Vector2(5, box_h - 7.0)
		bg_bar.size = Vector2(bar_w, 4)
		bg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bg_bar)

		var fg_bar := ColorRect.new()
		fg_bar.color = bar_col
		fg_bar.position = Vector2(5, box_h - 7.0)
		fg_bar.size = Vector2(bar_w * clampf(ratio, 0.0, 1.0), 4)
		fg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(fg_bar)
