extends RefCounted
## 四朝向分层坐骑绘制器（骏马 / 驮牛 / 巨隼）：让骑手真正坐在鞍上，带动态四肢/翅膀、尾巴、鞍垫、缰绳及配件外观

const OUTLINE := Color("#38222e")

static func _px_rect(canvas: CanvasItem, pos: Vector2, sz: Vector2, col: Color) -> void:
	canvas.draw_rect(Rect2(pos.round(), sz.round()), col)

static func _oval(canvas: CanvasItem, center: Vector2, rx: float, ry: float, col: Color) -> void:
	# 用多边形绘制椭圆，避免修改/重置画布当前 Transform（防止镜像与颠簸变换丢失）
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	canvas.draw_colored_polygon(pts, col)

static func _outlined_ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, fill: Color, hi: Color, outline: Color = OUTLINE) -> void:
	var pts_out := PackedVector2Array()
	var pts_fill := PackedVector2Array()
	var pts_hi := PackedVector2Array()
	var segs := 18
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		var c := cos(a)
		var s := sin(a)
		pts_out.append(center + Vector2(c * (rx + 1.6), s * (ry + 1.6)))
		pts_fill.append(center + Vector2(c * rx, s * ry))
		pts_hi.append(center + Vector2(-rx * 0.14 + c * (rx * 0.68), -ry * 0.34 + s * (ry * 0.42)))
	canvas.draw_colored_polygon(pts_out, outline)
	canvas.draw_colored_polygon(pts_fill, fill)
	canvas.draw_colored_polygon(pts_hi, hi)

static func _draw_limb(canvas: CanvasItem, top: Vector2, knee: Vector2, hoof: Vector2, width: float, col: Color, hoof_col: Color, golden_shoe: bool = false) -> void:
	canvas.draw_line(top, knee, OUTLINE, width + 2.8)
	canvas.draw_line(knee, hoof, OUTLINE, width + 2.0)
	canvas.draw_line(top, knee, col, width)
	canvas.draw_line(knee, hoof, col.darkened(0.08), width - 0.6)
	var hw := width * 0.95
	_px_rect(canvas, hoof + Vector2(-hw * 0.5, -1.5), Vector2(hw, 3.6), OUTLINE)
	_px_rect(canvas, hoof + Vector2(-hw * 0.36, -1.0), Vector2(hw * 0.72, 2.3), hoof_col)
	if golden_shoe:
		_px_rect(canvas, hoof + Vector2(-hw * 0.42, 1.0), Vector2(hw * 0.84, 1.5), Color("#ffe066"))

static func get_rider_offset(rid: String, dir: String, bob: float, alt: float) -> Vector2:
	match rid:
		"ox":
			if dir == "right":
				return Vector2(-1.5, -16.0 + bob)
			elif dir == "left":
				return Vector2(1.5, -16.0 + bob)
			elif dir == "up":
				return Vector2(0.0, -16.0 + bob)
			return Vector2(0.0, -18.0 + bob)
		"falcon":
			if dir == "right":
				return Vector2(-1.0, -10.5 - alt + bob)
			elif dir == "left":
				return Vector2(1.0, -10.5 - alt + bob)
			elif dir == "up":
				return Vector2(0.0, -11.5 - alt + bob)
			return Vector2(0.0, -12.5 - alt + bob)
		_:
			# horse
			if dir == "right":
				return Vector2(-2.5, -15.0 + bob)
			elif dir == "left":
				return Vector2(2.5, -15.0 + bob)
			elif dir == "up":
				return Vector2(0.0, -16.0 + bob)
			return Vector2(0.0, -17.0 + bob)

static func draw_shadow(canvas: CanvasItem, rid: String, alt: float) -> void:
	var rx := 22.0 if rid == "ox" else (21.0 if rid == "falcon" else 20.0)
	var ry := 6.5
	var shrink := clampf(1.0 - alt / 92.0, 0.42, 1.0)
	_oval(canvas, Vector2(0, 1.0), rx * shrink, ry * shrink, Color(0.14, 0.08, 0.16, 0.38 * shrink))

