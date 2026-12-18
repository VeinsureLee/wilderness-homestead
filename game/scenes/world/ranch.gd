extends Node
## 牧场数据独立于视野区块，远处只结算每日账目。
signal requested(page: String, key: String)
const CAP := {"coop":6,"barn":4,"pigpen":4,"hutch":6,"kennel":4,"stable":3}
const EGGS := {"wild_egg":"silkie","water_egg":"duck","owl_egg":"owl","falcon_egg":"falcon","live_bunny":"bunny","piglet":"pig"}
const ACCESSORIES := {"ox":["plow","icebag"],"horse":["shoes"],"falcon":["harness"]}
const MODES := {"home":"留家","follow":"随行","stay":"待命"}
var w
var yards := {}
var herd := {}
var views := {}
var serial := 0
var last_day := 0
var last_weather := ""
var bash_delay := 0.0
var riding := ""
var bound := ""
var flying := false
var height := 0.0
var poison := 0.0
var web := 0.0
var marked := {}
var timer := 0.0
var scan := 0.0
var rice := []
var last_pet := -1
var message := ""
var nests := {}
var exhausted := false

func reset(world, state: Dictionary) -> void:
	w = world
	for v in views.values():
		if is_instance_valid(v):
			v.queue_free()
	views.clear()
	herd = state.get("herd",{}).duplicate(true)
	yards = state.get("yards",{}).duplicate(true)
	serial = int(state.get("serial",0))
	last_day = int(state.get("day",TimeManager.day))
	last_weather = state.get("weather",TimeManager.weather)
	last_pet = int(state.get("pet",-1))
	nests = state.get("nests",{}).duplicate(true)
	bound = state.get("bound","")
	riding = ""
	flying = false
	height = 0.0
	timer = 0.0
	bash_delay = 0.0
	poison = 0.0
	web = 0.0
	rice.clear()
	marked.clear()
	message = ""

func snapshot() -> Dictionary:
	return {"herd":herd,"yards":yards,"day":last_day,"weather":last_weather,"serial":serial,"pet":last_pet,"bound":bound,"nests":nests}.duplicate(true)

func say(s: String) -> bool:
	message = s
	EventBus.toast_requested.emit(s,Color("#ffdf9d"))
	return false

func key_at(t: Vector2i) -> String:
	return "%d,%d"%[t.x,t.y]

func tile(key: String) -> Vector2i:
	return Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))

func pos(key: String) -> Vector2:
	return w.tile_to_world_center(tile(key))

func close_to(key: String, distance := 4.0) -> bool:
	return not w.in_interior and w.player.global_position.distance_to(pos(key))<=distance*32.0

func build(id: String, t: Vector2i) -> void:
	yards[key_at(t)] = {"id":id,"feed":0.0,"pasture":true,"goods":[],"bait":false,"auto":true,"rot":0,"built":TimeManager.day}

func can_remove(key: String) -> bool:
	if not yards.has(key):
		return true
	var y: Dictionary = yards[key]
	if occupancy(key)>0 or not y.goods.is_empty() or y.feed>0 or y.bait or y.rot>0:
		return say("还有动物或物资，请清空后再拆除。")
	yards.erase(key)
	return true

func nearby(key: String, id: String) -> String:
	var best := ""
	var limit := 10.01
	for other in yards:
		if yards[other].id==id:
			var d := tile(key).distance_to(tile(other))
			if d<limit:
				best = other
				limit = d
	return best

func occupancy(key: String) -> int:
	var count := 0
	for a in herd.values():
		if a.home==key:
			count += 1
	return count

func space(key: String, id: String) -> bool:
	if not yards.has(key):
		return false
	var home: String = ItemDB.animals[id].home
	return yards[key].id==home and occupancy(key)<int(CAP.get(home,0)) and (id!="duck" or w._near_water(tile(key).x,tile(key).y))

func vacancy(id: String) -> String:
	for k in yards:
		if space(k,id):
			return k
	return ""

