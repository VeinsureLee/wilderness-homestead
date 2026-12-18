extends "res://tests/harvest_ui_check.gd"
var db
var farm
var ui
var preview := false

func setup() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280,720)
	root.get_node("SfxManager").muted = true
	gm = root.get_node("GameManager")
	db = root.get_node("ItemDB")
	tm = root.get_node("TimeManager")
	gm.reset_player_state()
	gm.in_game = true
	gm.gold = 20000
	tm.load_state({"day":34,"weather":"sunny","time_of_day":0.23})
	tm.paused = false
	game.title_screen.hide()
	game.hud.show()
	world = game.world
	world.show()
	world.start_world(12345,{})
	world.player._camera.reset_smoothing()
	world.player._camera.force_update_scroll()
	farm = world.ranch
	ui = game.pasture
	for x in range(89,104):
		for y in range(92,101):
			var sp = world._split_tile(x,y)
			var ch = world._ensure_chunk(sp[0],sp[1])
			if ch.props.erase("%d,%d"%[sp[2],sp[3]]):
				world._remove_view(Vector2i(x,y),"prop")
			world.set_outdoor_tile_type(x,y,"grass")
	for x in range(90,93):
		for y in range(95,98):
			world.set_outdoor_tile_type(x,y,"water")
	for row in [["coop",93,95],["barn",96,93],["kennel",99,94],["stable",101,96],["pigpen",93,99],["hutch",98,99]]:
		check(world.place_structure(row[1],row[2],row[0]),"build "+row[0])
		farm.yards["%d,%d"%[row[1],row[2]]].auto = false

func hit(k: String) -> void:
	await settle()
	check(ui._regions.has(k),"UI target "+k)
	if ui._regions.has(k):
		click(ui._origin()+ui._regions[k].get_center())
	await settle()

func snap(k: String) -> void:
	if not preview:
		return
	var dir := "res://../docs/animal-preview/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for i in 8:
		await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir+k+".png")==OK,k)

func next_day(n:=1) -> void:
	for i in n:
		tm.day += 1
		world.on_new_day(tm.day,false,tm.get_season())

