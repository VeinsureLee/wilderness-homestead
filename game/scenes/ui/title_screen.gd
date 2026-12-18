class_name TitleScreen
extends Control
## 标题与存档选择主菜单：支持自定义或随机世界种子、选择存档槽位新建世界、读取/删除已有存档

signal start_new_game_requested(seed_val: int, save_slot: int)
signal load_game_requested(save_slot: int)

var _seed_input: LineEdit
var _slot_select: OptionButton
var _slots_box: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = ArtDB.meadow_background
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 540)
	card.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color("#512c2afb"), Color("#ffbf62"), 5))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "荒 野 小 农 庄"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "春种秋收  ·  林间探险  ·  灯火归家"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("#a5d6a7"))
	vbox.add_child(sub)

	# 新建世界区块
	var new_panel := PanelContainer.new()
	new_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color("#703927"), Color("#d7803b"), 6))
	vbox.add_child(new_panel)

	var new_vbox := VBoxContainer.new()
	new_vbox.add_theme_constant_override("separation", 8)
	new_panel.add_child(new_vbox)

	var nl := Label.new()
	nl.text = "开启新世界"
	nl.add_theme_font_size_override("font_size", 15)
	nl.add_theme_color_override("font_color", Color("#fff59d"))
	new_vbox.add_child(nl)

	var form_row := HBoxContainer.new()
	form_row.add_theme_constant_override("separation", 10)
	new_vbox.add_child(form_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "地图种子："
	form_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.placeholder_text = "留空则随机生成新种子"
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_row.add_child(_seed_input)

	_slot_select = OptionButton.new()
	_slot_select.add_item("绑定 存档槽 1", 1)
	_slot_select.add_item("绑定 存档槽 2", 2)
	_slot_select.add_item("绑定 存档槽 3", 3)
	form_row.add_child(_slot_select)

	var start_btn := Button.new()
	start_btn.text = "开始新游戏"
	start_btn.custom_minimum_size.x = 120
	UIHelper.style_button(start_btn, Color(0.22, 0.42, 0.24), Color(0.28, 0.54, 0.30))
	start_btn.pressed.connect(_on_start_new_pressed)
	form_row.add_child(start_btn)

	# 已有存档列表
	var load_title := Label.new()
	load_title.text = "读取本地存档"
	load_title.add_theme_font_size_override("font_size", 15)
	load_title.add_theme_color_override("font_color", Color("#fff59d"))
	vbox.add_child(load_title)

	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_slots_box)

	# 开局指南
	var guide := Label.new()
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.add_theme_font_size_override("font_size", 12)
	guide.add_theme_color_override("font_color", Color("#b0bec5"))
	guide.text = "新手提示：开局先捡取身旁的【散落树枝】与【碎石】，按 Tab 手搓【石斧】【石锄】与【篝火】；家园西侧有淡水池塘可装水种田，东侧有自助货摊可买卖物资；夜晚来临前记得点亮篝火或手举火把！"
	vbox.add_child(guide)

	var quit_desktop := Button.new()
	quit_desktop.text = "退出游戏"
	UIHelper.style_button(quit_desktop)
	quit_desktop.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_desktop)

	refresh_slots()

func refresh_slots() -> void:
	if _slots_box == null:
		return
	for c in _slots_box.get_children():
		c.queue_free()

	for s in range(1, SaveManager.MAX_SLOTS + 1):
		var sum := SaveManager.get_slot_summary(s)
		var row_p := PanelContainer.new()
		var st := UIHelper.make_panel_style(Color("#40252a"), Color("#985338"), 6)
		st.set_content_margin_all(8)
		row_p.add_theme_stylebox_override("panel", st)
		_slots_box.add_child(row_p)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row_p.add_child(hb)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		var exists := bool(sum.get("exists", false))
		if exists:
			lbl.text = "存档槽 %d  |  第 %d 天  |  金币：%d  |  种子：%d  (%s)" % [
				s, int(sum["day"]), int(sum["gold"]), int(sum["seed"]), String(sum["saved_at"])
			]
			lbl.add_theme_color_override("font_color", Color("#e8f5e9"))
		else:
			lbl.text = "存档槽 %d  |  （空槽位）" % s
			lbl.add_theme_color_override("font_color", Color("#d9b788"))
		hb.add_child(lbl)

		var slot_idx := s
		var load_btn := Button.new()
		load_btn.text = "继续游玩"
		load_btn.disabled = not exists
		UIHelper.style_button(load_btn)
		load_btn.pressed.connect(func():
			SfxManager.play("ui_click")
			load_game_requested.emit(slot_idx)
		)
		hb.add_child(load_btn)

		var del_btn := Button.new()
		del_btn.text = "删除"
		del_btn.disabled = not exists
		UIHelper.style_button(del_btn, Color(0.35, 0.18, 0.18), Color(0.48, 0.24, 0.24))
		del_btn.pressed.connect(func():
			SaveManager.delete_save(slot_idx)
			SfxManager.play("ui_click")
			refresh_slots()
		)
		hb.add_child(del_btn)

func _on_start_new_pressed() -> void:
	SfxManager.play("ui_click")
	var raw_txt := _seed_input.text.strip_edges()
	var chosen_seed := 0
	if raw_txt.is_empty():
		randomize()
		chosen_seed = randi_range(100000, 999999)
	elif raw_txt.is_valid_int():
		chosen_seed = int(raw_txt)
	else:
		chosen_seed = absi(hash(raw_txt)) % 1000000
	var chosen_slot := _slot_select.get_selected_id()
	start_new_game_requested.emit(chosen_seed, chosen_slot)