func admit(key: String, id: String, days := 0, young := false, egg := false) -> Dictionary:
	if not space(key,id):
		return {}
	serial += 1
	var uid := "a%d"%serial
	var c: Dictionary = ItemDB.animals[id]
	var a := {"uid":uid,"id":id,"home":key,"age":0 if young else 3,"days":days,"progress":0,
		"state":"TAMING" if days>0 else "DOMESTICATED","egg":egg,"fed":false,"treat":"","clock":0,
		"hp":c.hp,"injury":0,"mode":"home","last_feed":-1,"saddle":false,"gear":"","bag":[],
		"energy":100.0,"born":TimeManager.day,"stay":[0,0],"origin":id}
	a.bag.resize(16 if id=="ox" else (4 if id=="horse" else 0))
	herd[uid] = a
	if c.category=="mount" and bound.is_empty():
		bound = uid
	return a

func buy(id: String) -> bool:
	var c: Dictionary = ItemDB.animals[id]
	var k := vacancy(id)
	if k.is_empty():
		return say("请先建有空位的"+ItemDB.get_item_name(c.home)+("，养鸭须紧邻水边。" if id=="duck" else "。"))
	if c.price<=0 or GameManager.gold<c.price:
		return say("金币不足。")
	admit(k,id)
	GameManager.add_gold(-c.price)
	say(c.name+"已送到"+ItemDB.get_item_name(c.home))
	return true

func hatch(key: String, item: String) -> bool:
	var id: String = EGGS[item]
	if not space(key,id):
		return say("没有对应空位。家鸭需要临水禽舍。")
	if not GameManager.remove_item(item,1):
		return say("缺少"+ItemDB.get_item_name(item))
	var egg := item.ends_with("_egg")
	var days: int = {"silkie":2,"duck":2,"owl":3,"falcon":4,"pig":3,"bunny":1}[id]
	admit(key,id,days,id=="falcon",egg)
	return true

func deposit(key: String, qty: int) -> bool:
	var y: Dictionary = yards[key]
	if qty<0:
		var n := floori(y.feed)
		y.feed -= n-GameManager.add_item("fiber",n)
		if y.feed==0.5:
			y.feed = 0.0
		return true
	var count := mini(qty,GameManager.count_item("fiber"))
	if count<=0 or not GameManager.remove_item("fiber",count):
		return say("割草或收割黄金麦穗可以得到干草。")
	y.feed += count
	return true

func feed(a: Dictionary, id: String) -> bool:
	var c: Dictionary = ItemDB.animals[a.id]
	if a.egg or a.treat!="" or not id in c.preferred:
		return say("请选未喂过的动物和它喜欢的食物。")
	if not GameManager.remove_item(id,1):
		return say("缺少"+ItemDB.get_item_name(id))
	if a.injury>0 and c.category=="mount":
		recover(a)
	else:
		a.treat = id
		a.energy = minf(100.0,a.energy+40.0)
	return true

func recover(a: Dictionary) -> void:
	a.hp = ItemDB.animals[a.id].hp
	a.injury = 0
	a.energy = 100.0

func store_good(key: String, id: String, qty := 1, quality := 0) -> void:
	var goods: Array = yards[key].goods
	for s in goods:
		if s.id==id and s.quality==quality:
			s.count += qty
			return
	goods.append({"id":id,"count":qty,"quality":quality})

func collect(key: String) -> void:
	var goods: Array = yards[key].goods
	for s in goods.duplicate():
		s.count = GameManager.add_item(s.id,int(s.count),{"quality":s.quality})
		if s.count<=0:
			goods.erase(s)
	if not goods.is_empty():
		say("背包已满，剩余物品已保留。")

func release(uid: String, choice: String) -> void:
	if not herd.has(uid):
		return
	var a: Dictionary = herd[uid]
	var c: Dictionary = ItemDB.animals[a.id]
	if c.category!="stock" or a.age<3 or a.state!="DOMESTICATED":
		return
	if choice=="coin":
		GameManager.add_gold(roundi(maxi(100,c.price)*0.6))
	else:
		for entry in c.drops:
			store_good(a.home,entry.get_slice(":",0),int(entry.get_slice(":",1)))
	herd.erase(uid)
	remove_view(uid)

