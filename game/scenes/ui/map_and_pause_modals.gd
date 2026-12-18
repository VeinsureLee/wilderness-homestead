class_name MapAndPauseModals
extends Control
## 世界探索大地图（M 键：支持左键插旗/切换标点类型、右键删除标点）与 暂停存读档菜单（Esc 键）

signal request_return_to_title()
signal request_load_slot(slot: int)

var mode: String = "none" # "none" | "map" | "pause"
var _panel_holder: CenterContainer
var _just_saved_slot: int = -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.58)
	add_child(dimmer)

	_panel_holder = CenterContainer.new()
	_panel_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_holder)

	EventBus.map_markers_changed.connect(func():
		if visible and mode == "map":
			_rebuild()
	)

func open_map() -> void:
	mode = "map"
	visible = true
	GameManager.ui_modal_open = true
	_rebuild()

func open_pause() -> void:
	mode = "pause"
	_just_saved_slot = -1
	visible = true
	GameManager.ui_modal_open = true
	TimeManager.paused = true
	_rebuild()

func close_modal() -> void:
	if not visible:
		return
	visible = false
	if mode == "pause" and GameManager.in_game:
		TimeManager.paused = false
	mode = "none"
	GameManager.ui_modal_open = false

func _rebuild() -> void:
	for c in _panel_holder.get_children():
		c.queue_free()
	if mode == "map":
		_build_map_panel()
	elif mode == "pause":
		_build_pause_panel()

func _build_map_panel() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 500)
	panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	_panel_holder.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var title := Label.new()
	title.text = "世界探索大地图 (种子：%d) — 左键点击地图插旗/切换类别，右键删除旗帜" % GameManager.world_seed
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [M/Esc]"
	UIHelper.style_button(close_btn)
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	top.add_child(close_btn)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(hbox)

	var map_canvas := Control.new()
	map_canvas.custom_minimum_size = Vector2(384, 384)
	map_canvas.draw.connect(func(): _draw_full_map(map_canvas))
	map_canvas.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			var tx := clampi(int(ev.position.x / 2.0), 0, WorldGenerator.WORLD_TILES_X - 1)
			var ty := clampi(int(ev.position.y / 2.0), 0, WorldGenerator.WORLD_TILES_Y - 1)
			if ev.button_index == MOUSE_BUTTON_LEFT:
				GameManager.add_or_cycle_map_marker(tx, ty)
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				GameManager.remove_map_marker_near(tx, ty)
	)
	hbox.add_child(map_canvas)

	var legend := VBoxContainer.new()
	legend.add_theme_constant_override("separation", 7)
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(legend)

	var lg_title := Label.new()
	lg_title.text = "图例与自定义标点 (%d/24)" % GameManager.map_markers.size()
	lg_title.add_theme_font_size_override("font_size", 14)
	lg_title.add_theme_color_override("font_color", Color("#fff59d"))
	legend.add_child(lg_title)

	var items := [
		[Color("#6dbf4b"), "平地家园（中心安全区）"],
		[Color("#a8c94a"), "开阔草原（野兔/麦草/遗迹）"],
		[Color("#2f7a43"), "密林区（蘑菇/史莱姆/遗迹）"],
		[Color("#7c7f87"), "采石矿区（铁矿/野猪/遗迹）"],
		[Color("#2868a8"), "水域 / 海洋边界"],
		[Color("#ff5252"), "● 你的当前位置"],
		[Color("#4dd0e1"), "● 营地 / 帐篷复活点"],
		[Color("#ffd54f"), "● 家园自助货摊"],
		[Color("#ce93d8"), "⚑ 自定义插旗标点（点击地图添加）"]
	]
	for entry in items:
		var row := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(15, 15)
		swatch.color = entry[0]
		row.add_child(swatch)
		var l := Label.new()
		l.text = " " + String(entry[1])
		l.add_theme_font_size_override("font_size", 12)
		row.add_child(l)
		legend.add_child(row)

	var clear_m_btn := Button.new()
	clear_m_btn.text = "清空所有自定义标点"
	clear_m_btn.disabled = GameManager.map_markers.is_empty()
	UIHelper.style_button(clear_m_btn)
	clear_m_btn.pressed.connect(func():
		GameManager.map_markers.clear()
		SfxManager.play("ui_click")
		EventBus.map_markers_changed.emit()
	)
	legend.add_child(clear_m_btn)

	var explored_cnt := 0
	if GameManager.world_node != null:
		explored_cnt = GameManager.world_node.explored_chunks.size()
	var total_chunks := WorldGenerator.WORLD_CHUNKS_X * WorldGenerator.WORLD_CHUNKS_Y
	var prog_lbl := Label.new()
	prog_lbl.text = "当前季节：%s 第 %d/%d 天\n已探索区块：%d / %d (%.0f%%)" % [
		TimeManager.get_season_cn(),
		TimeManager.get_season_day(),
		TimeManager.DAYS_PER_SEASON,
		explored_cnt,
		total_chunks,
		float(explored_cnt) * 100.0 / float(total_chunks)
	]
	prog_lbl.add_theme_font_size_override("font_size", 12)
	prog_lbl.add_theme_color_override("font_color", Color("#80cbc4"))
	legend.add_child(prog_lbl)

