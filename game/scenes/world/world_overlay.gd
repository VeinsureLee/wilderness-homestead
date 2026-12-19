extends Node2D
## 世界上的短时效果与提示。每帧由 MainWorld 驱动，暂停期间只推进飘字。
var world: MainWorld
var floating_texts: Array = []
var _burst_particles: Array = []
var _break_fx: Array = []

func _init(scene: MainWorld) -> void:
	world = scene
	name = "WorldOverlay"
	z_index = 20

func _ready() -> void:
	EventBus.floating_text_requested.connect(_on_floating_text_requested)

func reset() -> void:
	floating_texts.clear()
	_burst_particles.clear()
	_break_fx.clear()

func break_prop(tile: Vector2i, kind: String, texture: Texture2D, fall_dir: float) -> void:
	if texture == null:
		texture = ArtDB.get_prop_texture(kind)
	if texture == null:
		return
	var pos := (Vector2(tile) + Vector2(0.5, 0.85)) * MainWorld.TILE_SIZE
	if kind in ["tree", "dead_tree"]:
		_break_fx.append({"kind": "tree", "tex": texture, "pos": pos, "dir": fall_dir, "age": 0.0, "dur": 0.38})
	else:
		_break_fx.append({"kind": "shatter", "tex": texture, "pos": pos, "age": 0.0, "dur": 0.28})

func tick(delta: float, advancing: bool) -> void:
	if advancing:
		_tick_burst_particles(delta)
		_tick_break_fx(delta)
	if not floating_texts.is_empty():
		for i in range(floating_texts.size() - 1, -1, -1):
			floating_texts[i]["age"] += delta
			floating_texts[i]["pos"].y -= 22.0 * delta
			if float(floating_texts[i]["age"]) >= 1.1:
				floating_texts.remove_at(i)
	queue_redraw()

func _tick_break_fx(delta: float) -> void:
	for i in range(_break_fx.size() - 1, -1, -1):
		_break_fx[i]["age"] = float(_break_fx[i]["age"]) + delta
		if float(_break_fx[i]["age"]) >= float(_break_fx[i]["dur"]):
			_break_fx.remove_at(i)

func _tick_burst_particles(delta: float) -> void:
	for i in range(_burst_particles.size() - 1, -1, -1):
		var pt: Dictionary = _burst_particles[i]
		pt["age"] = float(pt["age"]) + delta
		pt["pos"] += pt["vel"] * delta
		pt["vel"] = (pt["vel"] as Vector2).move_toward(Vector2(0, 75.0), 210.0 * delta)
		if float(pt["age"]) >= float(pt["max_age"]):
			_burst_particles.remove_at(i)

func spawn_hit_particles(wpos: Vector2, col: Color, count: int = 8) -> void:
	for _i in range(count):
		var ang := randf_range(-PI * 0.95, -0.05) if randf() < 0.7 else randf() * TAU
		var spd := randf_range(38.0, 115.0)
		_burst_particles.append({
			"pos": wpos + Vector2(randf_range(-6.0, 6.0), randf_range(-10.0, 2.0)),
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"col": col.lightened(randf_range(-0.1, 0.2)),
			"size": randf_range(2.0, 3.6),
			"age": 0.0,
			"max_age": randf_range(0.28, 0.52)
		})

func _on_floating_text_requested(wpos: Vector2, text: String, col: Color) -> void:
	floating_texts.append({
		"pos": wpos,
		"text": text,
		"col": col,
		"age": 0.0
	})

func _draw() -> void:
	for fx in _break_fx:
		var tex: Texture2D = fx["tex"]
		if tex == null:
			continue
		var u := clampf(float(fx["age"]) / maxf(0.01, float(fx["dur"])), 0.0, 1.0)
		var sz := tex.get_size()
		var pos: Vector2 = fx["pos"]
		if fx["kind"] == "tree":
			var angle := float(fx["dir"]) * (u * u) * 1.38
			var alpha := 1.0 - maxf(0.0, (u - 0.62) / 0.38)
			draw_set_transform(pos, angle, Vector2.ONE)
			draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y + 4.0), Color(1, 1, 1, alpha))
			draw_set_transform(Vector2.ZERO)
		else:
			var hw := sz.x * 0.5
			var hh := sz.y * 0.5
			var alpha2 := 1.0 - u
			for qy in 2:
				for qx in 2:
					var sx := -1.0 if qx == 0 else 1.0
					var drift := Vector2(sx * (9.0 + qy * 4.0) * u, (-14.0 * u + 32.0 * u * u) - (1 - qy) * 5.0 * u)
					var src := Rect2(qx * hw, qy * hh, hw, hh)
					var dst := Rect2(pos + Vector2(-sz.x * 0.5 + qx * hw, -sz.y + 4.0 + qy * hh) + drift, Vector2(hw, hh))
					draw_texture_rect_region(tex, dst, src, Color(1, 1, 1, alpha2))

	world.ranch.draw_overlay(self)
	if world.player != null and world.player.has_method("draw_placement_preview"):
		world.player.draw_placement_preview(self)

	for pt in _burst_particles:
		var a := clampf(1.0 - float(pt["age"]) / float(pt["max_age"]), 0.0, 1.0)
		var c: Color = pt["col"]
		c.a = a
		var sz := float(pt["size"])
		draw_rect(Rect2((pt["pos"] as Vector2) - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), c)

	var font := ThemeDB.fallback_font
	for ft in floating_texts:
		var alpha := clampf(1.1 - float(ft["age"]), 0.0, 1.0)
		var c2: Color = ft["col"]
		c2.a = alpha
		draw_string(font, ft["pos"] + Vector2(-42, 1), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color(0, 0, 0, alpha * 0.8))
		draw_string(font, ft["pos"] + Vector2(-43, 0), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 96, 13, c2)