func eat(a: Dictionary, c: Dictionary, graze: bool) -> bool:
	if a.treat!="" or a.egg:
		return true
	if c.category!="stock":
		return a.state=="DOMESTICATED" and a.age>=3
	if graze:
		return true
	var y: Dictionary = yards[a.home]
	var feeder := nearby(a.home,"trough")
	var silo := nearby(feeder,"silo") if feeder!="" else ""
	var available: float = y.feed
	if silo!="":
		available += yards[silo].feed
	if available<c.feed:
		return false
	var local := minf(y.feed,c.feed)
	y.feed -= local
	if local<c.feed:
		yards[silo].feed -= c.feed-local
	return true

func daily(day: int) -> void:
	rice.clear()
	while last_day<day:
		var season := TimeManager.season_on(last_day)
		var grazing := last_weather=="sunny" and season!="winter"
		last_day += 1
		for key in yards:
			var yard: Dictionary = yards[key]
			if yard.bait:
				store_good(key,"live_bunny")
				yard.bait = false
			if yard.rot>0:
				store_good(key,"spoiled",yard.rot)
				yard.rot = 0
			if yard.id=="hive" and season!="winter" and (last_day-int(yard.built))%2==0:
				store_good(key,"honey")
		for uid in herd.keys():
			var a: Dictionary = herd[uid]
			var c: Dictionary = ItemDB.animals[a.id]
			if c.tame_to!="":
				c = ItemDB.animals[c.tame_to]
			var y: Dictionary = yards[a.home]
			if a.injury>0:
				if c.category!="mount":
					a.injury -= 1
					if a.injury<=0:
						recover(a)
				continue
			var pasture: bool = grazing and y.pasture
			a.fed = eat(a,c,pasture)
			if not a.fed:
				continue
			var favorite: bool = a.treat!=""
			a.treat = ""
			if a.state=="TAMING":
				a.progress += 1
				if a.progress>=a.days:
					a.state = "DOMESTICATED"
					a.egg = false
					a.id = c.animal_id
					recover(a)
					say(c.name+"已完成驯化或孵化！")
				continue
			if a.age<3:
				a.age += 1
				continue
			var output := nearby(a.home,"collector")
			if output=="":
				output = a.home
			if c.manure!="":
				store_good(output,c.manure,2 if a.id=="cow" else 1)
			if c.category=="helper" and a.mode=="home":
				if a.id=="badger":
					clean_edges(a.home)
				if randf()<0.32:
					store_good(output,{"dog":"bone","cat":"feather","badger":"copper_ore","owl":"worm"}[a.id])
			if c.category!="stock":
				continue
			a.clock += 1
			if a.id=="duck" and pasture:
				rice.append(tile(a.home))
			for product in c.produce:
				if int(a.clock)%int(product.get_slice(":",1))!=0 or (a.id=="pig" and not pasture):
					continue
				var id: String = product.get_slice(":",0)
				var q := 0
				if ItemDB.get_item(id).get("animal_product",false):
					q = SoilRules.grade(80 if favorite else 50,randi_range(0,99))
				store_good(output,id,randi_range(1,2) if id in ["wool","truffle"] else 1,q)
			var chance := 0.25 if a.id=="bunny" else (0.10 if a.id=="pig" else 0.05)
			if y.auto and randf()<chance and space(a.home,a.id):
				admit(a.home,a.id,0,true)
		age_containers()
	last_weather = TimeManager.weather

func paddy_bonus(t: Vector2i) -> bool:
	for origin in rice:
		if origin.distance_to(t)<=5:
			return true
	return false

func clean_edges(key: String) -> void:
	var origin := tile(key)
	for dx in range(-4,5):
		for dy in range(-4,5):
			var t := origin+Vector2i(dx,dy)
			var prop: Dictionary = w.get_prop_at(t.x,t.y)
			if prop.get("type","") in ["grass_tuft","pebble_pile"]:
				var sp = w._split_tile(t.x,t.y)
				var chunk = w._ensure_chunk(sp[0],sp[1])
				chunk.props.erase("%d,%d"%[sp[2],sp[3]])
				chunk.dirty = true
				w._remove_view(t,"prop")
				store_good(key,"worm")
				return

