class_name DroppedItem
extends Node2D
## 世界地面掉落物（带弹跳动画、磁吸拾取与存活时间）

var item_id: String = "wood"
var count: int = 1
var quality: int = 0
var pickup_delay: float = 0.32
var _age: float = 0.0
var _vel: Vector2 = Vector2.ZERO

func setup(p_id: String, p_count: int, scatter: bool = true) -> void:
	add_to_group("pasture_pickups")
	item_id = p_id
	count = p_count
	if scatter:
		var ang := randf() * TAU
		_vel = Vector2.RIGHT.rotated(ang) * randf_range(36.0, 82.0)

func _process(delta: float) -> void:
	_age += delta
	if _vel.length_squared() > 1.0:
		position += _vel * delta
		_vel = _vel.move_toward(Vector2.ZERO, 240.0 * delta)

	if _age >= pickup_delay and GameManager.player_node != null:
		var p_pos := GameManager.player_node.global_position
		var d := global_position.distance_to(p_pos)
		if d < 58.0:
			global_position = global_position.move_toward(p_pos, 260.0 * delta)
		if d < 20.0:
			var rem := GameManager.add_item(item_id, count, {"quality":quality} if quality > 0 else {})
			var picked := count - rem
			if picked > 0:
				SfxManager.play("pickup", 0.12)
				EventBus.floating_text_requested.emit(global_position + Vector2(0, -16), "+%d %s%s" % [picked, ItemDB.get_item_name(item_id), SoilRules.quality_name(quality) if quality>0 else ""], Color("#fff59d"))
			if rem <= 0:
				queue_free()
				return
			else:
				count = rem
				pickup_delay = _age + 1.0
	queue_redraw()

func _draw() -> void:
	var bob := sin(_age * 5.0) * 3.0
	draw_circle(Vector2(0, 5), 6.0, Color(0, 0, 0, 0.25))
	var tex := ArtDB.get_item_icon(item_id)
	if tex != null:
		draw_texture(tex, Vector2(-12, -14 + bob))
	if quality > 0:
		var mark := SoilRules.quality_name(quality)
		var at := Vector2(-12,-10+bob)
		draw_string_outline(ThemeDB.fallback_font,at,mark,HORIZONTAL_ALIGNMENT_CENTER,24,8,2,Color("#532636"))
		draw_string(ThemeDB.fallback_font,at,mark,HORIZONTAL_ALIGNMENT_CENTER,24,8,Color("#ffda48"))
	if count > 1:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(3, 6 + bob), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
