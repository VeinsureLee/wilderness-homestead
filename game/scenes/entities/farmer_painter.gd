extends RefCounted
## Shared pixel rig. All poses use a foot pivot. Right-facing joints are mirrored for left.
const TOPS := ["sea", "berry", "leaf", "sun"]
const STRIDE := [0, 0.72, 1.0, 0.72, 0, -0.72, -1.0, -0.72]
const LIFT := [0, 0, 0, 0, 0, 2, 3, 2]
const BOUNCE := [1, 1, 0, 0, 1, 1, 0, 0]
const REST := Vector2(0,-18)
var atlas: Dictionary
var _canvas: CanvasItem
var _base := Transform2D.IDENTITY
var _color: Color
var _face: String
var _skin: int
var _shirt: String
var _pants: String
var _boots: String
var _ring: String
var _hand: Vector2
var _grip := 0.0
var _tool_tip := Vector2.ZERO

func _init(sprites: Dictionary) -> void:
	atlas = sprites

func _part(id: String, at: Vector2, tint: Color = Color.WHITE) -> void:
	_canvas.draw_texture(atlas[id], at.round(), _color * tint)

func _slot(eq: Dictionary, slot: String, fallback := "") -> String:
	var item = eq.get(slot)
	if item is Dictionary:
		return String(item.get("id",fallback))
	return fallback

func _leg(x: float, lift: float, side_stride: float, far: bool) -> void:
	var tint := Color("#c6b4bd") if far else Color.WHITE
	var foot := Vector2(roundf(x+side_stride), -6-lift)
	var hip := Vector2(x, -13)
	var knee := hip.lerp(foot,0.48) + Vector2(lift*0.63 if _face=="right" else 0.0,0)
	_canvas.draw_line(hip,knee,Color("#32233b")*tint*_color,5)
	_canvas.draw_line(knee,foot+Vector2(0,2),Color("#32233b")*tint*_color,4)
	_part("leg_"+_pants,knee-Vector2(3,3),tint)
	_part("boot_"+_boots+"_"+_face,foot-Vector2(3,0),tint)

func _riding_legs(body: Vector2, mount_id: String, side: bool, _back: bool) -> void:
	var spread := 9.2 if mount_id == "ox" else (5.8 if mount_id == "falcon" else 7.6)
	var trim_col := Color("#e9c46a")
	if side:
		# 侧面骑姿：近侧腿屈膝前踩马镫，自然贴合坐骑腹侧鞍毯（鞍垫已由 MountPainter 分层绘制）
		var hip := body + Vector2(0.0, -12.0)
		var knee := body + Vector2(5.5, -8.5)
		var foot := body + Vector2(4.0, -1.5)
		_canvas.draw_line(hip, knee, Color("#32233b") * _color, 5.2)
		_canvas.draw_line(knee, foot, Color("#32233b") * _color, 4.2)
		_part("leg_" + _pants, knee - Vector2(3, 3))
		_part("boot_" + _boots + "_right", foot - Vector2(3, 1))
		# 垂挂镫皮与金属马镫
		if mount_id != "falcon":
			_canvas.draw_line(hip + Vector2(1, 0), foot + Vector2(0, 1.5), Color("#4a2d1b") * _color, 1.2)
			_canvas.draw_rect(Rect2(foot + Vector2(-1.5, 2.0), Vector2(4.5, 2.0)), trim_col * _color)
	else:
		# 正面/背面骑姿：双腿自然分跨坐骑两侧
		for s in [-1.0, 1.0]:
			var hip := body + Vector2(s * 3.0, -12)
			var knee := body + Vector2(s * spread, -8.5)
			var foot := body + Vector2(s * (spread + 0.8), -2.5)
			_canvas.draw_line(hip, knee, Color("#32233b") * _color, 4.8)
			_canvas.draw_line(knee, foot, Color("#32233b") * _color, 3.8)
			_part("leg_" + _pants, knee - Vector2(3, 3))
			_part("boot_" + _boots + "_" + _face, foot - Vector2(3, 1))

func _arm(from: Vector2, end: Vector2, far: bool, show_hand: bool = true) -> void:
	var shade := Color("#c7b4bf") if far else Color.WHITE
	var elbow := from.lerp(end,0.47).round()
	_canvas.draw_line(from,end,Color("#392338")*_color*shade,4.0)
	_canvas.draw_line(from,end,Color("#cb8051")*_color*shade,2.0)
	_part("sleeve_"+_shirt,elbow-Vector2(3,4),shade)
	if show_hand:
		_part("hand_%d" % _skin, end-Vector2(3,3),shade)