func age_food(slots: Array, amount: float) -> void:
	for i in slots.size():
		var s = slots[i]
		if s==null:
			continue
		var d := ItemDB.get_item(s.id)
		if d.get("category")!="food" or s.id in ["honey","jerky","kimchi"] or s.id.begins_with("pickl"):
			continue
		s["age"] = float(s.get("age",0))+amount
		if s.age>=12:
			slots[i] = {"id":"spoiled","count":s.count}

func age_containers() -> void:
	for a in herd.values():
		if a.id=="ox" or a.id=="horse":
			age_food(a.bag,0.5 if a.gear=="icebag" else 1.0)
	for ck in w.chunks:
		var chunk: Dictionary = w.chunks[ck]
		for sk in chunk.structures:
			var box: Dictionary = chunk.structures[sk]
			if box.id!="chest":
				continue
			var at := tile(ck)*16+tile(sk)
			var rate := 1.0
			for a in herd.values():
				if a.id=="cat" and a.state=="DOMESTICATED" and tile(a.home).distance_to(at)<=8:
					rate = 0.75
			age_food(box.get("inventory",[]),rate)
			chunk.dirty = true

func command(a: Dictionary, mode: String) -> void:
	if a.state!="DOMESTICATED" or a.injury>0 or a.id=="cat" or w.in_interior:
		say("请在室外指挥健康的随行伙伴。狸花猫只留家。")
		return
	if mode=="follow":
		for other in herd.values():
			if other.mode=="follow":
				other.mode = "home"
				remove_view(other.uid)
	a.mode = mode
	remove_view(a.uid)
	a.stay = [w.player.global_position.x,w.player.global_position.y]

func pet(a: Dictionary) -> void:
	if last_pet==TimeManager.day or not close_to(a.home,6):
		say("每天靠近狸花猫可抚摸一次。")
		return
	last_pet = TimeManager.day
	GameManager.apply_food_buff("cat_rest",TimeManager.DAY_DURATION*0.5)
	say("呼噜呼噜！半天内饱食消耗减少 15%。")

func follower(id: String) -> bool:
	for a in herd.values():
		if a.id==id and a.mode=="follow" and a.injury<=0:
			return true
	return false

func equip(a: Dictionary, gear: String) -> void:
	if a.uid==riding:
		say("请先下骑。")
		return
	if not GameManager.remove_item(gear,1):
		say("按 Tab 制作"+ItemDB.get_item_name(gear))
		return
	if gear==a.id+"_saddle":
		a.saddle = true
	else:
		if a.gear!="":
			store_good(a.home,a.gear)
		a.gear = gear

func mount(uid: String) -> bool:
	if riding!="":
		if flying and not w.is_circle_walkable(w.player.global_position,8.5):
			return say("下方有障碍，飞到空地再按 R 降落。")
		stop_ride()
		return true
	if w.in_interior or not herd.has(uid):
		return say("请在室外按 V 选择坐骑。")
	var a: Dictionary = herd[uid]
	if a.state!="DOMESTICATED" or a.age<3 or a.injury>0 or not a.saddle:
		return say("需要已成年、健康并装好鞍具的坐骑。")
	if a.id=="falcon" and a.energy<15:
		return say("巨隼需要休息或喂肉。")
	bound = uid
	riding = uid
	flying = a.id=="falcon"
	remove_view(uid)
	return true

func stop_ride() -> void:
	riding = ""
	flying = false
	height = 0
	w.player._camera.zoom = Vector2.ONE*1.75
	w.player.z_index = 0

func mount_speed() -> float:
	if riding=="":
		return 1.0
	var a: Dictionary = herd[riding]
	return ItemDB.animals[a.id].speed+(0.15 if a.gear=="shoes" else 0.0)

func ride_id() -> String:
	return "" if riding=="" else herd[riding].id