static func draw_mount_back_layer(canvas: CanvasItem, rid: String, dir: String, phase: float, moving: bool, sprinting: bool, gear: String, alt: float, bob: float, tilt: float, tint: Color) -> Dictionary:
	# 返回 {"bridle": Vector2, "saddle_y": float}（均在 canvas 本地坐标下）
	var side := (dir == "right" or dir == "left")
	var mirror := -1.0 if dir == "left" else 1.0
	var tf := Transform2D(tilt * mirror, Vector2(mirror, 1.0), 0.0, Vector2(0.0, -alt + bob))
	canvas.draw_set_transform_matrix(tf)
	var bridle := Vector2(15.0, -24.0)
	if rid == "falcon":
		bridle = _draw_falcon_back(canvas, dir, phase, moving, sprinting, gear, tint)
	elif dir == "down":
		bridle = _draw_quadruped_front_backlayer(canvas, rid, phase, moving, sprinting, gear, tint)
	elif dir == "up":
		bridle = _draw_quadruped_rear_backlayer(canvas, rid, phase, moving, sprinting, gear, tint)
	else:
		bridle = _draw_quadruped_side(canvas, rid, phase, moving, sprinting, gear, tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	return {"bridle": tf * bridle}

static func draw_mount_front_layer(canvas: CanvasItem, rid: String, dir: String, phase: float, moving: bool, sprinting: bool, gear: String, alt: float, bob: float, tilt: float, tint: Color) -> void:
	var mirror := -1.0 if dir == "left" else 1.0
	var tf := Transform2D(tilt * mirror, Vector2(mirror, 1.0), 0.0, Vector2(0.0, -alt + bob))
	canvas.draw_set_transform_matrix(tf)
	if rid == "falcon":
		_draw_falcon_front(canvas, dir, phase, moving, gear, tint)
	elif dir == "down":
		_draw_quadruped_front_forelayer(canvas, rid, phase, moving, gear, tint)
	elif dir == "up":
		_draw_quadruped_rear_forelayer(canvas, rid, phase, moving, sprinting, gear, tint)
	else:
		# 侧面：绘制靠近镜头侧的冰袋配件（绑带紧贴鞍后）
		if gear == "icebag" and rid == "ox":
			_draw_icebag(canvas, Vector2(-15.5, -24.5), tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

# ==================== 四足坐骑（骏马 / 驮牛）侧面 ====================

static func _draw_quadruped_side(canvas: CanvasItem, rid: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color) -> Vector2:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var coat_dark := coat.darkened(0.24)
	var mane := (Color("#5c3523") if is_ox else Color("#4b2a1f")) * tint
	var hoof_col := Color("#3a2a26") * tint
	var golden_shoe := (gear == "shoes" and not is_ox)
	var leg_w := 4.4 if is_ox else 3.2
	var swing_amp := (1.0 if moving else 0.0) * (1.28 if sprinting else 0.85)
	var stride := func(off: float) -> Vector2:
		if not moving:
			return Vector2.ZERO
		var s := sin(phase + off)
		var l := maxf(0.0, cos(phase + off))
		return Vector2(s * (7.2 if not is_ox else 5.2) * swing_amp, -l * (5.2 if not is_ox else 3.2) * swing_amp)

	# 1. 铁犁架（若驮牛装备铁犁则拖在臀后地面，不压住后腿）
	if is_ox and gear == "plow":
		canvas.draw_line(Vector2(-14, -20), Vector2(-34, -4), OUTLINE, 4.2)
		canvas.draw_line(Vector2(-14, -20), Vector2(-34, -4), Color("#8a5832") * tint, 2.2)
		canvas.draw_line(Vector2(-16, -15), Vector2(-33, -2), Color("#5c3a20") * tint, 1.8)
		_px_rect(canvas, Vector2(-37, -7), Vector2(7, 8), OUTLINE)
		_px_rect(canvas, Vector2(-36, -6), Vector2(5, 6), Color("#a8b4bd") * tint)
		_px_rect(canvas, Vector2(-38, -1), Vector2(6, 2), Color("#dce5eb") * tint)

	# 2. 远侧双腿（暗一档，增强前后体积感）
	var f_back: Vector2 = stride.call(PI)
	var h_back: Vector2 = stride.call(0.35)
	_draw_limb(canvas, Vector2(-12, -15), Vector2(-13 + h_back.x * 0.55, -7 + h_back.y * 0.5), Vector2(-13 + h_back.x, -1 + h_back.y), leg_w, coat_dark, hoof_col, golden_shoe)
	_draw_limb(canvas, Vector2(9, -15), Vector2(10 + f_back.x * 0.65, -7 + f_back.y * 0.5), Vector2(10 + f_back.x, -1 + f_back.y), leg_w, coat_dark, hoof_col, golden_shoe)

	# 3. 尾巴（随步伐摇摆）
	var tail_sway := sin(phase * (1.2 if moving else 0.55)) * (5.5 if sprinting else 3.2)
	var tail_pts := PackedVector2Array([
		Vector2(-16, -23),
		Vector2(-23 - (3.0 if moving else 0.0), -18 + tail_sway * 0.4),
		Vector2(-25 - (5.0 if sprinting else 1.0), -11 + tail_sway)
	])
	canvas.draw_polyline(tail_pts, OUTLINE, 5.2 if not is_ox else 4.0)
	canvas.draw_polyline(tail_pts, mane, 3.0 if not is_ox else 2.2)
	if is_ox:
		_oval(canvas, tail_pts[2], 3.0, 2.4, mane)

	# 4. 身体躯干
	if is_ox:
		_outlined_ellipse(canvas, Vector2(-2, -18.5), 18.5, 9.8, coat, coat_hi)
		# 驮牛厚实肩峰
		_outlined_ellipse(canvas, Vector2(9, -23.0), 8.2, 6.2, coat, coat_hi)
	else:
		_outlined_ellipse(canvas, Vector2(-2, -19.0), 17.5, 8.2, coat, coat_hi)
		# 骏马胸肌弧度
		_outlined_ellipse(canvas, Vector2(11, -19.0), 7.2, 7.6, coat, coat_hi)

	# 5. 近侧双腿（与远侧反相）
	var h_near: Vector2 = stride.call(PI + 0.35)
	var f_near: Vector2 = stride.call(0.0)
	_draw_limb(canvas, Vector2(-10, -14), Vector2(-11 + h_near.x * 0.55, -7 + h_near.y * 0.5), Vector2(-11 + h_near.x, -1 + h_near.y), leg_w, coat, hoof_col, golden_shoe)
	_draw_limb(canvas, Vector2(11, -14), Vector2(12 + f_near.x * 0.65, -7 + f_near.y * 0.5), Vector2(12 + f_near.x, -1 + f_near.y), leg_w, coat, hoof_col, golden_shoe)
	if not is_ox:
		# 骏马白蹄袜细节
		for fpos in [Vector2(-11 + h_near.x, -3.5 + h_near.y), Vector2(12 + f_near.x, -3.5 + f_near.y)]:
			_px_rect(canvas, fpos + Vector2(-1.4, 0), Vector2(2.8, 2.2), Color("#f6e7d4") * tint)

	# 6. 马鞍鞍毯与肚带（压在马背上）
	var blanket_col := (Color("#376775") if is_ox else Color("#8f3430")) * tint
	var trim_col := Color("#e9c46a") * tint
	_px_rect(canvas, Vector2(-12, -27.5), Vector2(18, 11.0), OUTLINE)
	_px_rect(canvas, Vector2(-11, -26.5), Vector2(16, 9.0), blanket_col)
	_px_rect(canvas, Vector2(-11, -19.2), Vector2(16, 1.6), trim_col)
	# 皮肚带
	_px_rect(canvas, Vector2(-3.5, -19.5), Vector2(3.2, 10.2), Color("#4a2d1b") * tint)

	# 7. 颈部与头部（微微点头律动）
	var head_nod := sin(phase * 1.0) * (1.8 if moving else 0.4)
	if is_ox:
		var head_c := Vector2(19.0, -22.5 + head_nod * 0.6)
		_outlined_ellipse(canvas, head_c, 7.6, 6.4, coat, coat_hi)
		# 牛角
		var h_pts := PackedVector2Array([head_c + Vector2(-2, -4), head_c + Vector2(-1, -10), head_c + Vector2(3, -12)])
		canvas.draw_polyline(h_pts, OUTLINE, 4.4)
		canvas.draw_polyline(h_pts, Color("#ffdb92") * tint, 2.2)
		# 宽鼻吻 + 铜鼻环
		_outlined_ellipse(canvas, head_c + Vector2(5.5, 2.0), 4.0, 3.0, Color("#b98468") * tint, Color("#d4a389") * tint)
		canvas.draw_arc(head_c + Vector2(7.0, 4.2), 2.1, 0.0, TAU, 10, Color("#e8c35f") * tint, 1.3)
		_px_rect(canvas, head_c + Vector2(1.5, -2.2), Vector2(2.2, 2.8), Color("#221c2a"))
		_px_rect(canvas, head_c + Vector2(1.8, -1.9), Vector2(1.0, 1.0), Color("#ffffdf"))
		# 笼头皮带
		canvas.draw_line(head_c + Vector2(-2, -5), head_c + Vector2(3, 4), Color("#4e2c18") * tint, 1.6)
		return head_c + Vector2(4.0, 2.6)
	else:
		# 骏马优雅前拱颈部
		var neck_pts := PackedVector2Array([Vector2(9, -20), Vector2(15, -34 + head_nod), Vector2(22, -31 + head_nod), Vector2(16, -18)])
		canvas.draw_colored_polygon(neck_pts, OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(10.5, -20), Vector2(15.5, -32.5 + head_nod), Vector2(20.6, -30.5 + head_nod), Vector2(15.5, -19)]), coat)
		# 飘逸鬃毛
		var mane_wave := sin(phase * 1.4) * (1.8 if moving else 0.3)
		var mane_pts := PackedVector2Array([Vector2(8, -23), Vector2(10 + mane_wave, -29 + head_nod * 0.6), Vector2(14, -36 + head_nod), Vector2(17, -33 + head_nod), Vector2(13, -24)])
		canvas.draw_colored_polygon(mane_pts, mane)
		# 马头
		var hc := Vector2(21.5, -33.0 + head_nod)
		_outlined_ellipse(canvas, hc, 6.2, 4.6, coat, coat_hi)
		_outlined_ellipse(canvas, hc + Vector2(5.2, 2.4), 4.0, 2.8, coat.darkened(0.08), coat)
		# 尖耳
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-3.5, -3.5), hc + Vector2(-2.0, -9.5), hc + Vector2(1.0, -4.5)]), OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-2.5, -4.2), hc + Vector2(-1.8, -8.2), hc + Vector2(0.1, -4.6)]), coat)
		# 眼睛 & 白额斑
		_px_rect(canvas, hc + Vector2(0.8, -2.0), Vector2(2.0, 2.5), Color("#221c2a"))
		_px_rect(canvas, hc + Vector2(1.0, -1.7), Vector2(0.9, 0.9), Color("#ffffe0"))
		_px_rect(canvas, hc + Vector2(4.2, -1.5), Vector2(3.0, 1.5), Color("#f6e7d4") * tint)
		# 笼头与衔铁铜环
		canvas.draw_line(hc + Vector2(-1.5, -3.5), hc + Vector2(4.2, 3.8), Color("#4e2c18") * tint, 1.4)
		canvas.draw_circle(hc + Vector2(5.0, 3.5), 1.4, Color("#ffe066") * tint)
		return hc + Vector2(5.0, 3.5)