func _draw_hand() -> void:
	_part("hand_%d" % _skin, _hand-Vector2(3,3))
	if not _ring.is_empty():
		var c := Color(String(ItemDB.get_item(_ring).get("visual_color","#fff2c2")))
		_canvas.draw_rect(Rect2(_hand.round(),Vector2(2,2)), c*_color)
		_canvas.draw_rect(Rect2(_hand.round(),Vector2.ONE), Color.WHITE*_color)

func _swing_arc(aim: Vector2, progress: float, weapon: bool) -> void:
	if progress < 0.17 or progress > 0.75:
		return
	var u := clampf((progress-0.17)/0.42,0.0,1.0)
	var length := (1.7 if weapon else 0.95) * (1.0-smoothstep(0.48,0.75,progress))
	var radius := 35.0 if weapon else 28.0
	var end := aim.angle() + lerpf(-1.12,1.02,u)
	var origin := Vector2(0,-14)
	for i in 10:
		var k := float(i)/10
		var a := end-length*(1.0-k)
		var col := Color(1.0,0.93,0.65,k*0.84)*_color
		var p := origin+Vector2.from_angle(a)*radius
		var q := origin+Vector2.from_angle(a+length*0.11)*radius
		_canvas.draw_line(p,q,col,1.0+2.2*k)

func _pose_hand(id: String, kind: String, body: Vector2, swing: float, action: String, u: float, aim: Vector2) -> void:
	var side := _face=="right"
	_hand = body + Vector2(8,-12)
	_grip = 0.28
	if side:
		_hand.x = body.x + (4.0 if id.is_empty() else 9.0) - swing*3.0
	else:
		_hand.y += swing*2.0
	if kind in ["axe","pickaxe","hoe","sickle","weapon","fishing_rod","torch"]:
		_hand.x += 2
		_grip = 0.4 if kind!="torch" else 0.2
	if kind=="watering_can":
		_grip = 0.03
	if kind=="bow":
		_grip = 0.12
	match action:
		"axe","pickaxe","hoe","sickle","weapon","charge":
			var raise := smoothstep(0.0,0.15,u)
			var strike := smoothstep(0.14,0.42,u)
			var relax := smoothstep(0.53,1.0,u)
			if action=="charge":
				raise = u
				strike = 0.0
				relax = 0.0
			var high := Vector2(7,-29)
			var target := Vector2(0,-15)+aim*13
			var angle := aim.angle()+PI*0.5
			if _face=="up":
				angle = 0.0
			elif _face=="down":
				angle = 2.68
				target.x = 6
			if id=="wood_spear":
				high = Vector2(4,-17)
				angle = aim.angle()+PI*0.5
				target += aim*4
			if kind=="weapon" and id!="wood_spear":
				target = Vector2(0,-15)+aim.rotated((strike-0.55)*1.8)*13
				angle += (strike-0.55)*1.9
			_hand = _hand.lerp(_hand.lerp(high,raise).lerp(target,strike),1-relax)
			_grip = lerpf(_grip,lerpf(lerpf(_grip,-0.55,raise),angle,strike),1-relax)
		"watering_can","refill":
			var tilt := smoothstep(0.0,0.32,u)*(1.0-smoothstep(0.62,1.0,u))
			_hand += Vector2(2,-4 if action=="watering_can" else 5)*tilt
			_grip = (0.65 if action=="watering_can" else -0.27)*tilt
		"bow":
			_hand = Vector2(0,-17) + aim*(11.0-4.0*sin(u*PI))
			_grip = aim.angle()
		"plant","pick","place","eat","punch","whistle":
			var at := Vector2(6,-5)+aim*5
			if action=="eat":
				at = Vector2(5,-23)
			elif action=="whistle":
				at = Vector2(3,-25) + Vector2(sin(u*TAU*3.0)*1.0, -absf(sin(u*PI))*2.0)
			elif action=="punch":
				at = REST+aim*15
			_hand = _hand.lerp(at,sin(u*PI))
		"cast","float","bite","reel":
			_hand = Vector2(7,-16)
			var angled := aim.angle()+PI*0.5
			if action=="cast":
				_grip = lerpf(-0.55,angled,smoothstep(0,0.65,u))
			elif action=="reel":
				_grip = lerpf(angled,-0.45,smoothstep(0,0.82,u))
			else:
				_grip = angled-0.22
	_hand = _hand.round()