func injure(a: Dictionary, damage: int) -> void:
	if a.injury>0 or a.id in ["cat","owl"]:
		return
	a.hp = maxi(0,int(a.hp)-damage)
	if a.hp<=0:
		a.mode = "home"
		a.injury = 2
		if a.uid==riding:
			stop_ride()
			w.player.global_position = w.safe_standing_position(w.player.global_position)
		say(ItemDB.animals[a.id].name+"需要休养，可用绷带恢复。")

func closest_mob():
	var target = null
	var reach := 150.0 if GameManager.count_item("whistle")>0 else 110.0
	var best := reach
	var point: Vector2 = w.player.get_global_mouse_position()
	for m in get_tree().get_nodes_in_group("creatures"):
		if not m.visible or m.is_queued_for_deletion() or not ItemDB.animals.has(m.creature_id):
			continue
		var d: float = m.global_position.distance_to(w.player.global_position)
		if d>reach or (d>110 and m.creature_id not in ["dog","horse","badger","cat","bison"]):
			continue
		var rank: float = minf(100.0,m.global_position.distance_to(point))*0.7+d*0.3
		if rank<best:
			best = rank
			target = m
	return target

func roster_page() -> String:
	for a in herd.values():
		if ItemDB.animals[a.id].home in ["kennel","stable"]:
			return "team"
	return "guide" if herd.is_empty() else "stock"

func forage() -> void:
	if w.in_interior or flying:
		return
	var m = closest_mob()
	if m!=null:
		var id: String = m.creature_id
		var cfg: Dictionary = ItemDB.animals[id]
		var target: String = cfg.tame_to if cfg.tame_to!="" else id
		if id=="bee":
			if not m.looted:
				m.looted = true
				give("honey")
				m.anger()
			return
		if id=="oak_boar" and m.cub and GameManager.count_item("lead")==0:
			m.cub = false
			give("piglet")
			m.anger()
			return
		if id=="wild_rabbit":
			say("在草原放活捕笼并用生菜或胡萝卜做饵，次日取回活兔。")
			return
		if id in ["oak_boar","wild_goat","bison","dog","horse","badger","cat"]:
			var home := vacancy(target)
			if home=="":
				say("需要有空位的"+ItemDB.get_item_name(cfg.home))
				return
			var rope := id in ["oak_boar","wild_goat"]
			if rope and GameManager.count_item("lead")==0:
				say("需要套绳和合适的诱饵。")
				return
			var food := ""
			for candidate in cfg.preferred:
				if GameManager.count_item(candidate)>0:
					food = candidate
					break
			if food=="":
				say("请带上"+KitchenRules.names(cfg.preferred)+"中的一种。")
				return
			var a := admit(home,target,cfg.days)
			a.origin = id
			a.id = id
			a.treat = food
			GameManager.remove_item(food)
			if rope:
				GameManager.remove_item("lead")
			m.queue_free()
			say(cfg.name+"已送回农场，需要喂养 %d 天。"%cfg.days)
			return
	for k in nests:
		if close_to(k,2.5) and int(nests[k].day)<=TimeManager.day:
			give(nests[k].id)
			nests[k].day = TimeManager.day+5
			return
	say("靠近动物按 F 投喂或拾取巢蛋。按 V 查看驯养要求。")

func give(id: String) -> void:
	if GameManager.add_item(id)>0:
		w.spawn_dropped_item(w.player.global_position,id,1)
	say("获得"+ItemDB.get_item_name(id))

func place_nest(zone: String, t: Vector2i) -> void:
	var key := key_at(t)
	if nests.has(key):
		return
	var id := {"grassland":"wild_egg","deep_forest":"owl_egg","rocky_mine":"falcon_egg"}.get(zone,"") as String
	if w._near_water(t.x,t.y) and zone!="rocky_mine":
		id = "water_egg"
	if id!="":
		nests[key] = {"id":id,"day":0}

func remove_view(uid: String) -> void:
	if views.has(uid):
		views[uid].queue_free()
		views.erase(uid)

