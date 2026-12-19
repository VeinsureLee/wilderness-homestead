extends Control
## 全局转场与入睡结算覆盖层：
## 1. 睡觉前确认弹窗（防止傍晚误触，支持 E / Enter 快速确认，Esc 取消）
## 2. 夜晚渐暗幕布 + 次日清晨日期/天气/出货收入/自动存档确认卡片
## 3. 推门进出温馨农舍、力竭倒下回营地与通宵拂晓的平滑黑场过渡

var _curtain: ColorRect
var _card_center: CenterContainer
var _sleep_dialog: PanelContainer
var _sleep_title: Label
var _sleep_body: Label

var _summary_box: VBoxContainer
var _sum_headline: Label
var _sum_detail: Label
var _sum_save: Label

var _dialog_open: bool = false
var _dialog_age: float = 0.0
var _pending_bed: bool = false

var _mode: String = "" # "" | "sleep" | "door" | "flash"
var _timer: float = 0.0
var _total: float = 0.0
var _mid_time: float = 0.0
var _switched: bool = false
var _mid_action: Callable

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()
	EventBus.sleep_prompt_requested.connect(_open_sleep_prompt)
	EventBus.transition_requested.connect(_on_transition_requested)

func is_active() -> bool:
	return _dialog_open or not _mode.is_empty()

func cancel_dialog() -> void:
	if _dialog_open:
		_dialog_open = false
		_sleep_dialog.visible = false
		if _mode.is_empty():
			visible = false
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			GameManager.ui_modal_open = false

func _build_ui() -> void:
	_curtain = ColorRect.new()
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.04, 0.05, 0.09, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)

	_card_center = CenterContainer.new()
	_card_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card_center)

	# 1. 夜晚结算文字组
	_summary_box = VBoxContainer.new()
	_summary_box.add_theme_constant_override("separation", 10)
	_summary_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_box.visible = false
	_card_center.add_child(_summary_box)

	_sum_headline = Label.new()
	_sum_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sum_headline.add_theme_font_size_override("font_size", 22)
	_sum_headline.add_theme_color_override("font_color", Color("#ffe082"))
	_summary_box.add_child(_sum_headline)

	_sum_detail = Label.new()
	_sum_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sum_detail.add_theme_font_size_override("font_size", 15)
	_sum_detail.add_theme_color_override("font_color", Color("#fff8e1"))
	_summary_box.add_child(_sum_detail)

	_sum_save = Label.new()
	_sum_save.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sum_save.add_theme_font_size_override("font_size", 14)
	_summary_box.add_child(_sum_save)

	# 2. 入睡确认卡片
	_sleep_dialog = PanelContainer.new()
	_sleep_dialog.custom_minimum_size = Vector2(440, 210)
	_sleep_dialog.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color(0.16, 0.12, 0.14, 0.96), Color("#eca554"), 8))
	_sleep_dialog.visible = false
	_card_center.add_child(_sleep_dialog)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 12)
	_sleep_dialog.add_child(dv)

	_sleep_title = Label.new()
	_sleep_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_title.add_theme_font_size_override("font_size", 18)
	_sleep_title.add_theme_color_override("font_color", Color("#ffe082"))
	dv.add_child(_sleep_title)

	_sleep_body = Label.new()
	_sleep_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sleep_body.add_theme_font_size_override("font_size", 14)
	_sleep_body.add_theme_color_override("font_color", Color("#fff0d1"))
	dv.add_child(_sleep_body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	dv.add_child(btn_row)

	var ok_btn := Button.new()
	ok_btn.text = "入睡并保存 [E / Enter]"
	ok_btn.custom_minimum_size = Vector2(186, 38)
	UIHelper.style_button(ok_btn, Color("#32674e"), Color("#4d8762"))
	ok_btn.pressed.connect(_confirm_sleep)
	btn_row.add_child(ok_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "再忙一会儿 [Esc]"
	cancel_btn.custom_minimum_size = Vector2(150, 38)
	UIHelper.style_button(cancel_btn)
	cancel_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		cancel_dialog()
	)
	btn_row.add_child(cancel_btn)

func _open_sleep_prompt(is_indoor_bed: bool) -> void:
	if is_active() or not GameManager.in_game:
		return
	EventBus.close_all_modals_requested.emit()
	_pending_bed = is_indoor_bed
	_dialog_open = true
	_dialog_age = 0.0
	var pending_gold := 0
	for s in GameManager.shipping_bin:
		if s != null:
			pending_gold += ItemDB.slot_price(s) * int(s["count"])
	var heal_amt := 70 if is_indoor_bed else 50
	_sleep_title.text = "温馨农舍大木床 · 准备休息" if is_indoor_bed else "露营帐篷 · 准备休息"
	var ship_line := ("今日出货箱预计结算：+%d 金币" % pending_gold) if pending_gold > 0 else "今日出货箱暂无待售物资"
	_sleep_body.text = "当前时间：%s 第 %d 天  %s\n%s  |  醒来恢复 +%d 生命值\n要结束今天的工作，休息至明日清晨并保存进度吗？" % [
		TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.get_clock_string(), ship_line, heal_amt
	]
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.color = Color(0.03, 0.03, 0.06, 0.52)
	_summary_box.visible = false
	_sleep_dialog.visible = true
	GameManager.ui_modal_open = true
	SfxManager.play("ui_click")

func _confirm_sleep() -> void:
	if not _dialog_open:
		return
	_dialog_open = false
	_sleep_dialog.visible = false
	_mode = "sleep"
	_timer = 0.0
	_total = 1.65
	_mid_time = 0.44
	_switched = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	GameManager.ui_modal_open = true
	SfxManager.play("sleep")

func _on_transition_requested(kind: String, payload: Dictionary) -> void:
	if not GameManager.in_game:
		if payload.has("action") and payload["action"] is Callable:
			(payload["action"] as Callable).call()
		return
	if kind == "door":
		if not _mode.is_empty():
			return
		_dialog_open = false
		_sleep_dialog.visible = false
		_summary_box.visible = false
		_mode = "door"
		_timer = 0.0
		_total = 0.30
		_mid_time = 0.12
		_switched = false
		_mid_action = payload.get("action", Callable())
		visible = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif kind in ["respawn", "dawn"]:
		if _mode == "sleep":
			return
		_dialog_open = false
		_sleep_dialog.visible = false
		_mode = "flash"
		_timer = 0.0
		_total = 0.90
		_switched = true
		_sum_headline.text = String(payload.get("title", ""))
		_sum_detail.text = String(payload.get("detail", ""))
		_sum_detail.visible = not _sum_detail.text.is_empty()
		_set_save_status(String(payload.get("sub", "")), payload.get("save_failed", false))
		_summary_box.visible = true
		_summary_box.modulate.a = 1.0
		_curtain.color = Color(0.04, 0.05, 0.09, 0.94)
		visible = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

func _set_save_status(message: String, failed: bool) -> void:
	_sum_save.text = message
	_sum_save.add_theme_color_override("font_color", Color("#ff9c8c") if failed else Color("#81c784"))
	_sum_save.visible = not message.is_empty()

func _input(event: InputEvent) -> void:
	if not _dialog_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			SfxManager.play("ui_click")
			cancel_dialog()
		elif _dialog_age >= 0.08 and (event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE]):
			get_viewport().set_input_as_handled()
			_confirm_sleep()

