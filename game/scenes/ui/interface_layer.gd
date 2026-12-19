extends CanvasLayer
## UI 独立缩放。每个大面板有自己的最小设计尺寸，放大 HUD 不会把图鉴或关闭键挤到屏幕外。
var _layouts := {}

func _ready() -> void:
	layer = 10
	get_viewport().size_changed.connect(_resize_all)
	Preferences.ui_scale_changed.connect(_resize_all)

func attach(view: Control, minimum: Vector2) -> void:
	add_child(view)
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_layouts[view] = minimum
	_resize(view)

func _resize_all() -> void:
	for view in _layouts:
		_resize(view)

func _resize(view: Control) -> void:
	var extent := get_viewport().get_visible_rect().size
	if extent.x <= 0.0 or extent.y <= 0.0:
		return
	var fit: Vector2 = extent / _layouts[view]
	var factor := minf(Preferences.ui_scale, minf(fit.x, fit.y))
	view.scale = Vector2.ONE * factor
	view.position = Vector2.ZERO
	view.size = extent / factor
	view.queue_redraw()
