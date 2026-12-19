class_name IntroCards
extends Control
## 开局「漂流引子」四幕绘本像素图文卡：
## 1. 支持新建存档开场自动播放，以及标题界面/暂停菜单随时「重温序章」
## 2. 具备缓慢推镜（Ken Burns）、每幕独立前景微粒与紫汐闪光、打字机文案与柔光入岛转场
## 3. 点击画框/按空格或回车可瞬间补全本页文案并翻下一页，随时可按 Esc 跳过

signal finished()

const CARDS := [
	{
		"chapter": "序章 · 一",
		"title": "告别霓虹",
		"image": "res://assets/intro/card_1.png",
		"bg": Color("#141b29"),
		"accent": Color("#90caf9"),
		"fx": "harbor",
		"sfx": "intro_turn",
		"pan_from": Vector2(0.0, 0.0),
		"pan_to": Vector2(-18.0, -6.0),
		"text": "离开那座永远亮着灯的城市那天，\n你只想乘船去看看一片真正安静的海。"
	},
	{
		"chapter": "序章 · 二",
		"title": "紫汐之夜",
		"image": "res://assets/intro/card_2.png",
		"bg": Color("#170d26"),
		"accent": Color("#ce93d8"),
		"fx": "vortex",
		"sfx": "intro_storm",
		"pan_from": Vector2(10.0, 6.0),
		"pan_to": Vector2(-12.0, -8.0),
		"text": "第三夜，无风的海面骤然裂开一道暗紫色的漩涡。\n船体在星雾中解体，你紧抱一块浮木，坠入了海图之外的迷雾。"
	},
	{
		"chapter": "序章 · 三",
		"title": "翠汐初醒",
		"image": "res://assets/intro/card_3.png",
		"bg": Color("#242016"),
		"accent": Color("#ffe082"),
		"fx": "dawn",
		"sfx": "intro_chime",
		"pan_from": Vector2(-14.0, 4.0),
		"pan_to": Vector2(14.0, -6.0),
		"text": "再睁眼时，潮水温柔地退去。阳光、瀑布、野花与一座奇异的翠绿海岛就在眼前——\n草坪边，竟还立着一座挂满风铃的无人旧货摊。"
	},
	{
		"chapter": "序章 · 四",
		"title": "海平线之外",
		"image": "res://assets/intro/card_4.png",
		"bg": Color("#142530"),
		"accent": Color("#a5d6a7"),
		"fx": "horizon",
		"sfx": "intro_dawn",
		"pan_from": Vector2(0.0, 8.0),
		"pan_to": Vector2(0.0, -10.0),
		"text": "“先活过今晚，再想办法回家吧。”\n你拍去衣角沾着的海盐，望了一眼茫茫雾海，转身向岛心走去。"
	}
]

const ART_W := 768.0
const ART_H := 432.0
const CHARS_PER_SEC := 28.0
const CARD_FADE_SEC := 0.42

var _active: bool = false
var _closing: bool = false
var _replay_mode: bool = false
var _on_complete: Callable

var _index: int = 0
var _card_elapsed: float = 0.0
var _fade_in: float = 0.0
var _close_timer: float = 0.0
var _close_dur: float = 0.55
var _reveal_chars: float = 0.0
var _full_text: String = ""
var _textures: Array[Texture2D] = []
var _particles: Array = []

var _backdrop: ColorRect
var _target_bg: Color = Color("#141b29")
var _frame_panel: PanelContainer
var _chapter_label: Label
var _skip_btn: Button
var _art_clip: Control
var _art_rect: TextureRect
var _art_fx: Control
var _body_label: Label
var _prev_btn: Button
var _next_btn: Button
var _dots_canvas: Control
var _curtain: ColorRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_preload_textures()
	_build_ui()

func is_active() -> bool:
	return _active

func play(on_complete: Callable = Callable(), is_replay: bool = false) -> void:
	_on_complete = on_complete
	_replay_mode = is_replay
	_active = true
	_closing = false
	_close_timer = 0.0
	_index = 0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.color = Color(0.05, 0.06, 0.09, 0.0)
	_curtain.visible = false
	_frame_panel.modulate.a = 1.0
	_backdrop.color = CARDS[0]["bg"]
	_show_card(0, true)

