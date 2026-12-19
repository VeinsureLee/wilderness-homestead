extends RefCounted
## Presentation state follows real displacement. Action facing is locked only until recovery.
const STEP_PIXELS := 23.0
var elapsed := 0.0
var distance := 0.0
var stride := -1
var sprinting := false
var action := ""
var progress := 0.0
var focus := Vector2.DOWN
var held_id := ""
var duration := 0.0
var _last_foot := 0
var _dash_echoes: Array[Dictionary] = []
var _foot_fx: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func play(name: String, aim: Vector2, length: float, item := "") -> void:
	action = name
	focus = aim.normalized() if aim.length_squared() > 0.01 else Vector2.DOWN
	progress = 0.0
	duration = maxf(length,0.01)
	held_id = item

func cancel() -> void:
	action = ""
	held_id = ""
	progress = 0.0

func reset() -> void:
	cancel()
	_foot_fx.clear()
	_dash_echoes.clear()
	stride = -1
	distance = 0.0
	_last_foot = 0

func advance(delta: float) -> void:
	elapsed += delta
	if not action.is_empty():
		progress += delta/duration
		if progress>=1.0:
			cancel()
	for fx in [_foot_fx,_dash_echoes]:
		for i in range(fx.size()-1,-1,-1):
			if elapsed - float(fx[i].time) > float(fx[i].life):
				fx.remove_at(i)

func travel(world, position: Vector2, move: Vector2, sprint: bool, dash: bool, riding: bool = false) -> void:
	sprinting = sprint
	var d := move.length()
	if d < 0.01 or d > 35.0:
		stride = -1
		sprinting = false
		return
	var dir := move/d
	distance += d
	stride = -1 if riding else floori(distance*4.0/STEP_PIXELS)%8
	if dash and (_dash_echoes.is_empty() or elapsed-float(_dash_echoes.back().time)>0.028):
		_dash_echoes.append({"time":elapsed,"life":0.15,"pos":position,"dir":dir})
	var step_dist := STEP_PIXELS * (1.25 if riding else 1.0)
	var foot := floori(distance/step_dist)
	if _last_foot == foot:
		return
	_last_foot = foot
	if world == null or world.in_interior or (riding and world.ranch.flying):
		return
	var side := 1 if foot%2==0 else -1
	var at := position-dir*(6.0 if riding else 3.0)
	var tile: Vector2i = world.world_to_tile(at)
	var surface: String = world.get_tile_type(tile.x,tile.y)
	if surface in ["wood_floor","bridge"]:
		return
	var snowy := TimeManager.get_season()=="winter" and surface in ["grass","savanna_grass","forest_floor"]
	if snowy and not riding:
		world.atmosphere.add_track(at,dir,side)
	var rain := TimeManager.is_raining()
	if not sprint and not dash and not rain and not snowy and not riding:
		return
	var tint := Color("#e0c188") if riding else Color("#f3d287")
	if rain:
		tint = Color("#aeebff")
	elif snowy:
		tint = Color("#fafcff")
	var puffs := 5 if dash else (4 if riding and sprint else (2 if riding else 3))
	for i in puffs:
		var speed := _rng.randf_range(12,32) if riding else _rng.randf_range(10,28)
		var spread := Vector2(_rng.randf_range(-8,8), _rng.randf_range(-2,2)) if riding else Vector2(_rng.randf_range(-4,4),0)
		var velocity := -dir.rotated(_rng.randf_range(-1.1,1.1))*speed + Vector2(0,-_rng.randf_range(10,30))
		_foot_fx.append({"time":elapsed,"life":_rng.randf_range(0.18,0.36),"pos":at+spread,"v":velocity,"col":tint})

func draw_trail(canvas: Node2D) -> void:
	for echo in _dash_echoes:
		var fade := 1.0 - (elapsed-float(echo.time))/float(echo.life)
		for i in [-1,0,1]:
			var p: Vector2 = echo.pos - canvas.global_position + Vector2(0,-14+i*6)
			canvas.draw_line(p-echo.dir*(6+i*3),p+echo.dir*6,Color(0.86,0.98,1,0.65*fade),1.5)
	for fx in _foot_fx:
		var t := elapsed - float(fx.time)
		var alpha := 1.0-t/float(fx.life)
		var p: Vector2 = fx.pos - canvas.global_position + fx.v*t + Vector2(0,70*t*t)
		var col: Color = fx.col
		col.a = 0.78*alpha
		canvas.draw_rect(Rect2(p.round(),Vector2.ONE*ceilf(3*alpha)),col)

func pose(item: String, facing: Vector2, charge: float, dash: float, hurt: bool) -> Dictionary:
	var name := action
	var u := progress
	var dir := focus
	if charge>=0:
		name = "charge"
		u = minf(1.0, charge/0.30)
		dir = facing
	elif name.is_empty():
		dir = facing
	elif not held_id.is_empty():
		item = held_id
	return {"id":item, "time":elapsed, "step":stride, "sprint":sprinting,
		"dash":dash, "hurt":hurt, "action":name, "progress":u, "aim":dir}
