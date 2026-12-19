extends ColorRect
## 标题与暂停菜单共用的确认层。Esc 只关闭此层，不穿透到背后的菜单。
var _box: VBoxContainer
var _panel: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#180f1ebf")
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = 440
	var style := UIHelper.make_panel_style(Color("#492831"), Color("#ffc86f"))
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)
	hide()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()
		return
	var next := event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right")
	var prev := event.is_action_pressed("ui_focus_prev") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left")
	if next or prev:
		get_viewport().set_input_as_handled()
		var buttons := _box.find_children("*", "Button", true, false)
		var index := buttons.find(get_viewport().gui_get_focus_owner())
		buttons[posmod(index + (1 if next else -1), buttons.size())].grab_focus()

func dismiss() -> void:
	hide()
	if is_instance_valid(_box):
		_panel.remove_child(_box)
		_box.queue_free()
		_box = null

func _open(heading: String, message: String) -> void:
	dismiss()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_panel.add_child(_box)
	var title := Label.new()
	title.text = heading
	title.add_theme_color_override("font_color", Color("#ffdb90"))
	title.add_theme_font_size_override("font_size", 19)
	_box.add_child(title)
	var body := Label.new()
	body.text = message
	body.custom_minimum_size.x = 400
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 15)
	_box.add_child(body)
	show()

func _button(parent: Container, caption: String, action: Callable = Callable(), danger: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if danger:
		UIHelper.style_button(button, Color("#9a4035"), Color("#ba5638"))
	else:
		UIHelper.style_button(button, Color("#35654e"), Color("#497d62"))
	button.pressed.connect(func():
		dismiss()
		SfxManager.play("ui_click")
		if action.is_valid():
			action.call()
	)
	parent.add_child(button)
	return button

func confirm(heading: String, message: String, accept: String, action: Callable) -> void:
	_open(heading, message)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_box.add_child(row)
	_button(row, "取消  Esc").grab_focus()
	_button(row, accept, action, true)

func alert(message: String) -> void:
	_open("操作未完成", message)
	_button(_box, "返回").grab_focus()

func backups(slot: int, load_copy: Callable) -> void:
	_open("槽位 %d · 历史备份" % slot, "选择要读取的进度。下次保存将更新此槽位的主存档。")
	var available := false
	for index in range(1, SaveManager.Files.BACKUP_COUNT + 1):
		var entry := SaveManager.get_slot_summary(slot, index)
		if entry.exists:
			var label := "备份 %d    第 %d 天 · %d 金    %s" % [index, entry.day, entry.gold, entry.saved_at]
			_button(_box, label, load_copy.bind(slot, index))
			available = true
	if not available:
		alert("没有可读取的备份。")
		return
	_button(_box, "取消  Esc").grab_focus()