func _preload_textures() -> void:
	_textures.clear()
	for card in CARDS:
		var path: String = card["image"]
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			var loaded = load(path)
			if loaded is Texture2D:
				tex = loaded
		if tex == null:
			var abs_path := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_path):
				var img := Image.load_from_file(abs_path)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		_textures.append(tex)

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color("#141b29")
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_frame_panel = PanelContainer.new()
	_frame_panel.custom_minimum_size = Vector2(820, 608)
	var frame_style := UIHelper.make_panel_style(Color(0.20, 0.13, 0.11, 0.96), Color("#e8b25d"), 8)
	frame_style.set_content_margin_all(18)
	_frame_panel.add_theme_stylebox_override("panel", frame_style)
	center.add_child(_frame_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_frame_panel.add_child(vbox)

	# 顶部栏：章节名 + 跳过按钮
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	_chapter_label = Label.new()
	_chapter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_label.add_theme_font_size_override("font_size", 17)
	_chapter_label.add_theme_color_override("font_color", Color("#ffe082"))
	header.add_child(_chapter_label)

	_skip_btn = Button.new()
	_skip_btn.text = "跳过序章 [Esc]"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.custom_minimum_size = Vector2(126, 30)
	UIHelper.style_button(_skip_btn, Color("#3a2b25"), Color("#543d33"))
	_skip_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		_begin_finish()
	)
	header.add_child(_skip_btn)

	# 16:9 像素绘本插画视口（带裁剪、缓慢推镜与前景粒子）
	var art_holder := CenterContainer.new()
	vbox.add_child(art_holder)

	_art_clip = Control.new()
	_art_clip.custom_minimum_size = Vector2(ART_W, ART_H)
	_art_clip.clip_contents = true
	_art_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	_art_clip.gui_input.connect(_on_card_clicked)
	art_holder.add_child(_art_clip)

	_art_rect = TextureRect.new()
	_art_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.size = Vector2(ART_W, ART_H)
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.add_child(_art_rect)

	_art_fx = Control.new()
	_art_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_fx.draw.connect(_draw_art_fx)
	_art_clip.add_child(_art_fx)

	# 底部手账文字区
	var text_box := PanelContainer.new()
	text_box.custom_minimum_size = Vector2(ART_W, 82)
	var text_style := UIHelper.make_panel_style(Color(0.13, 0.09, 0.08, 0.90), Color("#a87442"), 6)
	text_style.content_margin_left = 18
	text_style.content_margin_right = 18
	text_style.content_margin_top = 12
	text_style.content_margin_bottom = 12
	text_box.add_theme_stylebox_override("panel", text_style)
	text_box.gui_input.connect(_on_card_clicked)
	vbox.add_child(text_box)

	_body_label = Label.new()
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 16)
	_body_label.add_theme_color_override("font_color", Color("#fff4db"))
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_body_label)

	# 底部导航：上一页 / 4 页进度点 / 继续按钮
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	vbox.add_child(footer)

	_prev_btn = Button.new()
	_prev_btn.text = "← 上一页"
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.custom_minimum_size = Vector2(116, 36)
	UIHelper.style_button(_prev_btn, Color("#3a2b25"), Color("#543d33"))
	_prev_btn.pressed.connect(func():
		if _index > 0 and not _closing:
			SfxManager.play("ui_click")
			_show_card(_index - 1, false)
	)
	footer.add_child(_prev_btn)

	_dots_canvas = Control.new()
	_dots_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dots_canvas.custom_minimum_size = Vector2(140, 36)
	_dots_canvas.draw.connect(_draw_progress_dots)
	footer.add_child(_dots_canvas)

	_next_btn = Button.new()
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.custom_minimum_size = Vector2(210, 36)
	_next_btn.pressed.connect(_advance_or_reveal)
	footer.add_child(_next_btn)

	# 退出淡出幕布
	_curtain = ColorRect.new()
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.05, 0.06, 0.09, 0.0)
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)

func _show_card(idx: int, play_sfx: bool = true) -> void:
	_index = clampi(idx, 0, CARDS.size() - 1)
	var card: Dictionary = CARDS[_index]
	_card_elapsed = 0.0
	_fade_in = 0.0
	_target_bg = card["bg"]
	_full_text = String(card["text"])
	_reveal_chars = 0.0

	_chapter_label.text = "%s   ·   %s" % [String(card["chapter"]), String(card["title"])]
	_chapter_label.add_theme_color_override("font_color", card["accent"])
	_body_label.text = _full_text
	_body_label.visible_characters = 0

	if _index < _textures.size():
		_art_rect.texture = _textures[_index]
	_art_rect.modulate.a = 0.0
	_update_art_transform()

	_prev_btn.disabled = (_index == 0)
	_prev_btn.modulate.a = 0.45 if _index == 0 else 1.0
	_refresh_next_button()
	_seed_particles(String(card["fx"]))
	_dots_canvas.queue_redraw()
	_art_fx.queue_redraw()
	# 前两幕（都市与紫汐风暴）静默突出音效，第 3 幕登岛清晨再让春风轻音乐温柔渐入
	SfxManager.bgm_suppressed = (_index < 2)

	if play_sfx:
		SfxManager.play(String(card.get("sfx", "ui_click")), 0.03, -2.0)

