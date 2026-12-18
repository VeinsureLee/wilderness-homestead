extends RefCounted
## Short, interruptible fishing action. Only an actual catch grants an item.
const CAST_TIME := 0.42
const BITE_WINDOW := 1.75
const REEL_TIME := 0.36
var state := ""
var target := Vector2.ZERO
var aim := Vector2.RIGHT
var _timer := 0.0
var _start := Vector2.ZERO
var _biting_after := 0.0
var _caught := false
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func cancel() -> void:
	state = ""
	_caught = false

func press(world, player, tile: Vector2i) -> void:
	if state in ["reel","cast"]:
		return
	if state in ["float","bite"]:
		_caught = state=="bite"
		state = "reel"
		_timer = 0.0
		SfxManager.play("water")
		return
	var slot = GameManager.get_selected_item()
	if GameManager.is_tool_broken(slot):
		SfxManager.play("error")
		EventBus.toast_requested.emit("木鱼竿已破损，请先在【铁砧修补台】修补！", Color("#ef5350"))
		return
	if world.in_interior or world.get_tile_type(tile.x,tile.y)!="water":
		EventBus.toast_requested.emit("朝向河流或池塘的水面抛竿。", Color("#ffcc80"))
		return
	var spot: Vector2 = world.tile_to_world_center(tile)
	if spot.distance_to(player.global_position) > 5.0*WorldGenerator.TILE_SIZE:
		EventBus.toast_requested.emit("水面太远了，走近些再抛竿。", Color("#ffcc80"))
		return
	# Refuse casts through solid scenery. Water itself is a valid flight path.
	var from: Vector2i = world.world_to_tile(player.global_position)
	for k in range(1,10):
		var t: Vector2i = world.world_to_tile(player.global_position.lerp(spot,k*0.1))
		if t != from and world.get_tile_type(t.x,t.y)!="water" and world.is_tile_blocked(t.x,t.y):
			EventBus.toast_requested.emit("有障碍挡住了鱼线，换个位置试试。", Color("#ffcc80"))
			return
	_start = player.global_position
	target = spot
	aim = _start.direction_to(spot)
	player.facing = aim
	state = "cast"
	_caught = false
	_timer = 0.0
	_biting_after = _rng.randf_range(1.55,3.65)
	SfxManager.play("swing")

func tick(delta: float, world, player) -> void:
	if state.is_empty():
		return
	var slot = GameManager.get_selected_item()
	if slot == null or slot.id!="fishing_rod" or world.in_interior or _start.distance_to(player.global_position)>10.0:
		cancel()
		return
	_timer += delta
	match state:
		"cast":
			if _timer>=CAST_TIME:
				_timer = 0.0
				state = "float"
				SfxManager.play("water")
		"float":
			if _timer>=_biting_after:
				state = "bite"
				_timer = 0.0
				SfxManager.play("pickup")
		"bite":
			if _timer>=BITE_WINDOW:
				state = "reel"
				_timer = 0.0
				EventBus.toast_requested.emit("鱼跑了，下次看准鱼漂下沉再收竿。",Color("#ffcc80"))
		"reel":
			if _timer>=REEL_TIME:
				if _caught:
					var leftover := GameManager.add_item("stream_fish",1)
					if leftover>0:
						world.spawn_dropped_item(player.global_position,"stream_fish",leftover,false)
					GameManager.damage_tool_in_slot(GameManager.selected_slot,1)
					SfxManager.play("pickup")
					EventBus.floating_text_requested.emit(player.global_position+Vector2(0,-43),"溪鱼 +1",Color("#93f7ef"))
				cancel()

func prompt() -> String:
	match state:
		"cast": return "抛竿中…"
		"float": return "等待鱼漂下沉  ·  移动取消"
		"bite": return "鱼上钩了！按左键收竿"
		"reel": return "收线中…"
	return "[左键] 朝水面抛竿，鱼漂下沉时再按一次"

func update_pose(pose: Dictionary) -> void:
	pose.action = state
	pose.aim = aim
	pose.progress = minf(1.0, _timer/(CAST_TIME if state=="cast" else REEL_TIME))

func draw_line_and_float(canvas: Node2D, tip: Vector2) -> void:
	var landing := target-canvas.global_position
	var end := landing
	var u := clampf(_timer/CAST_TIME,0,1)
	if state=="cast":
		end = tip.lerp(landing,u) - Vector2(0,38*sin(PI*u))
	elif state=="reel":
		u = clampf(_timer/REEL_TIME,0,1)
		end = landing.lerp(tip,u) - Vector2(0,22*sin(PI*u))
	else:
		var phase := floori(_timer*12)%8
		end.y += (3+sin(_timer*24)*2) if state=="bite" else sin(_timer*5)
		canvas.draw_texture(ArtDB.valley["ripple_%d" % phase],landing-Vector2(14,5))
		if state=="bite":
			canvas.draw_circle(landing+Vector2(0,-24),7,Color("#542b35"))
			canvas.draw_rect(Rect2(landing+Vector2(-1,-29),Vector2(2,6)),Color("#ffdc62"))
			canvas.draw_rect(Rect2(landing+Vector2(-1,-22),Vector2(2,2)),Color("#fff184"))
	var last := tip
	for i in range(1,10):
		var k := i/9.0
		var next := tip.lerp(end,k)+Vector2(0,4*sin(k*PI))
		canvas.draw_line(last,next,Color("#fff6d4c0"),0.8)
		last = next
	canvas.draw_rect(Rect2(end.round()-Vector2(2,5),Vector2(4,6)),Color("#471f35"))
	canvas.draw_rect(Rect2(end.round()-Vector2(1,4),Vector2(2,3)),Color("#ff452d"))
	canvas.draw_rect(Rect2(end.round()-Vector2(1,1),Vector2(2,2)),Color.WHITE)
	if state=="reel" and _caught:
		canvas.draw_texture(ArtDB.get_item_icon("stream_fish"),end-Vector2(12,0))
