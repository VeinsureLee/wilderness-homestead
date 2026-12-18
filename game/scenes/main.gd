extends Node
## 根场景调度器：串联世界层、常驻 HUD、行囊纸娃娃制作、木箱/烹饪锅/商店、标点大地图、暂停菜单与标题界面

var world: MainWorld
var ui_layer: CanvasLayer
var hud: HUDOverlay
var inv_modal: InventoryCraftModal
var container_shop_modal: ContainerShopModals
var map_pause_modal: MapAndPauseModals
var title_screen: TitleScreen
var pasture := preload("res://scenes/ui/pasture.gd").new()
var cookbook := preload("res://scenes/ui/cookbook.gd").new()
var almanac := preload("res://scenes/ui/crop_almanac.gd").new()
var transition := preload("res://scenes/ui/transition_overlay.gd").new()

func _ready() -> void:
	world = MainWorld.new()
	world.name = "MainWorld"
	world.visible = false
	add_child(world)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	hud = HUDOverlay.new()
	hud.visible = false
	ui_layer.add_child(hud)

	inv_modal = InventoryCraftModal.new()
	ui_layer.add_child(inv_modal)

	container_shop_modal = ContainerShopModals.new()
	ui_layer.add_child(container_shop_modal)

	map_pause_modal = MapAndPauseModals.new()
	map_pause_modal.request_return_to_title.connect(_return_to_title)
	map_pause_modal.request_load_slot.connect(_on_load_game)
	ui_layer.add_child(map_pause_modal)

	ui_layer.add_child(almanac)
	container_shop_modal.seed_info_requested.connect(almanac.open_modal)
	almanac.closed.connect(container_shop_modal.resume_shop)

	ui_layer.add_child(pasture)
	world.ranch.requested.connect(func(tab: String, key: String):
		_close_all_modals()
		pasture.open_modal(world.ranch,tab,key)
	)
	ui_layer.add_child(cookbook)
	cookbook.closed.connect(container_shop_modal.resume_kitchen)
	EventBus.open_recipe_requested.connect(_read_recipe)

	title_screen = TitleScreen.new()
	title_screen.start_new_game_requested.connect(_on_start_new_game)
	title_screen.load_game_requested.connect(_on_load_game)
	ui_layer.add_child(title_screen)

	ui_layer.add_child(transition)

	EventBus.open_chest_requested.connect(func(cdata: Dictionary):
		_close_all_modals()
		container_shop_modal.open_chest(cdata)
	)
	EventBus.open_cookpot_requested.connect(func(pdata: Dictionary):
		_close_all_modals()
		container_shop_modal.open_cookpot(pdata)
	)
	EventBus.open_furnace_requested.connect(func(fdata: Dictionary):
		_close_all_modals()
		container_shop_modal.open_furnace(fdata)
	)
	EventBus.open_repair_requested.connect(func():
		_close_all_modals()
		container_shop_modal.open_repair()
	)
	EventBus.open_shipping_bin_requested.connect(func():
		_close_all_modals()
		container_shop_modal.open_shipping_bin()
	)
	EventBus.open_shop_requested.connect(func():
		_close_all_modals()
		container_shop_modal.open_shop()
	)
	EventBus.close_all_modals_requested.connect(_close_all_modals)

