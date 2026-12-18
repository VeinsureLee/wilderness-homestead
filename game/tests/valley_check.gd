extends SceneTree
## Run with --headless --path game --script res://tests/valley_check.gd. No slot is written.
var errors := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var gm = root.get_node("GameManager")
	var tm = root.get_node("TimeManager")
	var world = game.world
	root.get_node("SfxManager").muted = true
	gm.reset_player_state()
	gm.in_game = true
	tm.reset_for_new_game()
	tm.paused = false
	world.show()
	world.start_world(12345,{})
	var p = world.player
	check(world.get_tile_type(88,94)=="bridge" and not world.is_tile_blocked(88,94), "bridge")
	check(world.get_tile_type(88,97)=="waterfall" and world.is_tile_blocked(88,97), "waterfall")
	check(not world.can_place_structure(88,97,"wood_floor"), "waterfall construction")
	var gen = world.generator.get_script()
	for seed_val in [1,12435,999999]:
		var a = gen.new(seed_val)
		var b = gen.new(seed_val)
		for cy in range(12):
			for cx in range(12):
				var data = a.generate_chunk(cx,cy)
				check(data.tiles==b.generate_chunk(cx,cy).tiles,"seed reproducibility")
				for index in data.props:
					var xy = index.split(",")
					var t = data.tiles[int(xy[1])*16+int(xy[0])]
					check(t not in ["water","waterfall","bridge","cliff"],"blocked resource")
	p.global_position = world.tile_to_world_center(Vector2i(94,98))
	gm.inventory[0] = gm.make_item_instance("stone_axe",1)
	var target = world.tile_to_world_center(Vector2i(93,98))
	p._perform_primary_action(target)
	check(world.get_prop_at(93,98).hp==100,"early strike")
	p._update_strike(0.2)
	check(world.get_prop_at(93,98).hp==75 and gm.inventory[0].durability==44,"axe contact")
	p._action_cooldown = 0.0
	p._perform_primary_action(target)
	gm.set_selected_slot(1)
	p._update_strike(0.2)
	check(world.get_prop_at(93,98).hp==75,"slot change")
	gm.set_selected_slot(0)
	p.global_position = world.tile_to_world_center(Vector2i(96,96))
	for id in ["stone_hoe","watering_can"]:
		gm.inventory[0] = gm.make_item_instance(id,1)
		p._action_cooldown = 0.0
		p._perform_primary_action(world.tile_to_world_center(Vector2i(97,96)))
		p._update_strike(0.2)
	check(world.get_tile_type(97,96)=="tilled_wet","till and water")
	gm.inventory[0] = gm.make_item_instance("fishing_rod",1)
	p.global_position = world.tile_to_world_center(Vector2i(88,95))
	var fish = p.fishing
	fish.press(world,p,Vector2i(88,96))
	fish.tick(0.5,world,p)
	check(fish.state=="float","cast")
	fish.tick(4.0,world,p)
	fish.press(world,p,Vector2i(88,96))
	fish.tick(0.4,world,p)
	check(gm.count_item("stream_fish")==1 and gm.inventory[0].durability==44,"catch")
	game.inv_modal.open_modal()
	for button in game.inv_modal._style_buttons.values():
		button.pressed.emit()
	game.inv_modal.close_modal()
	check(gm.appearance=={"hair":1,"skin":1,"style":1,"shirt":1},"wardrobe")
	tm.load_state({"day":31,"time_of_day":0.2})
	gm.inventory[0] = null
	p.global_position = world.tile_to_world_center(Vector2i(100,99))
	p._action_cooldown = 0.0
	p._perform_primary_action(world.tile_to_world_center(Vector2i(100,98)))
	check(p._pending.get("action","")=="gather" and world.has_ripe_apple(100,98,world.get_prop_at(100,98)),"hand gather starts timed animation")
	p._update_strike(0.40)
	check(not world.has_ripe_apple(100,98,world.get_prop_at(100,98)) and not world.harvest_or_pick(100,98),"apple gathered after animation & cooldown")
	var data = JSON.parse_string(JSON.stringify({"player":gm.serialize_player(),"world":world.serialize_world_deltas()}))
	gm.load_player_dict(data.player)
	world.start_world(12345,data)
	check(gm.appearance.hair==1 and world.get_tile_type(97,96)=="tilled_wet","round trip")
	world._set_interior_mode(true,true)
	check(not world.atmosphere.visible, "indoor weather")
	world._set_interior_mode(false,true)
	check(world.atmosphere.visible, "outdoor weather")
	world.start_world(12345,{"world":{},"player":{}})
	p = world.player
	check(world.get_tile_type(88,94)=="grass" and world.serialize_world_deltas().landscape_version==1,"legacy terrain")
	# Check knockback is safely bounded (even if passed a large vector) and hunger cap is 150
	gm.reset_player_state()
	check(gm.max_hunger==150.0 and gm.hunger==150.0 and gm.inventory.size()==32,"raised hunger cap and 32-slot base bag")
	var before_kb: Vector2 = p.global_position
	p.take_damage(5.0, Vector2(245.0, 0.0))
	check(p.global_position.distance_to(before_kb)==0.0,"no instant knockback teleport")
	for _k in 20:
		p._handle_movement(0.05)
	check(p.global_position.distance_to(before_kb)<=64.0,"smooth bounded knockback")
	# Check broken tool retention + repair bench repair + trash destroy
	gm.inventory[0] = gm.make_item_instance("iron_pickaxe", 1)
	gm.inventory[0]["durability"] = 1
	gm.damage_tool_in_slot(0, 1)
	check(gm.inventory[0] != null and gm.is_tool_broken(gm.inventory[0]), "broken tool stays at 0 durability")
	gm.add_item("iron_ingot", 2)
	gm.add_item("wood", 2)
	check(gm.repair_inventory_slot(0) and not gm.is_tool_broken(gm.inventory[0]) and int(gm.inventory[0]["durability"]) == int(root.get_node("ItemDB").get_item("iron_pickaxe").get("durability", 0)), "repair restores tool to full durability")
	gm.inventory[5] = gm.make_item_instance("fiber", 4)
	check(gm.destroy_inventory_slot(5) and gm.inventory[5] == null, "trash destroys slot")
	# Check Q drop does not immediately re-pickup at player feet
	gm.inventory[0] = gm.make_item_instance("stone", 3)
	gm.set_selected_slot(0)
	var before_drops: int = get_nodes_in_group("pasture_pickups").size()
	p.drop_selected_item(false)
	var after_nodes: Array = get_nodes_in_group("pasture_pickups")
	check(gm.count_item("stone") == 2 and after_nodes.size() == before_drops + 1, "drop_selected_item spawns dropped item")
	var dropped = after_nodes[after_nodes.size() - 1]
	dropped.global_position = p.global_position
	dropped._process(0.5)
	check(dropped._must_leave_first and gm.count_item("stone") == 2, "dropped item does not immediately vacuum back")
	# Check quick heal (H) and quick eat (J) from non-selected slots
	gm.inventory[10] = gm.make_item_instance("herb_salve", 1)
	gm.inventory[11] = gm.make_item_instance("cooked_meat", 1)
	gm.hp = 50.0
	gm.hunger = 60.0
	p.quick_heal()
	check(gm.hp > 50.0 and gm.inventory[10] == null, "quick_heal consumes salve from backpack")
	p.quick_eat()
	check(gm.hunger > 60.0 and gm.inventory[11] == null, "quick_eat consumes food from backpack")
	# Check eating food while standing next to workbench is not hijacked
	var wb_tile: Vector2i = world.world_to_tile(p.global_position) + Vector2i(1, 0)
	world.place_structure(wb_tile.x, wb_tile.y, "workbench")
	gm.inventory[0] = gm.make_item_instance("berry", 2)
	gm.set_selected_slot(0)
	gm.hunger = 80.0
	p._perform_context_interact()
	check(gm.count_item("berry") == 1 and gm.hunger > 80.0, "holding food near workbench eats instead of being blocked")
	game.queue_free()
	await process_frame
	print("Valley checks finished. Failures: ",errors)
	quit(errors)
