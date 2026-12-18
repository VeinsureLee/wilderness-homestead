extends Node2D

var farm
var data: Dictionary
var target := Vector2.ZERO
var aim := Vector2.ZERO
var cooldown := 0.0
var rethink := 0.0
var walking := false
var mirror := false
var state := "ROAM_GRAZE"
var phase := 0.0

func setup(owner_farm, pet: Dictionary, start: Vector2) -> void:
	farm = owner_farm
	data = pet
	global_position = start
	target = start
	aim = start

func _process(delta: float) -> void:
	if GameManager.ui_modal_open or TimeManager.paused or not GameManager.in_game or is_queued_for_deletion():
		return
	if farm.w.in_interior:
		hide()
		return
	var c: Dictionary = ItemDB.animals[data.id]
	var wild_night := TimeManager.is_night()
	var helper: bool = c.category=="helper"
	var outside: bool = not wild_night and farm.yards[data.home].pasture and TimeManager.weather=="sunny" and TimeManager.get_season()!="winter"
	state = "ROAM_GRAZE" if outside else ("SLEEP" if wild_night else "SEEK_TROUGH")
	if helper:
		state = "FOLLOW_ASSIST" if data.mode=="follow" else "GUARD_PATROL"
	if data.injury>0:
		state = "SLEEP"
	phase += delta
	rethink -= delta
	cooldown -= delta
	if rethink<=0:
		rethink = randf_range(1.4,3.6)
		var radius := 94.0 if outside else 31.0
		if data.id=="dog" and helper and data.mode=="home":
			radius = 260.0
		aim = target+Vector2.RIGHT.rotated(randf()*TAU)*randf_range(18,radius)
		if data.id=="duck" and outside:
			var t: Vector2i = farm.tile(data.home)
			for j in 12:
				var p := t+Vector2i(randi_range(-3,3),randi_range(-3,3))
				if farm.w.get_tile_type(p.x,p.y)=="water":
					aim = farm.w.tile_to_world_center(p)
					break
	if data.mode=="stay":
		aim = target
	if data.mode=="follow":
		aim = target+Vector2(-24,15)
		if global_position.distance_to(target)>285:
			global_position = target
	if state=="SLEEP":
		aim = target
	if data.id=="owl" and data.mode=="follow":
		global_position = target+Vector2(-15,-32)
		aim = global_position
	if data.state=="DOMESTICATED" and data.injury==0 and (helper or data.id=="goose"):
		assist()
	var step := aim-global_position
	walking = step.length()>7
	if walking:
		mirror = step.x<0
		var speed := 158.0 if helper else 27.0
		var dest := global_position.move_toward(aim,speed*delta)
		var t: Vector2i = farm.w.world_to_tile(dest)
		if data.id=="owl" or farm.w.is_circle_walkable(dest,5) or (data.id=="duck" and farm.w.get_tile_type(t.x,t.y)=="water"):
			global_position = dest
		else:
			aim = global_position
	queue_redraw()

func assist() -> void:
	if data.id in ["cat","badger"]:
		return
	var owl: bool = data.id=="owl"
	if data.id=="dog" or owl:
		if data.mode=="follow" and cooldown<=0:
			for drop in get_tree().get_nodes_in_group("pasture_pickups"):
				if not is_instance_valid(drop) or drop.is_queued_for_deletion() or drop._age<0.35:
					continue
				if not owl and not (drop.item_id.ends_with("hide") or drop.item_id.ends_with("meat") or drop.item_id in ["pork","beef","venison","mutton","poultry","fur"]):
					continue
				if drop.global_position.distance_to(target)<192 and drop.global_position.distance_to(target)>20:
					drop.global_position = target
					cooldown = 0.45
					break
	for mob in get_tree().get_nodes_in_group("creatures"):
		if not mob.visible or mob.is_queued_for_deletion() or mob.global_position.distance_to(target)>340:
			continue
		var hostile: bool = mob.behavior in ["hostile","boar","slime"] or mob._provoked
		if owl and hostile and (TimeManager.is_night() or data.mode=="follow"):
			mob.highlight = 0.5
		if data.id=="goose" and hostile and TimeManager.is_night() and cooldown<=0:
			farm.say("鹅群警报！有野兽靠近禽舍。")
			SfxManager.play("error")
			cooldown = 16
		if data.id=="dog":
			var hunt: bool = data.mode=="follow" and mob.creature_id in ["deer","wild_rabbit"]
			if hostile or hunt:
				aim = mob.global_position
				var d := global_position.distance_to(aim)
				if hunt and d<85:
					mob.hounded = 1.5
				if d<36 and cooldown<=0 and hostile:
					mob.take_damage(12,global_position.direction_to(aim))
					cooldown = 1.1
				return

func _draw() -> void:
	var scale_by := 0.6 if data.age<3 else 1.0
	var frame := int(phase*6)%2 if walking else 0
	var tex: Texture2D = ArtDB.animals[data.id+str(frame)]
	if data.id!="owl" or data.mode!="follow":
		draw_set_transform(Vector2.ZERO,0,Vector2(1,0.35))
		draw_circle(Vector2.ZERO,10*scale_by,Color("#311e3544"))
	draw_set_transform(Vector2.ZERO,0,Vector2(-scale_by if mirror else scale_by,scale_by))
	draw_texture(tex,Vector2(-24,-36))
	draw_set_transform(Vector2.ZERO)
	var symbol := ""
	if state=="SLEEP":
		symbol = "z"
	if data.state=="TAMING":
		symbol = "%d%%"%int(100*data.progress/data.days)
	if data.injury>0:
		symbol = "+"
	if symbol!="":
		draw_string(ThemeDB.fallback_font,Vector2(-5,-30),symbol,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#fff1b1"))