func _process(delta: float) -> void:
	if _dialog_open:
		_dialog_age += delta
		return
	if _mode.is_empty():
		return

	_timer += delta
	if _mode == "sleep":
		if not _switched and _timer >= _mid_time:
			_switched = true
			if _pending_bed:
				GameManager.modify_stats(20.0, 0.0)
			var saved := TimeManager.advance_to_next_morning(true)
			_sum_headline.text = "✦  第 %d 年 · %s 第 %d 天  ·  %s  ✦" % [
				TimeManager.get_year(), TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.get_weather_cn()
			]
			if GameManager.last_shipping_income > 0:
				_sum_detail.text = "出货箱清晨结算：+%d 金币" % GameManager.last_shipping_income
			else:
				_sum_detail.text = "体力与精神已恢复，新的一天开始了"
			_sum_detail.visible = true
			_set_save_status(SaveManager.result_text(saved), not saved)
			_summary_box.visible = true

		var alpha := 1.0
		var text_a := 0.0
		if _timer < _mid_time:
			alpha = lerpf(0.52, 1.0, clampf(_timer / _mid_time, 0.0, 1.0))
		elif _timer < 1.24:
			alpha = 1.0
			text_a = clampf((_timer - _mid_time) / 0.16, 0.0, 1.0)
		else:
			var out_u := clampf((_timer - 1.24) / maxf(0.05, _total - 1.24), 0.0, 1.0)
			alpha = 1.0 - out_u
			text_a = 1.0 - out_u
		_curtain.color = Color(0.04, 0.05, 0.10, alpha)
		_summary_box.modulate.a = text_a
		if _timer >= _total:
			_finish_transition(true)

	elif _mode == "door":
		if not _switched and _timer >= _mid_time:
			_switched = true
			if _mid_action.is_valid():
				_mid_action.call()
		var alpha2 := 0.0
		if _timer < _mid_time:
			alpha2 = clampf(_timer / _mid_time, 0.0, 1.0)
		else:
			alpha2 = 1.0 - clampf((_timer - _mid_time) / maxf(0.05, _total - _mid_time), 0.0, 1.0)
		_curtain.color = Color(0.03, 0.03, 0.05, alpha2)
		if _timer >= _total:
			_finish_transition(false)

	elif _mode == "flash":
		var u := clampf(_timer / maxf(0.1, _total), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.32, 1.0, u)
		_curtain.color = Color(0.04, 0.05, 0.09, 0.92 * fade)
		_summary_box.modulate.a = fade
		if _timer >= _total:
			_finish_transition(false)

func _finish_transition(release_modal: bool) -> void:
	_mode = ""
	_summary_box.visible = false
	_sleep_dialog.visible = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if release_modal:
		GameManager.ui_modal_open = false