func _draw_full_map(canvas: Control) -> void:
	var scale_px := 2.0
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(384, 384)), Color(0.08, 0.09, 0.11))
	var world = GameManager.world_node
	if world == null:
		return

	for cy in range(WorldGenerator.WORLD_CHUNKS_Y):
		for cx in range(WorldGenerator.WORLD_CHUNKS_X):
			var ckey := "%d,%d" % [cx, cy]
			if not world.explored_chunks.has(ckey):
				continue
			var cdata: Dictionary = world._ensure_chunk(cx, cy)
			if cdata.is_empty():
				continue
			var tiles: PackedStringArray = cdata["tiles"]
			var biomes: PackedStringArray = cdata["biomes"]
			for ly in range(WorldGenerator.CHUNK_SIZE):
				for lx in range(WorldGenerator.CHUNK_SIZE):
					var idx := ly * WorldGenerator.CHUNK_SIZE + lx
					var t := tiles[idx]
					var col := Color("#2868a8")
					if t != "water":
						var bid := biomes[idx]
						col = Color(String(ItemDB.get_biome(bid).get("map_color", "#6dbf4b")))
						if t in ["tilled_dry", "tilled_wet"]:
							col = Color("#8d5a2b")
						elif t == "bridge":
							col = Color("#ffd680")
						elif t == "cliff":
							col = Color("#805241")
						elif t == "waterfall":
							col = Color("#96e8f8")
						elif t == "wood_floor":
							col = Color("#d7a167")
					var px := (cx * WorldGenerator.CHUNK_SIZE + lx) * scale_px
					var py := (cy * WorldGenerator.CHUNK_SIZE + ly) * scale_px
					canvas.draw_rect(Rect2(Vector2(px, py), Vector2(scale_px, scale_px)), col)

	# 绘制玩家自定义旗帜标点
	var font := ThemeDB.fallback_font
	for m in GameManager.map_markers:
		var mp := Vector2(float(m["tx"]) * scale_px, float(m["ty"]) * scale_px)
		var mcol := Color(String(m.get("color", "#ffb74d")))
		canvas.draw_line(mp, mp + Vector2(0, -11), Color.WHITE, 1.5)
		canvas.draw_polygon(
			PackedVector2Array([mp + Vector2(0, -11), mp + Vector2(8, -8), mp + Vector2(0, -5)]),
			PackedColorArray([mcol, mcol, mcol])
		)
		canvas.draw_string(font, mp + Vector2(-18, 9), String(m.get("label", "")), HORIZONTAL_ALIGNMENT_CENTER, 36, 9, mcol)

	var total_px := Vector2(WorldGenerator.WORLD_TILES_X * WorldGenerator.TILE_SIZE, WorldGenerator.WORLD_TILES_Y * WorldGenerator.TILE_SIZE)
	var shop_tile := WorldGenerator.get_center_tile() + Vector2i(7, -3)
	canvas.draw_circle(Vector2(shop_tile) * scale_px, 4.5, Color("#ffd54f"))

	if GameManager.player_node != null:
		var h_uv: Vector2 = GameManager.player_node.respawn_position / total_px
		var p_uv: Vector2 = GameManager.player_node.global_position / total_px
		canvas.draw_circle(h_uv * 384.0, 4.8, Color("#4dd0e1"))
		canvas.draw_circle(p_uv * 384.0, 5.2, Color.WHITE)
		canvas.draw_circle(p_uv * 384.0, 3.4, Color("#ff5252"))

	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(384, 384)), Color(0.58, 0.45, 0.28), false, 2.0)