static func _draw_icebag(canvas: CanvasItem, at: Vector2, tint: Color) -> void:
	# 紧贴鞍毯后缘的皮革绑带 + 蓝色冰袋包
	canvas.draw_line(at + Vector2(3, 1), at + Vector2(9, 1), Color("#4a2d1b") * tint, 2.0)
	_px_rect(canvas, at + Vector2(-5, -4), Vector2(10, 9), OUTLINE)
	_px_rect(canvas, at + Vector2(-4, -3), Vector2(8, 7), Color("#4fc3f7") * tint)
	_px_rect(canvas, at + Vector2(-4, -3), Vector2(8, 2), Color("#e1f5fe") * tint)
	_px_rect(canvas, at + Vector2(-1, -1), Vector2(2, 4), Color("#0277bd") * tint)

# ==================== 四足坐骑 正面（朝向镜头，头颈挡住骑手下半身） ====================

static func _draw_quadruped_front_backlayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color) -> Vector2:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var leg_w := 4.4 if is_ox else 3.2
	var golden_shoe := (gear == "shoes" and not is_ox)
	var l_off := sin(phase) * (3.0 if sprinting else 2.0) if moving else 0.0
	var r_off := -l_off
	# 后腿略暗略宽
	_draw_limb(canvas, Vector2(-10 if is_ox else -8, -14), Vector2(-10 if is_ox else -8, -7), Vector2(-10 if is_ox else -8, -2 - maxf(0.0, r_off)), leg_w, coat.darkened(0.26), Color("#3a2a26") * tint, golden_shoe)
	_draw_limb(canvas, Vector2(10 if is_ox else 8, -14), Vector2(10 if is_ox else 8, -7), Vector2(10 if is_ox else 8, -2 - maxf(0.0, l_off)), leg_w, coat.darkened(0.26), Color("#3a2a26") * tint, golden_shoe)
	# 宽厚身躯
	_outlined_ellipse(canvas, Vector2(0, -18), 13.5 if is_ox else 11.2, 9.2 if is_ox else 8.4, coat, coat_hi)
	# 鞍毯边缘
	var bcol := (Color("#376775") if is_ox else Color("#8f3430")) * tint
	_px_rect(canvas, Vector2(-10, -26), Vector2(20, 4.5), OUTLINE)
	_px_rect(canvas, Vector2(-9, -25), Vector2(18, 2.8), bcol)
	return Vector2(0.0, -20.0)