func _refresh_next_button() -> void:
	var is_last := (_index >= CARDS.size() - 1)
	if is_last:
		_next_btn.text = ("返回画面 [空格]" if _replay_mode else "踏上翠汐初岛 [空格]")
		UIHelper.style_button(_next_btn, Color("#2f6848"), Color("#438961"))
	else:
		_next_btn.text = "下一页 [空格 / 点击] →"
		UIHelper.style_button(_next_btn, Color("#5c3a25"), Color("#7d4f32"))

func _seed_particles(fx_kind: String) -> void:
	_particles.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4200 + _index * 97
	var count := 22 if fx_kind == "vortex" else 16
	for _i in range(count):
		_particles.append({
			"x": rng.randf_range(0.0, ART_W),
			"y": rng.randf_range(0.0, ART_H),
			"vx": rng.randf_range(-12.0, 18.0),
			"vy": rng.randf_range(-18.0, -4.0) if fx_kind == "vortex" else rng.randf_range(-7.0, 6.0),
			"size": rng.randf_range(1.6, 3.8),
			"phase": rng.randf_range(0.0, TAU)
		})

func _on_card_clicked(ev: InputEvent) -> void:
	if not _active or _closing:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_advance_or_reveal()

func _input(event: InputEvent) -> void:
	if not _active:
		return
	if _closing:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT, KEY_D:
				_advance_or_reveal()
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A:
				if _index > 0:
					SfxManager.play("ui_click")
					_show_card(_index - 1, false)
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				SfxManager.play("ui_click")
				_begin_finish()
				get_viewport().set_input_as_handled()

func _advance_or_reveal() -> void:
	if not _active or _closing:
		return
	if _body_label.visible_characters >= 0 and _body_label.visible_characters < _full_text.length():
		_reveal_chars = float(_full_text.length())
		_body_label.visible_characters = -1
		SfxManager.play("ui_click", 0.04, -5.0)
		return
	if _index < CARDS.size() - 1:
		_show_card(_index + 1, true)
	else:
		SfxManager.play("ui_click")
		_begin_finish()

func _begin_finish() -> void:
	if _closing:
		return
	_closing = true
	_close_timer = 0.0
	_curtain.visible = true
	# 最后一幕正常看完用暖金晨光淡出，中途跳过用深色柔淡
	var warm_exit := (not _replay_mode and _index == CARDS.size() - 1)
	_curtain.color = Color(0.98, 0.94, 0.82, 0.0) if warm_exit else Color(0.05, 0.06, 0.09, 0.0)

func _process(delta: float) -> void:
	if not _active:
		return

	_backdrop.color = _backdrop.color.lerp(_target_bg, minf(1.0, delta * 3.8))

	if _closing:
		_close_timer += delta
		var t := clampf(_close_timer / _close_dur, 0.0, 1.0)
		_curtain.color.a = smoothstep(0.0, 1.0, t)
		_frame_panel.modulate.a = 1.0 - smoothstep(0.0, 0.85, t)
		if t >= 1.0:
			_active = false
			_closing = false
			visible = false
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			SfxManager.bgm_suppressed = false
			finished.emit()
			if _on_complete.is_valid():
				var cb := _on_complete
				_on_complete = Callable()
				cb.call()
		return

	_card_elapsed += delta
	_fade_in = minf(1.0, _fade_in + delta / CARD_FADE_SEC)
	_art_rect.modulate.a = smoothstep(0.0, 1.0, _fade_in)

	if _body_label.visible_characters >= 0:
		_reveal_chars += delta * CHARS_PER_SEC
		var vis := int(_reveal_chars)
		if vis >= _full_text.length():
			_body_label.visible_characters = -1
		else:
			_body_label.visible_characters = vis

	_update_art_transform()
	_tick_particles(delta)
	_art_fx.queue_redraw()

func _update_art_transform() -> void:
	var card: Dictionary = CARDS[_index]
	var progress := clampf(_card_elapsed / 12.0, 0.0, 1.0)
	var zoom := lerpf(1.04, 1.11, progress)
	var p0: Vector2 = card["pan_from"]
	var p1: Vector2 = card["pan_to"]
	var pan := p0.lerp(p1, progress)
	var scaled := Vector2(ART_W, ART_H) * zoom
	_art_rect.size = scaled
	_art_rect.position = (Vector2(ART_W, ART_H) - scaled) * 0.5 + pan