func _build_pause_panel() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 480)
	panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	_panel_holder.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "游戏已暂停 — %s 第 %d/%d 天" % [TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.DAYS_PER_SEASON]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	vbox.add_child(title)

	var resume_btn := Button.new()
	resume_btn.text = "继续游戏 [Esc]"
	UIHelper.style_button(resume_btn)
	resume_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	vbox.add_child(resume_btn)

	var slot_header := Label.new()
	slot_header.text = "本地存档槽位（睡觉/次日清晨也会自动保存）："
	slot_header.add_theme_font_size_override("font_size", 13)
	slot_header.add_theme_color_override("font_color", Color("#b0bec5"))
	vbox.add_child(slot_header)

	for s in range(1, SaveManager.MAX_SLOTS + 1):
		var sum := SaveManager.get_slot_summary(s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vbox.add_child(row)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 12)
		if bool(sum.get("exists", false)):
			var cur_tag := " (当前)" if s == GameManager.active_save_slot else ""
			info.text = "槽位 %d%s：第 %d 天 | %d 金 | %s" % [s, cur_tag, int(sum["day"]), int(sum["gold"]), String(sum["saved_at"])]
		else:
			info.text = "槽位 %d：空存档槽" % s
		row.add_child(info)

		var slot_idx := s
		var saved_here := (_just_saved_slot == slot_idx)
		var save_b := Button.new()
		save_b.text = "✓ 已保存" if saved_here else "保存至此"
		if saved_here:
			UIHelper.style_button(save_b, Color("#2e6b48"), Color("#3e885d"))
		else:
			UIHelper.style_button(save_b)
		save_b.pressed.connect(func():
			if SaveManager.save_game(slot_idx, false):
				_just_saved_slot = slot_idx
			SfxManager.play("craft")
			_rebuild()
		)
		row.add_child(save_b)

		var load_b := Button.new()
		load_b.text = "读取"
		load_b.disabled = not bool(sum.get("exists", false))
		UIHelper.style_button(load_b)
		load_b.pressed.connect(func():
			SfxManager.play("ui_click")
			close_modal()
			request_load_slot.emit(slot_idx)
		)
		row.add_child(load_b)

	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 6)
	vbox.add_child(opt_row)

	var mute_btn := Button.new()
	mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mute_btn.text = "音效/环境音：静音" if SfxManager.muted else "音效/环境音：开启"
	UIHelper.style_button(mute_btn)
	mute_btn.pressed.connect(func():
		SfxManager.muted = not SfxManager.muted
		_rebuild()
	)
	opt_row.add_child(mute_btn)

	var spd_btn := Button.new()
	spd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spd_btn.text = "时间倍率：%.0fx [F6]" % TimeManager.speed_multiplier
	UIHelper.style_button(spd_btn)
	spd_btn.pressed.connect(func():
		if TimeManager.speed_multiplier < 2.0:
			TimeManager.speed_multiplier = 5.0
		elif TimeManager.speed_multiplier < 10.0:
			TimeManager.speed_multiplier = 15.0
		else:
			TimeManager.speed_multiplier = 1.0
		_rebuild()
	)
	opt_row.add_child(spd_btn)

	var next_day_btn := Button.new()
	next_day_btn.text = "跳至次日 [F7]"
	UIHelper.style_button(next_day_btn)
	next_day_btn.pressed.connect(func():
		TimeManager.advance_to_next_morning(false)
		_rebuild()
	)
	opt_row.add_child(next_day_btn)

	var help_lbl := Label.new()
	help_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_lbl.add_theme_font_size_override("font_size", 11)
	help_lbl.add_theme_color_override("font_color", Color("#90a4ae"))
	help_lbl.text = "WASD 移动 | Shift 疾跑 | 空格 闪避 | 左键 农耕/施肥/攻击 | 右键或 E 交互/采摘 | Tab 制作 | M 地图 | G 图鉴 | K 食谱"
	vbox.add_child(help_lbl)

	var quit_btn := Button.new()
	quit_btn.text = "保存当前进度并返回标题界面"
	UIHelper.style_button(quit_btn, Color(0.36, 0.18, 0.16), Color(0.48, 0.24, 0.20))
	quit_btn.pressed.connect(func():
		SaveManager.auto_save()
		SfxManager.play("ui_click")
		close_modal()
		request_return_to_title.emit()
	)
	vbox.add_child(quit_btn)