func _held(id: String, kind: String, action: String, u: float, time: float, aim: Vector2) -> void:
	if id.is_empty() or action in ["pick","place","plant","punch"]:
		return
	var tool: Texture2D = atlas.get("tool_"+id)
	if kind=="sickle":
		tool = ArtDB.kitchen["tool_sickle"]
	if tool == null:
		var tex := ArtDB.get_item_icon(id)
		if tex != null:
			var d := 12 if action=="eat" else 14
			_canvas.draw_texture_rect(tex,Rect2(_hand-Vector2(d/2,d/2),Vector2(d,d)),false,_color)
		return
	var pivot := Vector2(12,21)
	if kind=="watering_can":
		pivot = Vector2(3,9)
	elif kind=="bow":
		pivot = Vector2(12,15)
	elif kind=="fishing_rod":
		pivot = Vector2(11,23)
	var local := Transform2D(_grip,_hand)
	_canvas.draw_set_transform_matrix(_base*local)
	_canvas.draw_texture(tool,-pivot,_color)
	if kind=="torch":
		_canvas.draw_texture_rect(ArtDB.valley["fire_%d" % (floori(time*12)%8)], Rect2(-6,-26,12,16),false,_color)
	_canvas.draw_set_transform_matrix(_base)
	_tool_tip = local * (Vector2(18,1)-pivot)
	if action=="watering_can" and u>0.24 and u<0.88:
		var spout := local * (Vector2(25,6)-pivot)
		for j in 8:
			var v := fmod(u*3.2+j*0.128,1.0)
			var to := Vector2(0,-4)+aim*30+Vector2(j%3*3-4,4)
			var pos := spout.lerp(to,v)-Vector2(0,6*sin(PI*v))
			_canvas.draw_rect(Rect2(pos.round(),Vector2(2,3)),Color("#b1f6ff")*_color)