func _process(delta: float) -> void:
	if not GameManager.in_game or w==null or w.player==null or GameManager.ui_modal_open or TimeManager.paused:
		return
	if w.in_interior:
		if riding!="":
			stop_ride()
		for uid in views.keys():
			remove_view(uid)
		return
	if poison>0:
		var n := ceili(poison)
		poison = maxf(0,poison-delta)
		if n>ceili(poison):
			w.player.take_damage(1,Vector2.ZERO,true)
	web = maxf(0,web-delta)
	if flying:
		height = move_toward(height,48,delta*95)
		w.player._camera.zoom = Vector2.ONE*lerpf(1.75,1.24,height/48)
		w.player.z_index = 15
		var a: Dictionary = herd[riding]
		a.energy = maxf(0,a.energy-delta*(1.6 if a.gear=="harness" else 2.0))
		if a.energy<=0:
			stop_ride()
			w.player.global_position = w.safe_standing_position(w.player.global_position)
			say("巨隼体力耗尽，已在附近空地降落。")
	bash_delay = maxf(0,bash_delay-delta)
	timer -= delta
	if timer>0:
		return
	timer = 0.25
	for a in herd.values():
		if a.id=="falcon" and a.uid!=riding:
			a.energy = minf(100,a.energy+1)
		var home := pos(a.home)
		if a.mode=="follow":
			home = w.player.global_position
		if a.mode=="stay":
			home = Vector2(a.stay[0],a.stay[1])
		if a.uid==riding or a.egg or home.distance_to(w.player.global_position)>800:
			remove_view(a.uid)
			continue
		if not views.has(a.uid):
			var view = preload("res://scenes/entities/domestic.gd").new()
			views[a.uid] = view
			w.ysort_root.add_child(view)
			var angle := int(a.uid.substr(1))*2.39996
			var start := home+Vector2.RIGHT.rotated(angle)*53.0
			view.setup(self,a,w.safe_standing_position(start))
		views[a.uid].target = home
	if riding!="" and ride_id()=="ox":
		var ox: Dictionary = herd[riding]
		if bash_delay<=0 and w.player._sprinting:
			for mob in get_tree().get_nodes_in_group("creatures"):
				if not mob.visible or mob.is_queued_for_deletion() or mob.creature_id not in ["wolf","oak_boar","rock_boar"]:
					continue
				var step: Vector2 = mob.global_position-w.player.global_position
				if step.length()<48 and step.normalized().dot(w.player.facing)>0.35:
					mob.take_damage(ItemDB.animals.ox.power,step.normalized())
					bash_delay = 1
					break
		if ox.gear=="plow" and Input.is_key_pressed(KEY_T):
			var center: Vector2i = w.world_to_tile(w.player.global_position)
			var side := Vector2i.RIGHT if absf(w.player.facing.y)>0.5 else Vector2i.DOWN
			for i in range(-1,2):
				var t := center+side*i
				if w.get_tile_type(t.x,t.y) in ["grass","savanna_grass","forest_floor"]:
					w.till_tile(t.x,t.y,true)
	scan -= 0.25
	if scan<=0:
		scan = 3.0
		marked.clear()
		if follower("badger"):
			var p: Vector2i = w.world_to_tile(w.player.global_position)
			for x in range(p.x-10,p.x+11):
				for y in range(p.y-10,p.y+11):
					var type: String = w.get_prop_at(x,y).get("type","")
					if p.distance_to(Vector2i(x,y))<=10 and ("ore" in type or "rock" in type or "vein" in type):
						marked[Vector2i(x,y)] = true

func draw_overlay(canvas: Node2D) -> void:
	if w.in_interior:
		return
	for k in nests:
		if nests[k].day<=TimeManager.day and close_to(k,18):
			var p := pos(k)
			canvas.draw_texture(ArtDB.animals["nest"],p-Vector2(16,20))
			if close_to(k,2.5):
				canvas.draw_string(ThemeDB.fallback_font,p-Vector2(38,18),"F "+ItemDB.get_item_name(nests[k].id),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#fffad0"))
	for t in marked:
		canvas.draw_arc(w.tile_to_world_center(t),16,0,TAU,20,Color("#ffe471"),2)
	if follower("badger"):
		canvas.draw_arc(w.player.global_position,(3-scan)*108,0,TAU,60,Color(1,0.8,0.4,scan/4),1)