func _read_recipe(station: String, target: Dictionary) -> void:
	var contents := []
	if container_shop_modal.visible and container_shop_modal.mode=="cookpot":
		if container_shop_modal._active_struct_data.id==station:
			contents = KitchenRules.ids(container_shop_modal._active_struct_data.slots)
		container_shop_modal.hide()
	else:
		_close_all_modals()
	cookbook.open_modal(station,target,contents)

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.in_game:
		return
	if transition != null and transition.is_active():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_V:
			if pasture.visible:
				pasture.close_modal()
			else:
				var shopping := container_shop_modal.visible and container_shop_modal.mode=="shop"
				world.ranch.requested.emit("shop" if shopping else world.ranch.roster_page(),"")
			get_viewport().set_input_as_handled()
			return
		if not GameManager.ui_modal_open and not TimeManager.paused:
			if event.keycode==KEY_F:
				world.ranch.forage()
				return
			if event.keycode==KEY_R:
				if world.player._pending.is_empty() and not world.player._charging_tool and world.player.fishing.state.is_empty():
					world.ranch.mount(world.ranch.bound)
				return
			if event.keycode==KEY_Q:
				world.player.drop_selected_item(Input.is_key_pressed(KEY_SHIFT))
				get_viewport().set_input_as_handled()
				return
			if event.keycode==KEY_H:
				world.player.quick_heal()
				get_viewport().set_input_as_handled()
				return
			if event.keycode==KEY_J:
				world.player.quick_eat()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("toggle_cookbook"):
		SfxManager.play("ui_click")
		if cookbook.visible:
			cookbook.close_modal()
		elif container_shop_modal.visible and container_shop_modal.mode=="cookpot":
			container_shop_modal.inspect_recipe()
		else:
			_read_recipe("cookpot",{})
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_almanac"):
		SfxManager.play("ui_click")
		if almanac.visible:
			almanac.close_modal()
		elif container_shop_modal.visible and container_shop_modal.mode == "shop":
			container_shop_modal.inspect_seed()
		else:
			var cid := ""
			var fertility := SoilRules.DEFAULT
			if not GameManager.ui_modal_open:
				var tile := world.world_to_tile(world.get_global_mouse_position())
				cid = String(world.get_crop_at(tile.x, tile.y).get("id", ""))
				if world.get_tile_type(tile.x,tile.y) in ["tilled_dry","tilled_wet"]:
					fertility = world.get_fertility(tile.x,tile.y)
			var held = GameManager.get_selected_item()
			if cid.is_empty() and held != null:
				cid = String(ItemDB.get_item(held.id).get("crop_id", ""))
			_close_all_modals()
			almanac.open_modal(cid,"",fertility)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("debug_speed"):
		if TimeManager.speed_multiplier < 2.0:
			TimeManager.speed_multiplier = 5.0
		elif TimeManager.speed_multiplier < 10.0:
			TimeManager.speed_multiplier = 15.0
		else:
			TimeManager.speed_multiplier = 1.0
		EventBus.toast_requested.emit("时间流逝速度已切换为 %.0fx" % TimeManager.speed_multiplier, Color("#80deea"))
		hud.refresh_all()
		return

	if event.is_action_pressed("debug_next_day"):
		if almanac.visible or cookbook.visible or pasture.visible:
			_close_all_modals()
		TimeManager.advance_to_next_morning(false)
		hud.refresh_all()
		return

	if event.is_action_pressed("toggle_inventory"):
		SfxManager.play("ui_click")
		if inv_modal.visible:
			inv_modal.close_modal()
		else:
			_close_all_modals()
			inv_modal.open_modal()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_map"):
		SfxManager.play("ui_click")
		if map_pause_modal.visible and map_pause_modal.mode == "map":
			map_pause_modal.close_modal()
		else:
			_close_all_modals()
			map_pause_modal.open_map()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause_menu"):
		SfxManager.play("ui_click")
		if almanac.visible:
			almanac.close_modal()
		elif cookbook.visible:
			cookbook.close_modal()
		elif _is_any_modal_open():
			_close_all_modals()
		else:
			map_pause_modal.open_pause()
		get_viewport().set_input_as_handled()
		return

func _is_any_modal_open() -> bool:
	return inv_modal.visible or container_shop_modal.visible or map_pause_modal.visible or almanac.visible or cookbook.visible or pasture.visible or (transition != null and transition._dialog_open)

func _close_all_modals() -> void:
	if transition != null:
		transition.cancel_dialog()
	pasture.close_modal()
	cookbook.close_modal()
	almanac.close_modal()
	inv_modal.close_modal()
	container_shop_modal.close_modal()
	map_pause_modal.close_modal()

func _on_start_new_game(seed_val: int, save_slot: int) -> void:
	_close_all_modals()
	GameManager.active_save_slot = save_slot
	GameManager.reset_player_state()
	GameManager.give_starter_items()
	TimeManager.reset_for_new_game()

	title_screen.visible = false
	world.visible = true
	hud.visible = true
	GameManager.in_game = true
	TimeManager.paused = false

	world.start_world(seed_val, {})
	hud.refresh_all()
	SaveManager.save_game(save_slot, true)
	EventBus.toast_requested.emit("欢迎来到荒野小农庄！按住左键可连续采集树枝碎石，按 Tab 穿戴防具或制作工具吧。", Color("#ffe082"))

func _on_load_game(save_slot: int) -> void:
	var data := SaveManager.load_save_data(save_slot)
	if data.is_empty():
		EventBus.toast_requested.emit("读取存档失败！", Color("#ef5350"))
		return
	_close_all_modals()
	GameManager.active_save_slot = save_slot
	GameManager.reset_player_state()

	var meta: Dictionary = data.get("meta", {})
	var seed_val := int(meta.get("seed", 123456))
	TimeManager.load_state(data.get("time", {}))
	GameManager.load_player_dict(data.get("player", {}))

	title_screen.visible = false
	world.visible = true
	hud.visible = true
	GameManager.in_game = true
	TimeManager.paused = false

	world.start_world(seed_val, data)
	hud.refresh_all()
	EventBus.toast_requested.emit("已读取 存档槽 %d（%s 第 %d 天）" % [save_slot, TimeManager.get_season_cn(), TimeManager.get_season_day()], Color("#81c784"))

func _return_to_title() -> void:
	_close_all_modals()
	GameManager.in_game = false
	TimeManager.paused = true
	world.visible = false
	hud.visible = false
	title_screen.refresh_slots()
	title_screen.visible = true