func run() -> void:
	setup()
	await settle()
	var art = root.get_node("ArtDB")
	check(db.animals.size()==28,"species count")
	for id in db.animals:
		var c: Dictionary = db.animals[id]
		check(art.animals.has(id+"0") and art.animals.has(id+"1"),"art "+id)
		for k in c.preferred+c.produce+c.drops:
			check(db.items.has(k.get_slice(":",0)),"linked item "+k)
		if c.zone!="":
			var mob = load("res://scenes/entities/creature.gd").new()
			world.ysort_root.add_child(mob)
			mob.setup(id,world.player.global_position+Vector2(40,0))
			tm.time_of_day = 0.8 if c.period=="night" else 0.23
			mob._physics_process(0.01)
			check(mob.visible and mob.hp==c.hp,"spawn "+id)
			mob.queue_free()
	tm.time_of_day=0.23
	game.container_shop_modal.open_shop()
	await settle()
	key(KEY_V)
	await hit("buy")
	check(farm.herd.size()==1 and gm.gold==19850,"buy hen")
	await snap("market")
	await hit("tab/guide")
	await snap("guide")
	key(KEY_ESCAPE)
	for id in ["duck","goose","cow","sheep","pig","dog","cat","horse"]:
		check(farm.buy(id),"buy "+id)
	check(not world.dismantle_structure(93,95),"occupied building protected")
	gm.add_item("wheat",2)
	check(farm.feed(farm.herd.a1,"wheat"),"feed favorite")
	check(not farm.feed(farm.herd.a1,"wheat") and gm.count_item("wheat")==1,"no double feed")
	next_day(4)
	check(farm.herd.a1.clock==4,"four days")
	farm.collect("93,95")
	farm.collect("96,93")
	check(gm.count_item("egg")==4 and gm.count_item("duck_egg")==2 and gm.count_item("goose_egg")==1,"egg cycles")
	check(gm.count_item("cow_dung")==8 and gm.count_item("milk")==4,"cow cycles")
	check(gm.count_item("duck_down")==1 and gm.count_item("goose_down")==1,"down cycles")
	world.till_tile(97,96)
	check(world.fertilize(97,96,"wet_dung") and world.get_fertility(97,96)==62 and world.get_tile_type(97,96)=="tilled_wet","wet manure")
	game.hud._toast_box.hide()
	game.hud._hover_panel.modulate.a=0
	world._floating_texts.clear()
	farm._process(0.4)
	await settle()
	await snap("pasture")
	world.player._interact_with_structure(Vector2i(96,93),{"id":"barn"})
	await hit("graze")
	check(not farm.yards["96,93"].pasture,"barn toggle")
	key(KEY_ESCAPE)
	next_day()
	check(farm.herd.a4.clock==4,"missed feed pauses")
	check(world.place_structure(95,95,"silo") and world.place_structure(96,95,"trough") and world.place_structure(98,95,"collector"),"automation")
	gm.add_item("fiber",30)
	farm.deposit("95,95",30)
	next_day()
	check(farm.herd.a4.clock==5 and farm.yards["95,95"].feed==27,"automated feed")
	check(farm.yards["98,95"].goods.size()>0,"automated output")
	farm.requested.emit("home","98,95")
	await snap("collector")
	key(KEY_ESCAPE)
	gm.add_item("owl_egg")
	check(farm.hatch("99,94","owl_egg"),"owl hatch starts")
	var owl = farm.herd.a10
	next_day(3)
	check(owl.state=="DOMESTICATED","owl hatch complete")
	farm.command(owl,"follow")
	check(farm.follower("owl"),"follow")
	farm.injure(farm.herd.a7,100)
	check(farm.herd.a7.injury==2,"hurt dog")
	next_day(2)
	check(farm.herd.a7.hp==75 and farm.herd.a7.injury==0,"dog heals")
	var horse = farm.herd.a9
	gm.add_item("horse_saddle")
	farm.equip(horse,"horse_saddle")
	check(farm.mount(horse.uid) and farm.ride_id()=="horse" and horse.bag.size()==4,"saddle")
	await snap("ride")
	key(KEY_R)
	check(not farm.flying and farm.riding=="","dismount")
	gm.add_item("falcon_egg")
	check(farm.hatch("101,96","falcon_egg"),"falcon egg")
	next_day(4)
	var falcon = farm.herd.a11
	check(falcon.age==0 and falcon.state=="DOMESTICATED","juvenile")
	next_day()
	check(falcon.age==0,"no progress without food")
	gm.add_item("raw_meat",3)
	for i in 3:
		farm.feed(falcon,"raw_meat")
		next_day()
	gm.add_item("falcon_saddle")
	farm.equip(falcon,"falcon_saddle")
	check(farm.mount(falcon.uid) and farm.flying,"falcon flight")
	world.player.global_position = farm.pos("91,96")
	check(not farm.mount(falcon.uid) and farm.flying,"reject lake landing")
	world.player.global_position = farm.pos("96,96")
	check(farm.mount(falcon.uid) and not farm.flying,"safe landing")
	var before: Dictionary = JSON.parse_string(JSON.stringify(farm.snapshot()))
	var data = JSON.parse_string(JSON.stringify({"world":world.serialize_world_deltas(),"time":tm.serialize(),"player":gm.serialize_player()}))
	world.start_world(12345,data)
	var after: Dictionary = JSON.parse_string(JSON.stringify(farm.snapshot()))
	for k in before:
		check(after[k]==before[k],"save roundtrip "+k)
	key(KEY_V)
	await hit("pick/a9")
	await snap("command")
	key(KEY_ESCAPE)
	await settle()
	var goat = load("res://scenes/entities/creature.gd").new()
	world.ysort_root.add_child(goat)
	goat.setup("wild_goat",world.player.global_position+Vector2(24,0))
	gm.add_item("lead")
	gm.add_item("lettuce")
	key(KEY_F)
	check(farm.herd.has("a12") and farm.herd.a12.state=="TAMING","capture goat")
	farm.yards["95,95"].feed=30
	next_day(3)
	check(farm.herd.has("a12") and farm.herd.a12.id=="goat","goat domesticated")
	var box = [{"id":"egg","count":2},{"id":"honey","count":1}]
	check(not gm.same_stack(box[0],{"id":"egg","age":11,"count":1}),"separate aged food")
	for i in 12:
		farm.age_food(box,1.0)
	check(box[0].id=="spoiled" and box[0].count==2 and box[1].id=="honey","preservation")
	gm.in_game = false
	game.queue_free()
	await process_frame
	print("Animal checks finished. Failures: ",failures)
	quit(failures)