func _tick_particles(delta: float) -> void:
	var fx_kind: String = String(CARDS[_index]["fx"])
	for p in _particles:
		if fx_kind == "vortex":
			# 围绕画面中心轻微螺旋漂浮的紫汐星屑
			var dx: float = float(p["x"]) - ART_W * 0.48
			var dy: float = float(p["y"]) - ART_H * 0.52
			var ang := atan2(dy, dx) + delta * 0.25
			var dist := maxf(18.0, Vector2(dx, dy).length() - delta * 6.0)
			p["x"] = ART_W * 0.48 + cos(ang) * dist
			p["y"] = ART_H * 0.52 + sin(ang) * dist
			if dist <= 22.0:
				p["x"] = fmod(float(p["x"]) + ART_W * 0.37, ART_W)
				p["y"] = fmod(float(p["y"]) + ART_H * 0.41, ART_H)
		else:
			p["x"] = wrapf(float(p["x"]) + float(p["vx"]) * delta, -8.0, ART_W + 8.0)
			p["y"] = wrapf(float(p["y"]) + float(p["vy"]) * delta, -8.0, ART_H + 8.0)

func _draw_art_fx() -> void:
	var fx_kind: String = String(CARDS[_index]["fx"])
	for p in _particles:
		var pulse := 0.45 + 0.55 * sin(_card_elapsed * 2.4 + float(p["phase"]))
		var pos := Vector2(float(p["x"]), float(p["y"]))
		var sz := float(p["size"])
		var col := Color(1.0, 0.96, 0.85, 0.35 * pulse)
		match fx_kind:
			"harbor":
				col = Color(0.72, 0.86, 1.0, 0.28 * pulse)
			"vortex":
				col = Color(0.84, 0.58, 1.0, 0.58 * pulse)
			"dawn":
				col = Color(1.0, 0.92, 0.62, 0.42 * pulse)
			"horizon":
				col = Color(1.0, 0.98, 0.88, 0.36 * pulse)
		_art_fx.draw_circle(pos, sz, col)

	# 第 2 幕紫汐漩涡：开场短暂温柔闪光，营造奇幻雷电氛围
	if fx_kind == "vortex":
		var flash := 0.0
		if _card_elapsed > 0.38 and _card_elapsed < 0.72:
			flash = sin((_card_elapsed - 0.38) / 0.34 * PI) * 0.24
		elif _card_elapsed > 3.6 and _card_elapsed < 3.92:
			flash = sin((_card_elapsed - 3.6) / 0.32 * PI) * 0.14
		if flash > 0.005:
			_art_fx.draw_rect(Rect2(Vector2.ZERO, Vector2(ART_W, ART_H)), Color(0.82, 0.56, 1.0, flash))

	# 第 4 幕远空几只缓慢滑翔的白色小海鸥剪影
	if fx_kind == "horizon":
		for b in range(3):
			var bx := wrapf(120.0 + float(b) * 195.0 + _card_elapsed * (16.0 + float(b) * 3.0), -24.0, ART_W + 24.0)
			var by := 68.0 + float(b) * 18.0 + sin(_card_elapsed * 1.8 + float(b)) * 4.0
			var wing := 3.5 + sin(_card_elapsed * 5.2 + float(b) * 1.7) * 2.2
			var bcol := Color(1.0, 0.99, 0.94, 0.75)
			_art_fx.draw_line(Vector2(bx - 6.0, by - wing), Vector2(bx, by), bcol, 1.6)
			_art_fx.draw_line(Vector2(bx, by), Vector2(bx + 6.0, by - wing), bcol, 1.6)

	# 画框细金内描边
	_art_fx.draw_rect(Rect2(Vector2(1.0, 1.0), Vector2(ART_W - 2.0, ART_H - 2.0)), Color(0.95, 0.78, 0.45, 0.55), false, 2.0)

func _draw_progress_dots() -> void:
	var sz := _dots_canvas.size
	var count := CARDS.size()
	var gap := 24.0
	var total_w := float(count - 1) * gap
	var start_x := (sz.x - total_w) * 0.5
	var cy := sz.y * 0.5
	for i in range(count):
		var cx := start_x + float(i) * gap
		if i == _index:
			_dots_canvas.draw_rect(Rect2(Vector2(cx - 10.0, cy - 4.0), Vector2(20.0, 8.0)), Color("#ffe082"))
		elif i < _index:
			_dots_canvas.draw_circle(Vector2(cx, cy), 4.5, Color("#c89852"))
		else:
			_dots_canvas.draw_circle(Vector2(cx, cy), 4.0, Color("#5e473c"))
