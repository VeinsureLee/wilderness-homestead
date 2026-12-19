extends Camera2D
## 用户倍率与飞行拉远叠加。所有取景变化都经过同一处，保持室内边界对称。
const GROUND := 1.75
const AIR := 1.24
const TILE := WorldGenerator.TILE_SIZE
var _room := Vector2i.ZERO
var _altitude := 0.0

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = 9.0
	Preferences.camera_scale_changed.connect(_apply_zoom)
	get_viewport().size_changed.connect(_update_limits)
	_apply_zoom()

func configure(room: Vector2i) -> void:
	_room = room
	_update_limits()

func set_altitude(height: float) -> void:
	if is_equal_approx(_altitude, height):
		return
	_altitude = height
	_apply_zoom()

func _apply_zoom() -> void:
	var base := lerpf(GROUND, AIR, clampf(_altitude / 48.0, 0.0, 1.0))
	zoom = Vector2.ONE * base * Preferences.camera_scale
	_update_limits()
	force_update_scroll()

func _update_limits() -> void:
	if _room == Vector2i.ZERO:
		limit_left = 0
		limit_top = 0
		limit_right = WorldGenerator.WORLD_TILES_X * TILE
		limit_bottom = WorldGenerator.WORLD_TILES_Y * TILE
		return
	var room_size := _room * TILE
	var view_size := get_viewport_rect().size / zoom
	var margin := Vector2i(((view_size - Vector2(room_size)) / 2.0).ceil()).max(Vector2i(280, 180))
	limit_left = -margin.x
	limit_top = -margin.y
	limit_right = room_size.x + margin.x
	limit_bottom = room_size.y + margin.y