func paint(canvas: CanvasItem, origin: Vector2, direction: String, equipment: Dictionary, look: Dictionary, scale: float, tint: Color, pose: Dictionary) -> Vector2:
	_canvas = canvas
	_color = tint
	_face = "right" if direction=="left" else direction
	var mirror := -1.0 if direction=="left" else 1.0
	_base = Transform2D(0,Vector2(scale*mirror,scale),0.0,origin.round())
	_canvas.draw_set_transform_matrix(_base)
	_skin = int(look.skin)
	_shirt = _slot(equipment,"shirt",TOPS[int(look.shirt)])
	_pants = _slot(equipment,"pants","plain")
	_boots = _slot(equipment,"boots","plain")
	_ring = _slot(equipment,"ring")
	var hat := _slot(equipment,"hat")
	var cloak := _slot(equipment,"cloak")
	var elapsed := float(pose.get("time",0.0))
	var riding := String(pose.get("riding",""))
	var mounted := not riding.is_empty()
	var step := -1 if mounted else int(pose.get("step",-1))
	var running := bool(pose.get("sprint",false))
	var ride_moving := bool(pose.get("ride_moving",false))
	var dash := float(pose.get("dash",0.0))
	var u := float(pose.get("progress",0.0))
	var action := String(pose.get("action",""))
	var id := String(pose.get("id",""))
	var kind := String(ItemDB.get_item(id).get("tool_type",""))
	var aim: Vector2 = pose.get("aim",Vector2.DOWN)
	aim.x *= mirror
	var side := _face=="right"
	var back := _face=="up"
	var swing := 0.0 if mounted else (float(STRIDE[step]) if step>=0 else 0.0)
	var jump := 0.0 if mounted else (float(BOUNCE[step]) * (2 if running else 1) if step>=0 else 0.0)
	var lean := 2.0 if running else 0.0
	if mounted:
		lean = (2.8 if (running or riding=="falcon") else (1.4 if ride_moving else 0.5))
	var crouch := 0.0
	if action in ["plant","pick","place","refill"]:
		crouch = 4.0*sin(u*PI)
		lean += crouch*0.65
	elif action in ["axe","pickaxe","hoe","sickle","weapon","punch"]:
		crouch = 2.0*sin(u*PI)
		lean += crouch
	elif action=="charge":
		crouch = u*2.0
	elif action=="whistle":
		crouch = -1.5*sin(u*PI)
	if dash>0.0:
		lean += 4
		crouch += 4
	var body := Vector2(lean if side else 0.0,crouch-jump).round()
	var breath := 1 if (step==-1 and not ride_moving and sin(elapsed*3.15)>0.32) else 0
	var head := body + Vector2(1 if side and (running or (mounted and ride_moving)) else 0, -40-breath)
	var blink := int(fmod(elapsed+0.4,3.71)<0.11 or pose.get("hurt",false))
	var hair_key := "hair_%s_%d_%d" % [_face,int(look.style),int(look.hair)]
	if not mounted:
		_part("foot_shadow",Vector2(-12,-5))
	var cloak_sway := sin(elapsed * 9.0) * (3.2 if running else 1.8) if (mounted and ride_moving) else roundf(swing*1.4)
	var tail := body + Vector2(-10 - (4 if side else 0) - cloak_sway,-22)
	if not cloak.is_empty() and not back:
		_part("mantle_"+cloak,tail)
	if mounted:
		_riding_legs(body, riding, side, back)
	else:
		var feet := 5.0 if running else 3.0
		for i in [-1,1]:
			var lift := float(LIFT[(step+(4 if i<0 else 0))%8]) if step>=0 else 0.0
			if running:
				lift *= 1.5
			if not side:
				lift += maxf(0,-swing*i)*1.5
			_leg(i*(1.0 if side else 3.0),lift,swing*i*feet if side else 0.0,i<0 and side)
	_pose_hand(id,kind,body,swing,action,u,aim)
	var far_hand := body+Vector2(-8,-12-swing*2)
	if side:
		far_hand = body+Vector2(2+swing*5,-13)
	if mounted and action.is_empty():
		var rein_bob := sin(elapsed * (11.0 if running else 7.0)) * (1.2 if ride_moving else 0.3)
		if side:
			_hand = (body + Vector2(9.5, -14.0 + rein_bob)).round()
			far_hand = (body + Vector2(8.0, -15.0 + rein_bob)).round()
		else:
			_hand = (body + Vector2(6.0, -13.0 + rein_bob)).round()
			far_hand = (body + Vector2(-6.0, -13.0 + rein_bob)).round()
		# 绘制手握的皮质缰绳精确连接至坐骑笼头衔铁
		var rein_col := Color("#4e2d1a") * _color
		if pose.has("bridle_local") and (side or not back):
			var br: Vector2 = pose["bridle_local"]
			if side:
				_canvas.draw_line(_hand, br, rein_col, 1.45)
				_canvas.draw_line(far_hand, br + Vector2(0, -1), rein_col, 1.2)
			else:
				_canvas.draw_line(_hand, br + Vector2(4.0, 0.0), rein_col, 1.3)
				_canvas.draw_line(far_hand, br + Vector2(-4.0, 0.0), rein_col, 1.3)
		elif side:
			var bridle := body + Vector2(18.0 if riding == "horse" else 16.0, -11.0)
			_canvas.draw_line(_hand, bridle, rein_col, 1.4)
			_canvas.draw_line(far_hand, bridle + Vector2(0, -1), rein_col, 1.2)
		elif not back:
			_canvas.draw_line(_hand, body + Vector2(8.0, -5.0), rein_col, 1.3)
			_canvas.draw_line(far_hand, body + Vector2(-8.0, -5.0), rein_col, 1.3)
	elif action in ["bow","charge","cast","float","bite","reel"]:
		far_hand = _hand+Vector2(-4,2)
	_arm(body+Vector2(-5,-20),far_hand,true)
	if back:
		_arm(body+Vector2(5,-20),_hand,false)
		if not (mounted and action.is_empty()):
			_held(id,kind,action,u,elapsed,aim)
	_part("coat_%s_%s" % [_shirt,_face],body+Vector2(-8,-24))
	if back and not cloak.is_empty():
		_part("mantle_"+cloak,tail)
	_part("face_%s_%d_%d" % [_face,_skin,blink],head+Vector2(-12,0))
	_part(hair_key,head+Vector2(-12,0))
	if not hat.is_empty():
		_part(hat+"_"+_face,head+Vector2(-14,-3))
	if not back:
		_arm(body+Vector2(2 if side else 5,-19),_hand,false,false)
		if not (mounted and action.is_empty()):
			_held(id,kind,action,u,elapsed,aim)
		_draw_hand()
	elif not _ring.is_empty():
		_draw_hand()
	if action in ["axe","pickaxe","hoe","sickle","weapon"] and id!="wood_spear":
		_swing_arc(aim,u,kind=="weapon")
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	_canvas = null
	return _base * _tool_tip