static func _draw_quadruped_front_forelayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, gear: String, tint: Color) -> void:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var mane := (Color("#5c3523") if is_ox else Color("#4b2a1f")) * tint
	var leg_w := 4.4 if is_ox else 3.2
	var golden_shoe := (gear == "shoes" and not is_ox)
	var l_off := maxf(0.0, sin(phase) * 3.0) if moving else 0.0
	var r_off := maxf(0.0, -sin(phase) * 3.0) if moving else 0.0
	# 前腿在身前迈动
	_draw_limb(canvas, Vector2(-7 if is_ox else -5.5, -13), Vector2(-7 if is_ox else -5.5, -7), Vector2(-7 if is_ox else -5.5, -0.5 - l_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	_draw_limb(canvas, Vector2(7 if is_ox else 5.5, -13), Vector2(7 if is_ox else 5.5, -7), Vector2(7 if is_ox else 5.5, -0.5 - r_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	var nod := sin(phase) * (1.5 if moving else 0.3)
	if is_ox:
		var hc := Vector2(0, -18.5 + nod * 0.6)
		_outlined_ellipse(canvas, hc, 9.2, 6.8, coat, coat_hi)
		for s in [-1.0, 1.0]:
			var horn := PackedVector2Array([hc + Vector2(s * 6, -3), hc + Vector2(s * 12, -7), hc + Vector2(s * 11, -12)])
			canvas.draw_polyline(horn, OUTLINE, 4.0)
			canvas.draw_polyline(horn, Color("#ffdb92") * tint, 2.0)
			_px_rect(canvas, hc + Vector2(s * 4.5 - 1.0, -2.5), Vector2(2.0, 2.5), Color("#221c2a"))
		_outlined_ellipse(canvas, hc + Vector2(0, 3.0), 5.6, 3.2, Color("#b98468") * tint, Color("#d4a389") * tint)
		canvas.draw_arc(hc + Vector2(0, 5.5), 2.1, 0.0, TAU, 10, Color("#e8c35f") * tint, 1.3)
	else:
		var hc := Vector2(0, -23.0 + nod)
		# 鬃毛刘海
		_outlined_ellipse(canvas, hc + Vector2(0, -4.5), 5.2, 3.2, mane, mane.lightened(0.15))
		for s in [-1.0, 1.0]:
			canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(s * 3.5, -4), hc + Vector2(s * 6.0, -10), hc + Vector2(s * 1.2, -5.5)]), OUTLINE)
			canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(s * 3.5, -4.8), hc + Vector2(s * 5.2, -8.8), hc + Vector2(s * 1.8, -5.5)]), coat)
		_outlined_ellipse(canvas, hc, 5.8, 6.2, coat, coat_hi)
		_px_rect(canvas, hc + Vector2(-1.4, -3.5), Vector2(2.8, 5.0), Color("#f6e7d4") * tint)
		for s in [-1.0, 1.0]:
			_px_rect(canvas, hc + Vector2(s * 3.2 - 0.9, -2.0), Vector2(1.8, 2.3), Color("#221c2a"))
		canvas.draw_line(hc + Vector2(-5, 3.2), hc + Vector2(5, 3.2), Color("#4e2c18") * tint, 1.4)
		_px_rect(canvas, hc + Vector2(-2.2, 3.4), Vector2(4.4, 2.2), Color("#2b1e1b"))

# ==================== 四足坐骑 背面（背对镜头，臀部与尾巴在后） ====================

static func _draw_quadruped_rear_backlayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, _sprinting: bool, gear: String, tint: Color) -> Vector2:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var golden_shoe := (gear == "shoes" and not is_ox)
	var leg_w := 4.4 if is_ox else 3.2
	var nod := sin(phase) * (1.2 if moving else 0.2)
	# 耳朵 / 牛角从骑手肩侧露出来
	if is_ox:
		for s in [-1.0, 1.0]:
			var horn := PackedVector2Array([Vector2(s * 7, -26 + nod), Vector2(s * 13, -30 + nod), Vector2(s * 12, -35 + nod)])
			canvas.draw_polyline(horn, OUTLINE, 4.0)
			canvas.draw_polyline(horn, Color("#ffdb92") * tint, 2.0)
	else:
		for s in [-1.0, 1.0]:
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(s * 4.5, -28 + nod), Vector2(s * 6.8, -36 + nod), Vector2(s * 1.8, -30 + nod)]), OUTLINE)
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(s * 4.5, -29 + nod), Vector2(s * 6.0, -34.6 + nod), Vector2(s * 2.4, -30 + nod)]), coat)
	# 前后腿
	var l_off := maxf(0.0, sin(phase) * 2.8) if moving else 0.0
	var r_off := maxf(0.0, -sin(phase) * 2.8) if moving else 0.0
	_draw_limb(canvas, Vector2(-7 if is_ox else -5.5, -13), Vector2(-7 if is_ox else -5.5, -7), Vector2(-7 if is_ox else -5.5, -0.5 - l_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	_draw_limb(canvas, Vector2(7 if is_ox else 5.5, -13), Vector2(7 if is_ox else 5.5, -7), Vector2(7 if is_ox else 5.5, -0.5 - r_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	_outlined_ellipse(canvas, Vector2(0, -17.5), 14.2 if is_ox else 11.8, 9.2 if is_ox else 8.4, coat, coat_hi)
	return Vector2(0.0, -26.0)

static func _draw_quadruped_rear_forelayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color) -> void:
	var is_ox := (rid == "ox")
	var mane := (Color("#5c3523") if is_ox else Color("#4b2a1f")) * tint
	var sway := sin(phase * (1.2 if moving else 0.6)) * (5.5 if sprinting else 3.0)
	if is_ox and gear == "icebag":
		_draw_icebag(canvas, Vector2(0.0, -24.5), tint)
	if is_ox and gear == "plow":
		_px_rect(canvas, Vector2(-9, -6), Vector2(18, 4), OUTLINE)
		_px_rect(canvas, Vector2(-8, -5), Vector2(16, 2.5), Color("#9ea9b2") * tint)
	var tail := PackedVector2Array([Vector2(0, -22), Vector2(sway * 0.5, -14), Vector2(sway, -6)])
	canvas.draw_polyline(tail, OUTLINE, 5.2 if not is_ox else 4.0)
	canvas.draw_polyline(tail, mane, 3.0 if not is_ox else 2.2)

# ==================== 巡风巨隼（平滑双翼扇动 + 骑手伏背御风） ====================

static func _draw_falcon_wing(canvas: CanvasItem, root: Vector2, side_s: float, flap: float, gear: String, tint: Color, span_scale: float = 1.0) -> void:
	var wing_col := Color("#6079a9") * tint
	var wing_hi := Color("#88a2d1") * tint
	var wing_dark := wing_col.darkened(0.30)
	var sp := span_scale
	var mid_y := (-10.0 + flap * 13.0) * sp
	var tip_y := (-18.0 + flap * 24.0) * sp
	# 宽厚弧形猛禽飞翼外轮廓
	var outer := PackedVector2Array([
		root + Vector2(0.0, -3.0),
		root + Vector2(side_s * 11.0 * sp, mid_y - 3.5),
		root + Vector2(side_s * 24.0 * sp, tip_y - 1.5),
		root + Vector2(side_s * 34.0 * sp, tip_y + 3.0),
		root + Vector2(side_s * 30.0 * sp, tip_y + 11.0),
		root + Vector2(side_s * 21.0 * sp, mid_y + 13.5),
		root + Vector2(side_s * 10.0 * sp, mid_y + 12.0),
		root + Vector2(side_s * 1.0, 6.0)
	])
	canvas.draw_colored_polygon(outer, OUTLINE)
	var inner := PackedVector2Array([
		root + Vector2(side_s * 1.2, -1.2),
		root + Vector2(side_s * 11.0 * sp, mid_y - 1.8),
		root + Vector2(side_s * 23.0 * sp, tip_y),
		root + Vector2(side_s * 31.4 * sp, tip_y + 3.6),
		root + Vector2(side_s * 28.0 * sp, tip_y + 9.8),
		root + Vector2(side_s * 20.0 * sp, mid_y + 11.6),
		root + Vector2(side_s * 10.0 * sp, mid_y + 10.2),
		root + Vector2(side_s * 1.2, 4.4)
	])
	canvas.draw_colored_polygon(inner, wing_col)
	# 翼肩高光覆羽与深色主飞羽分层
	var hi_pts := PackedVector2Array([
		root + Vector2(side_s * 2.0, -0.5),
		root + Vector2(side_s * 12.0 * sp, mid_y - 0.5),
		root + Vector2(side_s * 22.0 * sp, tip_y + 1.5),
		root + Vector2(side_s * 18.0 * sp, mid_y + 4.0),
		root + Vector2(side_s * 4.0, 1.5)
	])
	canvas.draw_colored_polygon(hi_pts, wing_hi)
	for f in range(4):
		var u := 0.28 + float(f) * 0.20
		var p1 := root.lerp(root + Vector2(side_s * 30.0 * sp, tip_y + 4.0), u)
		var p2 := p1 + Vector2(-side_s * 2.5, 7.5)
		canvas.draw_line(p1, p2, wing_dark, 1.9)
	if gear == "harness":
		# 舒风飞翼束带金色尾飘带
		var rb := root + Vector2(side_s * 13.0 * sp, mid_y + 5.5)
		var wave := sin(flap * 3.0) * 3.0
		canvas.draw_polyline(PackedVector2Array([rb, rb + Vector2(side_s * 5.0, 5.5 + wave), rb + Vector2(side_s * 9.0, 11.0 - wave)]), Color("#ffe082") * tint, 1.6)

static func _draw_falcon_back(canvas: CanvasItem, dir: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color) -> Vector2:
	var flap := sin(phase * (1.2 if sprinting else 1.0)) * (0.95 if moving else 0.38)
	var body_c := Color("#6079a9") * tint
	var breast_c := Color("#edd89f") * tint
	var beak_c := Color("#e88636") * tint

	# 远侧翅膀（始终在骑手后方）
	if dir == "right" or dir == "left":
		_draw_falcon_wing(canvas, Vector2(-1.0, -17.0), -0.82, flap * 0.90, gear, tint, 0.92)
		# 扇形尾羽
		var tail := PackedVector2Array([Vector2(-10, -14), Vector2(-24, -18), Vector2(-26, -11), Vector2(-22, -7), Vector2(-9, -10)])
		canvas.draw_colored_polygon(tail, OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-11, -13.5), Vector2(-22.5, -16.5), Vector2(-24, -11.5), Vector2(-21, -8.5), Vector2(-10.5, -10.5)]), body_c.darkened(0.22))
		# 鹰躯干
		_outlined_ellipse(canvas, Vector2(0, -14.5), 14.5, 7.2, body_c, body_c.lightened(0.18))
		_outlined_ellipse(canvas, Vector2(5.5, -12.0), 8.2, 4.4, breast_c, breast_c.lightened(0.12))
		# 收拢利爪
		_px_rect(canvas, Vector2(-6, -8.5), Vector2(5.0, 2.8), beak_c)
		# 鹰头与弯喙
		var hc := Vector2(14.5, -19.5)
		_outlined_ellipse(canvas, hc, 6.2, 5.4, breast_c, breast_c.lightened(0.15))
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(4.5, -1.8), hc + Vector2(11.0, 1.4), hc + Vector2(4.2, 3.2)]), OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(4.6, -0.8), hc + Vector2(9.2, 1.2), hc + Vector2(4.6, 2.3)]), beak_c)
		_px_rect(canvas, hc + Vector2(1.4, -2.0), Vector2(2.2, 2.4), Color("#221c2a"))
		_px_rect(canvas, hc + Vector2(1.6, -1.7), Vector2(0.9, 0.9), Color("#ffffe0"))
		return Vector2(9.0, -18.0)
	else:
		# 正面 / 背面：展开双翼与宽尾
		_draw_falcon_wing(canvas, Vector2(-9.5, -16.0), -1.0, flap, gear, tint, 1.05)
		_draw_falcon_wing(canvas, Vector2(9.5, -16.0), 1.0, flap, gear, tint, 1.05)
		_outlined_ellipse(canvas, Vector2(0, -15.0), 11.5, 8.0, body_c, body_c.lightened(0.16))
		_px_rect(canvas, Vector2(-5.5, -9.0), Vector2(3.5, 3.2), beak_c)
		_px_rect(canvas, Vector2(2.0, -9.0), Vector2(3.5, 3.2), beak_c)
		return Vector2(0.0, -21.0)

static func _draw_falcon_front(canvas: CanvasItem, dir: String, phase: float, moving: bool, gear: String, tint: Color) -> void:
	var flap := sin(phase) * (0.95 if moving else 0.38)
	var body_c := Color("#6079a9") * tint
	var breast_c := Color("#edd89f") * tint
	var beak_c := Color("#e88636") * tint
	if dir == "right" or dir == "left":
		# 近侧翅膀展开在身侧下方，凸显羽翼饱满度且不挡骑手上半身
		_draw_falcon_wing(canvas, Vector2(0.0, -13.0), -0.90, flap * 0.35 + 0.55, gear, tint, 0.88)
	elif dir == "down":
		# 正面：鹰头胸羽清晰露在骑手腰胸下方，不再被骑手挡住脸！
		var hc := Vector2(0.0, -17.0)
		_outlined_ellipse(canvas, hc + Vector2(0, 3.5), 9.0, 5.2, breast_c, breast_c.lightened(0.1))
		_outlined_ellipse(canvas, hc, 6.8, 5.8, breast_c, breast_c.lightened(0.16))
		for s in [-1.0, 1.0]:
			_px_rect(canvas, hc + Vector2(s * 3.0 - 1.0, -1.8), Vector2(2.0, 2.2), Color("#221c2a"))
			_px_rect(canvas, hc + Vector2(s * 3.0 - 0.8, -1.5), Vector2(0.8, 0.8), Color("#ffffe0"))
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-2.2, 0.5), hc + Vector2(2.2, 0.5), hc + Vector2(0.0, 5.2)]), OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-1.4, 1.0), hc + Vector2(1.4, 1.0), hc + Vector2(0.0, 4.0)]), beak_c)
	else:
		# 背面：扇形尾羽展开在骑手身后
		var tail := PackedVector2Array([Vector2(-10, -12), Vector2(-13, -3), Vector2(0, -1), Vector2(13, -3), Vector2(10, -12)])
		canvas.draw_colored_polygon(tail, OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-8.5, -11), Vector2(-10.5, -4), Vector2(0, -2.5), Vector2(10.5, -4), Vector2(8.5, -11)]), body_c.darkened(0.22))
