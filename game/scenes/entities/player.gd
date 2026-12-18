extends CharacterBody2D
## 主角控制器 v0.4：
## - 按住左键连续动作 + 高阶锄头/水壶按住蓄力大范围（1×3 / 2×3 / 3×3 / 5×5）开垦与浇水
## - 三级自动洒水器（3×3 / 4×4 / 5×5）放置与悬停蓝色覆盖网格预览
## - 推门进出温馨农舍木屋（14×12 独立恒温明亮室内空间）、石制熔炉交互、四阶镐子采矿判定
## - 四方向纸娃娃 + 6 部位穿戴 + 手持物品挥动、Space 闪避、弓箭连射

const TILE_SIZE := WorldGenerator.TILE_SIZE
const BASE_SPEED := 4.5 * TILE_SIZE
const SPRINT_SPEED := 6.3 * TILE_SIZE
const DASH_SPEED := 12.2 * TILE_SIZE
const INTERACT_TILES := 2.2

var respawn_position: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.DOWN

var _camera: Camera2D
var _torch_light: PointLight2D
var _rim_light: PointLight2D

var _holding_primary: bool = false
var _charging_tool: bool = false
var _charge_timer: float = 0.0
var _charge_ready_pinged: bool = false

var _action_cooldown: float = 0.0
var _salve_cooldown: float = 0.0
var _dash_timer: float = 0.0
var _dash_cooldown: float = 0.0
var _dash_dir: Vector2 = Vector2.DOWN
var _knockback_vel: Vector2 = Vector2.ZERO
var _sneaking: bool = false
var _hunger_warned: bool = false

var _invuln_timer: float = 0.0
var _shelter_timer: float = 0.0
var _darkness_timer: float = 0.0
var _darkness_tick: float = 0.0
var _dark_warned: bool = false
var _dark_strike_flash: float = 0.0

var _cold_timer: float = 0.0
var _cold_tick: float = 0.0
var _cold_warned: bool = false
var _heat_warned: bool = false

var motion := preload("res://scenes/entities/farmer_motion.gd").new()
var fishing := preload("res://scenes/entities/fishing_action.gd").new()
var _pending := {}
var _sprinting := false
var _hurt_flash: float = 0.0
var _nearby_stations := {"hand": true, "workbench": false, "campfire": false, "cookpot": false, "furnace": false}
var _station_poll: float = 0.0
var _last_hover_sig: String = ""

func _ready() -> void:
	name = "Player"
	add_to_group("player")

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	col.shape = circle
	add_child(col)

	_camera = Camera2D.new()
	_camera.zoom = Vector2(1.75, 1.75)
	configure_camera_bounds(false)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 9.0
	add_child(_camera)

	_rim_light = PointLight2D.new()
	_rim_light.texture = ArtDB.get_light_texture()
	_rim_light.texture_scale = 0.72
	_rim_light.energy = 0.05
	_rim_light.color = Color(0.75, 0.82, 1.0, 1.0)
	_rim_light.position = Vector2(0, -12)
	add_child(_rim_light)

	_torch_light = PointLight2D.new()
	_torch_light.texture = ArtDB.get_light_texture()
	_torch_light.energy = 1.3
	_torch_light.color = Color(1.0, 0.80, 0.45, 1.0)
	_torch_light.position = Vector2(0, -14)
	_torch_light.enabled = false
	add_child(_torch_light)

	EventBus.equipment_changed.connect(func(): queue_redraw())
	EventBus.interior_changed.connect(func(_indoors: bool): _reset_motion())
	EventBus.hotbar_selection_changed.connect(func(_idx: int):
		if not fishing.state.is_empty():
			fishing.cancel()
	)

func _reset_motion() -> void:
	motion.reset()
	fishing.cancel()
	_pending = {}
	_holding_primary = false
	_charging_tool = false
	_dash_timer = 0.0
	_knockback_vel = Vector2.ZERO
	queue_redraw()

func configure_camera_bounds(indoor: bool) -> void:
	if _camera == null:
		return
	if indoor:
		_camera.limit_left = -280
		_camera.limit_top = -180
		_camera.limit_right = MainWorld.INTERIOR_W * TILE_SIZE + 280
		_camera.limit_bottom = MainWorld.INTERIOR_H * TILE_SIZE + 180
	else:
		_camera.limit_left = 0
		_camera.limit_top = 0
		_camera.limit_right = WorldGenerator.WORLD_TILES_X * TILE_SIZE
		_camera.limit_bottom = WorldGenerator.WORLD_TILES_Y * TILE_SIZE

var _clear_target: Dictionary = {}
var _clear_until := 0

func _request_clear_crop(click: Vector2) -> void:
	var world = GameManager.world_node
	if world == null or world.in_interior or not _pending.is_empty() or not fishing.state.is_empty():
		return
	var t := get_target_tile(click)
	var crop: Dictionary = world.get_crop_at(t.x, t.y)
	if crop.is_empty() or t != world.world_to_tile(click):
		return
	var now := Time.get_ticks_msec()
	if now < _clear_until and is_same(_clear_target, crop):
		_clear_target = {}
		_clear_until = 0
		if world.clear_crop(t.x, t.y):
			motion.play("pick", facing, 0.3)
		return
	_clear_target = crop
	_clear_until = now + 3000
	var result := "，并收回藤架" if crop.get("trellis", false) else ""
	EventBus.toast_requested.emit("再按一次 Ctrl + 右键清除%s%s。未成熟的作物不会返还种子。" % [ItemDB.get_crop(crop.id).name, result], Color("#ffcf82"))

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.in_game or TimeManager.paused or GameManager.ui_modal_open:
		_holding_primary = false
		_charging_tool = false
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_8:
			_charging_tool = false
			GameManager.set_selected_slot(event.keycode - KEY_1)
			return

	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		_holding_primary = false
		return
	if event.is_action_pressed("dodge"):
		_try_start_dodge()
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _can_start_aoe_charge():
					_charging_tool = true
					_charge_timer = 0.0
					_charge_ready_pinged = false
					_holding_primary = false
				else:
					_holding_primary = true
					_perform_primary_action()
			else:
				if _charging_tool:
					_release_aoe_charge()
				_holding_primary = false
		elif event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_charging_tool = false
				GameManager.set_selected_slot(GameManager.selected_slot - 1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_charging_tool = false
				GameManager.set_selected_slot(GameManager.selected_slot + 1)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				if event.ctrl_pressed:
					_request_clear_crop(get_canvas_transform().affine_inverse() * event.position)
				else:
					_perform_context_interact()

	if event.is_action_pressed("interact"):
		_perform_context_interact()

func _physics_process(delta: float) -> void:
	if not GameManager.in_game or TimeManager.paused:
		_holding_primary = false
		_charging_tool = false
		return

	_rim_light.energy = 0.02 if GameManager.world_node.in_interior else lerpf(0.02, 0.28, TimeManager.night_weight())
	_action_cooldown = maxf(0.0, _action_cooldown - delta)
	_salve_cooldown = maxf(0.0, _salve_cooldown - delta)
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_shelter_timer = maxf(0.0, _shelter_timer - delta)
	_dark_strike_flash = maxf(0.0, _dark_strike_flash - delta)
	if not GameManager.ui_modal_open:
		motion.advance(delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)

	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or GameManager.ui_modal_open:
		if _charging_tool and not GameManager.ui_modal_open:
			_release_aoe_charge()
		_charging_tool = false
		_holding_primary = false

	if _charging_tool:
		_charge_timer += delta
		var mpos := get_global_mouse_position()
		if mpos.distance_to(global_position) > 2.0:
			facing = (mpos - global_position).normalized()
		if _charge_timer >= 0.30 and not _charge_ready_pinged:
			_charge_ready_pinged = true
			SfxManager.play("ui_click", 0.04, -4.0)

	if not GameManager.ui_modal_open:
		var last_pos := global_position
		var dashing := _dash_timer > 0.0
		_handle_movement(delta)
		motion.travel(GameManager.world_node,global_position,global_position-last_pos,_sprinting,dashing)
		fishing.tick(delta, GameManager.world_node,self)
		_update_strike(delta)
		if _holding_primary and _action_cooldown <= 0.0 and _dash_timer <= 0.0:
			_perform_primary_action()
		_tick_survival(delta)
		_update_interaction_hint()
		_update_hover_inspection()
	else:
		EventBus.interaction_prompt_changed.emit("")
		_emit_hover("", "", -1.0)

	_station_poll -= delta
	if _station_poll <= 0.0 and GameManager.world_node != null:
		_station_poll = 0.25
		var st: Dictionary = GameManager.world_node.get_nearby_stations(global_position)
		if st != _nearby_stations:
			_nearby_stations = st
			EventBus.nearby_stations_changed.emit(_nearby_stations)

	queue_redraw()

func get_nearby_stations() -> Dictionary:
	return _nearby_stations

# ==================== 蓄力范围农具（铜 1×3 / 铁 2×3 / 金 3×3 / 钻石 5×5） ====================

func _can_start_aoe_charge() -> bool:
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		return false
	var world = GameManager.world_node
	if world == null or world.in_interior or _action_cooldown > 0.0:
		return false
	var slot = GameManager.get_selected_item()
	if slot == null or GameManager.is_tool_broken(slot):
		return false
	var idef := ItemDB.get_item(String(slot["id"]))
	var ttype := String(idef.get("tool_type", ""))
	if not (ttype in ["hoe", "watering_can"]):
		return false
	var area: Array = idef.get("charge_area", [1, 1])
	if int(area[0]) <= 1 and int(area[1]) <= 1:
		return false
	if ttype == "watering_can" and _is_water_nearby(get_target_tile()):
		return false
	return true

func _get_charged_aoe_tiles() -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var tt := get_target_tile()
	var slot = GameManager.get_selected_item()
	if slot == null:
		res.append(tt)
		return res
	var idef := ItemDB.get_item(String(slot["id"]))
	var area: Array = idef.get("charge_area", [1, 1])
	if _charge_timer < 0.30 or (int(area[0]) <= 1 and int(area[1]) <= 1):
		res.append(tt)
		return res

	var forward_len := int(area[0])
	var side_w := int(area[1])

	# 3x3 或 5x5 对称方阵：以目标格为中心展开
	if forward_len == side_w and (forward_len == 3 or forward_len == 5):
		var half := forward_len / 2
		for dy in range(-half, half + 1):
			for dx in range(-half, half + 1):
				res.append(Vector2i(tt.x + dx, tt.y + dy))
		return res

	# 定向长方形（如 1x3 直线、2x3 矩形）：沿面朝主轴向前展开
	var dname := _get_facing_dir_name()
	var fwd := Vector2i(0, 1)
	var perp := Vector2i(1, 0)
	match dname:
		"up":
			fwd = Vector2i(0, -1)
			perp = Vector2i(1, 0)
		"down":
			fwd = Vector2i(0, 1)
			perp = Vector2i(1, 0)
		"left":
			fwd = Vector2i(-1, 0)
			perp = Vector2i(0, 1)
		"right":
			fwd = Vector2i(1, 0)
			perp = Vector2i(0, 1)

	var w_min := -(side_w / 2)
	var w_max := w_min + side_w - 1
	for f_i in range(forward_len):
		for s_i in range(w_min, w_max + 1):
			res.append(tt + fwd * f_i + perp * s_i)
	return res

func _release_aoe_charge() -> void:
	_charging_tool = false
	var world = GameManager.world_node
	if world == null or world.in_interior:
		return
	var slot = GameManager.get_selected_item()
	if slot == null:
		return
	var idef := ItemDB.get_item(String(slot["id"]))
	var ttype := String(idef.get("tool_type", ""))
	var tiles := _get_charged_aoe_tiles()
	_charge_timer = 0.0
	_action_cooldown = 0.28
	motion.play(ttype,facing,0.28,String(slot.id))
	motion.progress = 0.22 if tiles.size()>1 else 0.0

	var affected := 0
	if ttype == "hoe":
		for t in tiles:
			if world.harvest_or_pick(t.x,t.y,"hoe") or world.till_tile(t.x, t.y, tiles.size() > 1):
				affected += 1
		if affected > 0:
			SfxManager.play("till")
			_spend_hunger(float(idef.get("hunger_cost", 0.8)) * minf(2.0, 1.0 + affected * 0.10))
			GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
	elif ttype == "watering_can":
		var cur_w := int(slot.get("water", 0))
		if cur_w <= 0:
			SfxManager.play("error")
			EventBus.toast_requested.emit("水壶空了！靠近池塘或水边左键装水。", Color("#ffb74d"))
			return
		for t in tiles:
			if cur_w <= 0:
				break
			if world.water_tile(t.x, t.y, true):
				cur_w -= 1
				affected += 1
		if affected > 0:
			slot["water"] = cur_w
			SfxManager.play("water")
			_spend_hunger(float(idef.get("hunger_cost", 0.5)) * minf(1.8, 1.0 + affected * 0.08))
			EventBus.inventory_changed.emit()

func _spend_hunger(base_cost: float) -> void:
	if base_cost <= 0.0:
		return
	var save_ratio := clampf(float(GameManager.get_equip_totals().get("hunger_save", 0.0)), 0.0, 0.75)
	GameManager.modify_stats(0.0, -base_cost * (1.0 - save_ratio * 0.5))

# ==================== 移动、闪避与室内外生存判定 ====================

func _try_start_dodge() -> void:
	if _dash_cooldown > 0.0 or _dash_timer > 0.0:
		return
	if GameManager.hunger < 4.0:
		EventBus.toast_requested.emit("太饿了，没有力气闪避！", Color("#ffb74d"))
		return
	fishing.cancel()
	_pending = {}
	motion.cancel()
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_dir = input_dir.normalized() if input_dir.length_squared() > 0.01 else facing.normalized()
	if _dash_dir.length_squared() < 0.01:
		_dash_dir = Vector2.DOWN
	facing = _dash_dir
	_dash_timer = 0.18
	_dash_cooldown = 1.25
	_invuln_timer = maxf(_invuln_timer, 0.24)
	_spend_hunger(1.0)
	SfxManager.play("dash")
	if GameManager.world_node != null:
		GameManager.world_node.spawn_hit_particles(global_position, Color(0.92, 0.95, 1.0, 0.8), 6)

func _handle_movement(delta: float) -> void:
	var world = GameManager.world_node
	if _knockback_vel.length_squared() > 4.0:
		_apply_slide_step(_knockback_vel * delta, world)
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 680.0 * delta)
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		_sprinting = true
		_apply_slide_step(_dash_dir * DASH_SPEED * delta, world)
		return

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sprinting := Input.is_action_pressed("sprint") and dir.length_squared() > 0.01 and GameManager.hunger > 5.0
	var speed := SPRINT_SPEED if sprinting else BASE_SPEED
	var sneaking := false
	if world!=null:
		var ranch = world.ranch
		speed *= ranch.mount_speed()
		if ranch.web>0:
			speed *= 0.6
		if Input.is_key_pressed(KEY_C) and ranch.riding=="":
			sneaking = true
			speed *= 0.42
	_sneaking = sneaking
	if _charging_tool:
		speed *= 0.45

	var eq_totals := GameManager.get_equip_totals()
	speed *= (1.0 + float(eq_totals.get("speed_bonus", 0.0)))

	if world != null:
		var cur_tile: Vector2i = world.world_to_tile(global_position)
		if world.get_tile_type(cur_tile.x, cur_tile.y) in ["wood_floor", "bridge"]:
			speed *= 1.15

	if dir.length_squared() > 0.001:
		_sprinting = sprinting
		if not _charging_tool:
			facing = dir.normalized()
		if sprinting:
			_spend_hunger((0.09 if world.ranch.ride_id()=="horse" and world.ranch.herd[world.ranch.riding].gear=="shoes" else 0.18) * delta)
		_apply_slide_step(dir.normalized() * speed * delta, world)
	else:
		_sprinting = false

func _apply_slide_step(step: Vector2, world: Variant) -> void:
	if world != null:
		if world.ranch.flying:
			global_position = (global_position+step).clamp(Vector2.ONE*16,Vector2(WorldGenerator.WORLD_TILES_X,WorldGenerator.WORLD_TILES_Y)*TILE_SIZE-Vector2.ONE*16)
			return
		var try_x := global_position + Vector2(step.x, 0.0)
		if world.is_circle_walkable(try_x, 8.5):
			global_position.x = try_x.x
		var try_y := global_position + Vector2(0.0, step.y)
		if world.is_circle_walkable(try_y, 8.5):
			global_position.y = try_y.y

		if world.in_interior:
			global_position.x = clampf(global_position.x, 18.0, MainWorld.INTERIOR_W * TILE_SIZE - 18.0)
			global_position.y = clampf(global_position.y, 18.0, MainWorld.INTERIOR_H * TILE_SIZE - 14.0)
		else:
			global_position.x = clampf(global_position.x, 16.0, WorldGenerator.WORLD_TILES_X * TILE_SIZE - 16.0)
			global_position.y = clampf(global_position.y, 16.0, WorldGenerator.WORLD_TILES_Y * TILE_SIZE - 16.0)
	else:
		global_position += step

func _tick_survival(delta: float) -> void:
	var world = GameManager.world_node
	var inside_house: bool = (world != null and world.in_interior)

	var sim_dt := delta * TimeManager.speed_multiplier
	var eq_totals := GameManager.get_equip_totals()
	var hunger_save := clampf(float(eq_totals.get("hunger_save", 0.0)), 0.0, 0.75)

	var season := TimeManager.get_season()
	var heat_mult := 1.0
	if not inside_house and season == "summer" and TimeManager.get_phase() == "day" and not TimeManager.is_raining():
		if int(eq_totals.get("coolness", 0)) < 20:
			heat_mult = 1.20
			if not _heat_warned:
				_heat_warned = true
				EventBus.toast_requested.emit("夏日炎炎！穿戴草帽/亚麻衫、进木屋避暑或吃冰镇夏瓜可消暑。", Color("#ffb74d"))
		else:
			_heat_warned = false
	else:
		_heat_warned = false

	var drain_rate := (36.0 / TimeManager.DAY_DURATION) * (1.0 - hunger_save) * heat_mult
	GameManager.modify_stats(0.0, -drain_rate * sim_dt)

	if GameManager.hunger <= 25.0:
		if not _hunger_warned:
			_hunger_warned = true
			EventBus.toast_requested.emit("体力/饱食偏低，记得吃点食物补充体力！", Color("#ffcc80"))
	elif GameManager.hunger >= 35.0:
		_hunger_warned = false

	if GameManager.hunger <= 0.0:
		take_damage(2.0 * delta, Vector2.ZERO, true)
		if GameManager.hp <= 0.0:
			return

	var holding_lit_torch := false
	var sel = GameManager.get_selected_item()
	if sel != null and sel.get("id", "") == "torch":
		var left := float(sel.get("burn_left", 150.0)) - delta
		sel["burn_left"] = left
		if left <= 0.0:
			GameManager.inventory[GameManager.selected_slot] = null
			EventBus.inventory_changed.emit()
			EventBus.toast_requested.emit("手中的火把燃尽了！", Color("#ffb74d"))
		else:
			holding_lit_torch = true

	var equip_glow := float(eq_totals.get("glow_radius", 0.0))
	if GameManager.world_node.ranch.follower("owl"):
		equip_glow += 2.5
	if inside_house:
		_torch_light.enabled = false
		_cold_timer = 0.0
		_darkness_timer = 0.0
		return

	if holding_lit_torch or equip_glow > 0.0:
		var rad := maxf(4.5 if holding_lit_torch else 0.0, equip_glow)
		_torch_light.enabled = true
		_torch_light.color = Color(1.0, 0.80, 0.45, 1.0) if holding_lit_torch else Color(0.75, 0.96, 0.92, 1.0)
		_torch_light.texture_scale = (rad * TILE_SIZE * 2.0) / 128.0
		_torch_light.energy = lerpf(0.04, 0.87, TimeManager.night_weight()) * (1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.015))
	elif _shelter_timer > 0.0:
		_torch_light.enabled = true
		_torch_light.color = Color(0.65, 0.88, 1.0, 1.0)
		_torch_light.texture_scale = (3.8 * TILE_SIZE * 2.0) / 128.0
		_torch_light.energy = 1.05
	else:
		_torch_light.enabled = false

	if season == "winter":
		var near_heat := holding_lit_torch or (_shelter_timer > 0.0) or (int(eq_totals.get("warmth", 0)) >= 25)
		if not near_heat and world != null:
			near_heat = world.is_near_heat_source(global_position)
		if not near_heat:
			_cold_timer += delta
			if _cold_timer >= 3.0 and not _cold_warned:
				_cold_warned = true
				EventBus.toast_requested.emit("冬季寒风刺骨！请穿戴御寒冬衣、靠近篝火/熔炉或进入温馨木屋！", Color("#81d4fa"))
			if _cold_timer >= 8.0:
				_cold_tick += delta
				if _cold_tick >= 3.0:
					_cold_tick -= 3.0
					EventBus.floating_text_requested.emit(global_position + Vector2(0, -24), "严寒冻伤 -3", Color("#81d4fa"))
					take_damage(3.0, Vector2.ZERO, true)
		else:
			_cold_timer = 0.0
			_cold_tick = 0.0
			_cold_warned = false
	else:
		_cold_timer = 0.0
		_cold_tick = 0.0
		_cold_warned = false

	if TimeManager.is_night():
		var in_light := holding_lit_torch or (equip_glow > 0.0) or (_shelter_timer > 0.0)
		if not in_light and world != null:
			in_light = world.is_near_light_source(global_position)
		if not in_light:
			_darkness_timer += delta
			if _darkness_timer >= 2.2 and not _dark_warned:
				_dark_warned = true
				EventBus.toast_requested.emit("四周一片漆黑！快靠近光源、佩戴发光饰品或回农舍木屋！", Color("#ef5350"))
			if _darkness_timer >= 5.0:
				_darkness_tick += delta
				if _darkness_tick >= 2.0:
					_darkness_tick -= 2.0
					_dark_strike_flash = 0.65
					EventBus.floating_text_requested.emit(global_position + Vector2(0, -24), "黑暗侵袭 -5", Color("#ce93d8"))
					take_damage(5.0, Vector2.ZERO, true)
		else:
			_darkness_timer = 0.0
			_darkness_tick = 0.0
			_dark_warned = false
	else:
		_darkness_timer = 0.0
		_darkness_tick = 0.0
		_dark_warned = false

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, is_env_damage: bool = false) -> bool:
	if not is_env_damage and (_invuln_timer > 0.0 or _shelter_timer > 0.0):
		return false
	var final_dmg := amount
	if not is_env_damage:
		var def_val := int(GameManager.get_equip_totals().get("defense", 0))
		final_dmg = maxf(1.0, amount - float(def_val) * 0.75)

	GameManager.modify_stats(-final_dmg, 0.0)
	_hurt_flash = 0.22
	if not is_env_damage:
		_invuln_timer = 0.8
		SfxManager.play("hurt")
		EventBus.floating_text_requested.emit(global_position + Vector2(0, -22), "-%d" % int(round(final_dmg)), Color("#ff5252"))
		if knockback.length_squared() > 0.01:
			var k_scale := clampf(knockback.length(), 0.5, 1.8)
			_knockback_vel = knockback.normalized() * (120.0 * k_scale)

	if GameManager.hp <= 0.0:
		_trigger_respawn()
	return true

func _trigger_respawn() -> void:
	if GameManager.world_node!=null and GameManager.world_node.ranch.riding!="":
		GameManager.world_node.ranch.stop_ride()
	_reset_motion()
	_holding_primary = false
	_charging_tool = false
	if GameManager.world_node != null and GameManager.world_node.in_interior:
		GameManager.world_node._set_interior_mode(false, false)
	global_position = GameManager.world_node.safe_standing_position(respawn_position) if GameManager.world_node!=null else respawn_position
	GameManager.hp = 60.0
	GameManager.hunger = maxf(GameManager.hunger, 60.0)
	GameManager.modify_stats(0.0, 0.0)

	_invuln_timer = 10.0
	_shelter_timer = 15.0
	_darkness_timer = 0.0
	_darkness_tick = 0.0
	_dark_warned = false
	_dark_strike_flash = 0.0
	_cold_timer = 0.0
	_cold_tick = 0.0

	SfxManager.play("sleep")
	EventBus.player_died.emit()
	EventBus.player_respawned.emit(global_position)
	EventBus.transition_requested.emit("respawn", {
		"title": "力竭倒下…",
		"detail": "已在营地/农舍旁平安醒来（未丢失任何物品，时间不变）"
	})
	EventBus.toast_requested.emit("你力竭倒下了，已在营地/农舍旁醒来（未丢失任何物品，时间不变）。", Color("#80deea"))

# ==================== 左键动作与右键交互 ====================

func get_target_tile(mpos: Vector2 = get_global_mouse_position()) -> Vector2i:
	var world = GameManager.world_node
	if world == null:
		return Vector2i.ZERO
	var delta_v := mpos - global_position
	var max_px := INTERACT_TILES * TILE_SIZE
	if delta_v.length() > max_px:
		mpos = global_position + delta_v.normalized() * max_px
	return world.world_to_tile(mpos)

func _perform_primary_action(mpos: Vector2 = get_global_mouse_position()) -> void:
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		return
	if _action_cooldown > 0.0 or _dash_timer > 0.0 or GameManager.world_node == null:
		return
	var world = GameManager.world_node
	if mpos.distance_to(global_position) > 2.0:
		facing = (mpos - global_position).normalized()

	var slot = GameManager.get_selected_item()
	var item_id := String(slot["id"]) if slot != null else ""
	var idef := ItemDB.get_item(item_id) if not item_id.is_empty() else {}
	var cat := String(idef.get("category", ""))
	var tool_type := String(idef.get("tool_type", ""))
	var target_tile := get_target_tile(mpos)

	if cat == "structure":
		if world.place_structure(target_tile.x, target_tile.y, item_id):
			motion.play("place",facing,0.25)
			GameManager.consume_slot(GameManager.selected_slot, 1)
			_action_cooldown = 0.18
		else:
			if world.in_interior and item_id in ["farmhouse", "campfire", "sprinkler_t1", "sprinkler_t2", "sprinkler_t3", "tent"]:
				EventBus.toast_requested.emit("该设施只能放置在室外区域！", Color("#ffb74d"))
				_holding_primary = false
			_action_cooldown = 0.25
		return

	if idef.has("fertility_bonus"):
		_holding_primary = false
		if world.fertilize(target_tile.x,target_tile.y,item_id):
			GameManager.consume_slot(GameManager.selected_slot,1)
			motion.play("plant",facing,0.25)
		_action_cooldown = 0.22
		return

	if cat == "seed":
		if world.plant_seed(target_tile.x, target_tile.y, item_id):
			motion.play("plant",facing,0.26)
			GameManager.consume_slot(GameManager.selected_slot, 1)
		else:
			_holding_primary = false
		_action_cooldown = 0.16
		return

	# Keep cooldowns unchanged. Resolve one strike at the contact frame, using the
	# original tile and inventory instance rather than the mouse/slot at impact.
	if GameManager.is_tool_broken(slot):
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】已破损（0 耐久），请先到【铁砧修补台】修补恢复！" % idef.get("name", item_id), Color("#ef5350"))
		_holding_primary = false
		_action_cooldown = 0.25
		return
	if tool_type == "fishing_rod":
		_holding_primary = false
		var cast_tile: Vector2i = world.world_to_tile(mpos)
		fishing.press(world,self,cast_tile)
		return
	if tool_type=="bow" and world.ranch.ride_id()=="ox":
		world.ranch.say("驮牛上不能骑射，请下骑或换马。")
		return
	if tool_type in ["axe","pickaxe","hoe","sickle","weapon","watering_can","bow"]:
		if tool_type == "bow" and world.in_interior:
			return
		var duration := 0.48 if tool_type == "bow" else 0.38
		var action := tool_type
		if tool_type == "watering_can":
			if _is_water_nearby(target_tile):
				action = "refill"
			elif int(slot.get("water",0)) <= 0:
				SfxManager.play("error")
				EventBus.toast_requested.emit("水壶空了！靠近池塘或水边左键装水。",Color("#ffb74d"))
				_holding_primary = false
				_action_cooldown = 0.25
				return
		_action_cooldown = duration
		motion.play(action,facing,duration,item_id)
		_pending = {"slot":slot, "index":GameManager.selected_slot, "tile":target_tile,
			"aim":facing, "mouse":mpos, "remaining":duration*0.35,
			"interior":world.in_interior, "origin":global_position}
		return
	if _start_hand_gather(target_tile):
		return
	_action_cooldown = 0.38
	motion.play("punch",facing,0.28)
	SfxManager.play("swing")
	_try_melee_attack(int(round(7.0 * GameManager.get_damage_multiplier())))

func _start_hand_gather(target_tile: Vector2i) -> bool:
	var world = GameManager.world_node
	if world == null or world.in_interior:
		return false
	var dur: float = world.can_hand_gather(target_tile.x, target_tile.y)
	if dur <= 0.0:
		return false
	_action_cooldown = dur + 0.05
	motion.play("pick", facing, dur)
	world.shake_gather_target(target_tile.x, target_tile.y)
	SfxManager.play("swing", 0.14, -7.0)
	_pending = {
		"action": "gather",
		"slot": GameManager.get_selected_item(),
		"index": GameManager.selected_slot,
		"tile": target_tile,
		"aim": facing,
		"remaining": dur,
		"duration": dur,
		"mid_shook": false,
		"interior": world.in_interior,
		"origin": global_position
	}
	return true

func _update_strike(delta: float) -> void:
	if _pending.is_empty():
		return
	var world = GameManager.world_node
	var slot = GameManager.get_selected_item()
	if GameManager.selected_slot != _pending.index or not is_same(slot,_pending.slot) or world.in_interior != _pending.interior or global_position.distance_to(_pending.origin)>36.0:
		_pending = {}
		motion.cancel()
		return
	_pending.remaining -= delta
	if _pending.get("action", "") == "gather" and not bool(_pending.get("mid_shook", true)) and _pending.remaining <= float(_pending.duration) * 0.5:
		_pending["mid_shook"] = true
		world.shake_gather_target(_pending.tile.x, _pending.tile.y)
	if _pending.remaining > 0:
		return
	var target_tile: Vector2i = _pending.tile
	if _pending.get("action", "") == "gather":
		facing = _pending.aim
		_pending = {}
		world.harvest_or_pick(target_tile.x, target_tile.y)
		return
	var mpos: Vector2 = _pending.mouse
	facing = _pending.aim
	_pending = {}
	var idef := ItemDB.get_item(slot.id)
	var tool_type := String(idef.get("tool_type",""))
	var cat := String(idef.get("category",""))
	var dmg_mult := GameManager.get_damage_multiplier()
	if tool_type == "bow":
		if world.in_interior:
			return
		if not GameManager.remove_item("arrow", 1):
			SfxManager.play("error")
			EventBus.toast_requested.emit("缺少【羽箭】！请按 Tab 手搓或在货摊购买。", Color("#ffb74d"))
			_holding_primary = false
			return
		var bow_dmg := int(round(float(idef.get("combat_damage", 24)) * dmg_mult))
		var shoot_dir := (mpos - (global_position + Vector2(0, -12))).normalized()
		if shoot_dir.length_squared() < 0.01:
			shoot_dir = facing
		world.spawn_arrow(global_position + Vector2(0, -12) + shoot_dir * 12.0, shoot_dir, bow_dmg)
		SfxManager.play("bow_shoot")
		_spend_hunger(float(idef.get("hunger_cost", 0.6)))
		GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
		return


	if tool_type == "weapon":
		SfxManager.play("swing")
		var dmg := int(round(float(idef.get("combat_damage", 20)) * dmg_mult))
		if _try_melee_attack(dmg):
			_spend_hunger(float(idef.get("hunger_cost", 0.9)))
			GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
		return

	if cat == "tool":
		var hcost := float(idef.get("hunger_cost", 0.9))
		match tool_type:
			"axe", "pickaxe":
				var prop: Dictionary = world.get_prop_at(target_tile.x, target_tile.y)
				if not prop.is_empty():
					var t_tier := int(idef.get("tool_tier", 1))
					if world.hit_prop(target_tile.x, target_tile.y, tool_type, int(idef.get("power", 25)), t_tier):
						_spend_hunger(hcost)
						GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
					else:
						_holding_primary = false
					return
				if _try_melee_attack(int(round(float(idef.get("combat_damage", 10)) * dmg_mult))):
					_spend_hunger(hcost)
					GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
					return
				if world.dismantle_structure(target_tile.x, target_tile.y):
					_spend_hunger(hcost * 0.5)
					GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
					_holding_primary = false
					return
			"hoe", "sickle":
				var acted: bool = world.harvest_or_pick(target_tile.x,target_tile.y,tool_type)
				if not acted and tool_type == "hoe":
					acted = world.till_tile(target_tile.x, target_tile.y)
				if acted:
					_spend_hunger(hcost)
					GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
				return
			"watering_can":
				var max_w := int(idef.get("max_water", 12))
				if _is_water_nearby(target_tile):
					slot["water"] = max_w
					SfxManager.play("water")
					EventBus.inventory_changed.emit()
					EventBus.toast_requested.emit("%s已装满清水（%d/%d）" % [idef.get("name", "水壶"), max_w, max_w], Color("#81d4fa"))
					_holding_primary = false
					return
				var cur_w := int(slot.get("water", 0))
				if cur_w <= 0:
					SfxManager.play("error")
					EventBus.toast_requested.emit("水壶空了！靠近池塘或水边左键装水。", Color("#ffb74d"))
					_holding_primary = false
					return
				if world.water_tile(target_tile.x, target_tile.y):
					slot["water"] = cur_w - 1
					_spend_hunger(hcost)
					EventBus.inventory_changed.emit()
				return

func _is_water_nearby(target_tile: Vector2i) -> bool:
	var world = GameManager.world_node
	if world.in_interior:
		return false
	if world.get_tile_type(target_tile.x, target_tile.y) == "water":
		return true
	var pt: Vector2i = world.world_to_tile(global_position)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if world.get_tile_type(pt.x + dx, pt.y + dy) == "water":
				if world.get_tile_type(target_tile.x, target_tile.y) != "tilled_dry":
					return true
	return false

func _try_melee_attack(damage: int) -> bool:
	if GameManager.world_node != null and GameManager.world_node.in_interior:
		return false
	var hit_any := false
	var reach := 54.0
	for mob in get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(mob) or not mob.visible:
			continue
		var diff: Vector2 = mob.global_position - global_position
		var dist := diff.length()
		if dist <= reach:
			if dist < 14.0 or diff.normalized().dot(facing) >= 0.15:
				var held = GameManager.get_selected_item()
				var tool := String(ItemDB.get_item(held.id).get("tool_type","")) if held!=null else ""
				mob.take_damage(damage, facing,tool)
				if held!=null and held.id=="venom_spear":
					mob.slow = 3.0
				if GameManager.world_node != null:
					GameManager.world_node.spawn_hit_particles(mob.global_position + Vector2(0, -10), Color("#ff8a65"), 6)
				hit_any = true
	return hit_any

func _is_near_indoor_exit(target_tile: Vector2i) -> bool:
	var world = GameManager.world_node
	if world == null or not world.in_interior:
		return false
	if world.get_tile_type(target_tile.x, target_tile.y) == "indoor_mat":
		return true
	var pt: Vector2i = world.world_to_tile(global_position)
	return pt.y >= MainWorld.INTERIOR_H - 3 and pt.x >= 5 and pt.x <= 8

func _find_interactable_structure(target_tile: Vector2i) -> Dictionary:
	var world = GameManager.world_node
	var direct: Dictionary = world.get_structure_info_at(target_tile.x, target_tile.y)
	if not direct.is_empty():
		return direct
	var pt: Vector2i = world.world_to_tile(global_position)
	var best := {}
	var best_d := 99999.0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var info: Dictionary = world.get_structure_info_at(pt.x + dx, pt.y + dy)
			if not info.is_empty():
				var cpos: Vector2 = world.tile_to_world_center(Vector2i(pt.x + dx, pt.y + dy))
				var d := global_position.distance_to(cpos)
				if d <= (INTERACT_TILES + 0.5) * TILE_SIZE and d < best_d:
					best_d = d
					best = info
	return best

func get_darkness_danger() -> float:
	if _darkness_timer <= 0.6:
		return 0.0
	return clampf((_darkness_timer - 0.6) / 4.4, 0.0, 1.0)

func drop_selected_item(drop_all: bool = false) -> bool:
	var world = GameManager.world_node
	if world == null or world.ranch.flying or not fishing.state.is_empty():
		return false
	var idx := GameManager.selected_slot
	var slot = GameManager.get_selected_item()
	if slot == null:
		return false
	var qty := int(slot.get("count", 1)) if drop_all else 1
	var iid := String(slot["id"])
	var throw_dir := facing.normalized() if facing.length_squared() > 0.01 else Vector2.DOWN
	var drop_pos := global_position + throw_dir * 22.0
	world.spawn_player_dropped_slot(drop_pos, slot, qty, throw_dir)
	GameManager.consume_slot(idx, qty)
	SfxManager.play("ui_click")
	EventBus.floating_text_requested.emit(global_position + Vector2(0, -24), "丢弃 %s ×%d" % [ItemDB.get_item_name(iid), qty], Color("#cfd8dc"))
	return true

func _consume_food_at_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= GameManager.inventory.size():
		return false
	var slot = GameManager.inventory[slot_idx]
	if slot == null:
		return false
	var item_id := String(slot["id"])
	var idef := ItemDB.get_item(item_id)
	if String(idef.get("category", "")) != "food":
		return false
	if GameManager.hunger >= GameManager.max_hunger - 0.5 and float(idef.get("hp", 0)) <= 0.0 and not idef.has("buff"):
		EventBus.toast_requested.emit("现在已经很饱了。", Color("#fff59d"))
		return false
	motion.play("eat", facing, 0.4, item_id)
	var dh := float(idef.get("hunger", 0))
	var dhp := float(idef.get("hp", 0))
	var buff_id := String(idef.get("buff", ""))
	var buff_dur := float(idef.get("buff_duration", 0.0))
	GameManager.consume_slot(slot_idx, 1)
	if item_id == "garlic_roast":
		GameManager.active_buffs["garlic"] = 150
	GameManager.modify_stats(dhp, dh)
	if not buff_id.is_empty():
		GameManager.apply_food_buff(buff_id, buff_dur)
	SfxManager.play("eat")
	var label := "饱食%+d" % int(dh) if dhp <= 0.0 else ("+%d HP  饱食%+d" % [int(dhp), int(dh)])
	EventBus.floating_text_requested.emit(global_position + Vector2(0, -24), label, Color("#aed581"))
	return true

func _use_salve_at_slot(slot_idx: int) -> bool:
	if _salve_cooldown > 0.0:
		EventBus.toast_requested.emit("药膏冷却中（%.1f秒）" % _salve_cooldown, Color("#ffb74d"))
		return false
	if GameManager.hp >= GameManager.max_hp - 0.5:
		EventBus.toast_requested.emit("当前生命值已满。", Color("#81c784"))
		return false
	var slot = GameManager.inventory[slot_idx]
	if slot == null:
		return false
	var idef := ItemDB.get_item(String(slot["id"]))
	_salve_cooldown = float(idef.get("cooldown", 3.0))
	var heal := float(idef.get("hp", 35))
	GameManager.consume_slot(slot_idx, 1)
	GameManager.modify_stats(heal, 0.0)
	SfxManager.play("eat")
	EventBus.floating_text_requested.emit(global_position + Vector2(0, -24), "+%d HP" % int(heal), Color("#69f0ae"))
	return true

func quick_heal() -> bool:
	if GameManager.world_node != null and GameManager.world_node.ranch.flying:
		return false
	if GameManager.hp >= GameManager.max_hp - 0.5:
		EventBus.toast_requested.emit("当前生命值已满。", Color("#81c784"))
		return false
	var salve_idx := -1
	var best_food_idx := -1
	var best_hp := 0.0
	for i in range(GameManager.inventory.size()):
		var s = GameManager.inventory[i]
		if s == null:
			continue
		var iid := String(s["id"])
		if iid == "herb_salve" and salve_idx < 0:
			salve_idx = i
		else:
			var def := ItemDB.get_item(iid)
			if String(def.get("category", "")) == "food":
				var hval := float(def.get("hp", 0))
				if hval > best_hp:
					best_hp = hval
					best_food_idx = i
	if salve_idx >= 0 and _salve_cooldown <= 0.0:
		return _use_salve_at_slot(salve_idx)
	if best_food_idx >= 0:
		return _consume_food_at_slot(best_food_idx)
	if salve_idx >= 0:
		return _use_salve_at_slot(salve_idx)
	EventBus.toast_requested.emit("背包里没有草药回血膏或可回血食物。", Color("#ffb74d"))
	return false

func quick_eat() -> bool:
	if GameManager.world_node != null and GameManager.world_node.ranch.flying:
		return false
	if GameManager.hunger >= GameManager.max_hunger - 1.0:
		EventBus.toast_requested.emit("现在已经很饱了。", Color("#fff59d"))
		return false
	var deficit := GameManager.max_hunger - GameManager.hunger
	var best_idx := -1
	var best_score := -99999.0
	for i in range(GameManager.inventory.size()):
		var s = GameManager.inventory[i]
		if s == null:
			continue
		var def := ItemDB.get_item(String(s["id"]))
		if String(def.get("category", "")) != "food":
			continue
		var hval := float(def.get("hunger", 0))
		if hval <= 0.0:
			continue
		var has_buff := not String(def.get("buff", "")).is_empty()
		var wasted := maxf(0.0, hval - deficit)
		var score := minf(hval, deficit) - wasted * 0.45
		if has_buff and deficit < 55.0:
			score -= 22.0
		if float(s.get("age", 0.0)) >= 4.0:
			score += 10.0
		if score > best_score:
			best_score = score
			best_idx = i
	if best_idx >= 0:
		return _consume_food_at_slot(best_idx)
	EventBus.toast_requested.emit("背包里没有可食用的干粮或料理。", Color("#ffb74d"))
	return false

func _is_held_consumable_or_equip() -> bool:
	var slot = GameManager.get_selected_item()
	if slot == null:
		return false
	var iid := String(slot["id"])
	var cat := String(ItemDB.get_item(iid).get("category", ""))
	return cat in ["food", "equipment"] or iid == "herb_salve"

func _use_held_context_item() -> bool:
	var slot = GameManager.get_selected_item()
	if slot == null:
		return false
	var item_id := String(slot["id"])
	var idef := ItemDB.get_item(item_id)
	var cat := String(idef.get("category", ""))
	if cat == "equipment":
		if GameManager.equip_from_inventory(GameManager.selected_slot):
			EventBus.toast_requested.emit("已穿戴：%s" % idef.get("name", item_id), Color("#81c784"))
		return true
	elif cat == "food":
		_consume_food_at_slot(GameManager.selected_slot)
		return true
	elif item_id == "herb_salve":
		_use_salve_at_slot(GameManager.selected_slot)
		return true
	return false

func _perform_context_interact() -> void:
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		return
	if not fishing.state.is_empty():
		fishing.cancel()
		return
	if not _pending.is_empty():
		return
	if GameManager.world_node == null:
		return
	var world = GameManager.world_node
	var target_tile := get_target_tile()

	# 室内推门外出检查
	if world.in_interior and world.get_tile_type(target_tile.x, target_tile.y) == "indoor_mat":
		world.exit_farmhouse()
		return

	var crop_here: Dictionary = world.get_crop_at(target_tile.x, target_tile.y)
	if not crop_here.is_empty():
		if crop_here.get("mature",false) and ItemDB.get_crop(crop_here.id).harvest_tool != "hand":
			EventBus.toast_requested.emit(SoilRules.harvest_tip(ItemDB.get_crop(crop_here.id)), Color("#ffe09d"))
			return
		if _start_hand_gather(target_tile):
			return
		EventBus.toast_requested.emit(world.inspect_tile(target_tile.x, target_tile.y).detail, Color("#c1e493"))
		return
	var prop_here: Dictionary = world.get_prop_at(target_tile.x, target_tile.y)
	if not prop_here.is_empty():
		if _start_hand_gather(target_tile):
			return

	# 手持食物/药膏/装备时：只要鼠标未直接指向建筑（或指向工作台），优先进食/吃药/穿戴，不再被附近商店或工作台抢占！
	var direct_sinfo: Dictionary = world.get_structure_info_at(target_tile.x, target_tile.y)
	var direct_sid := String(direct_sinfo["data"].get("id", "")) if not direct_sinfo.is_empty() else ""
	if _is_held_consumable_or_equip() and (direct_sinfo.is_empty() or direct_sid == "workbench"):
		if _use_held_context_item():
			return

	var sinfo := _find_interactable_structure(target_tile)
	if not sinfo.is_empty():
		_interact_with_structure(sinfo["anchor"], sinfo["data"])
		return

	if _is_near_indoor_exit(target_tile):
		world.exit_farmhouse()
		return

	_use_held_context_item()

func _refresh_structure_view(anchor: Vector2i) -> void:
	var world = GameManager.world_node
	if world == null:
		return
	if world.in_interior:
		var ik := "%d,%d:structure" % [anchor.x, anchor.y]
		if world._interior_views.has(ik) and is_instance_valid(world._interior_views[ik]):
			world._interior_views[ik].refresh()
	else:
		world._refresh_view(anchor.x, anchor.y, "structure")

func _interact_with_structure(anchor: Vector2i, sdata: Dictionary) -> void:
	var sid := String(sdata.get("id", ""))
	if ItemDB.get_item(sid).get("ranch",false):
		var ranch = GameManager.world_node.ranch
		ranch.requested.emit("home",ranch.key_at(anchor))
		return
	if ItemDB.preparations.has(sid):
		if sdata.has("job") and KitchenRules.minutes_left(sdata) == 0:
			if KitchenRules.collect(sdata):
				_refresh_structure_view(anchor)
			return
		SfxManager.play("ui_click")
		EventBus.open_cookpot_requested.emit(sdata)
		return
	var slot = GameManager.get_selected_item()
	var held_id := String(slot["id"]) if slot != null else ""
	var held_def := ItemDB.get_item(held_id) if not held_id.is_empty() else {}

	match sid:
		"farmhouse":
			GameManager.world_node.enter_farmhouse(anchor)
		"indoor_bed":
			if TimeManager.can_sleep():
				if EventBus.sleep_prompt_requested.get_connections().is_empty():
					SfxManager.play("sleep")
					GameManager.modify_stats(20.0, 0.0)
					TimeManager.advance_to_next_morning(true)
				else:
					EventBus.sleep_prompt_requested.emit(true)
			else:
				EventBus.toast_requested.emit("农舍温暖舒适！黄昏或夜晚可在大木床上睡觉至天亮（+70 HP 并存档）。", Color("#ffe082"))
		"stone_furnace":
			if sdata.has("job") and KitchenRules.minutes_left(sdata) == 0:
				if KitchenRules.collect(sdata):
					_refresh_structure_view(anchor)
				return
			SfxManager.play("ui_click")
			EventBus.open_furnace_requested.emit(sdata)
		"repair_bench":
			SfxManager.play("ui_click")
			EventBus.open_repair_requested.emit()
		"sprinkler_t1", "sprinkler_t2", "sprinkler_t3":
			var cnt: int = GameManager.world_node.trigger_sprinkler_at(anchor.x, anchor.y, sid, true)
			var sz := int(ItemDB.get_item(sid).get("sprinkler_size", 3))
			EventBus.toast_requested.emit("%s 已喷淋周围 %d×%d 范围（新浇湿 %d 块耕地）！" % [ItemDB.get_item_name(sid), sz, sz, cnt], Color("#81d4fa"))
		"shop_stall":
			SfxManager.play("ui_click")
			EventBus.open_shop_requested.emit()
		"chest":
			SfxManager.play("ui_click")
			EventBus.open_chest_requested.emit(sdata)
		"shipping_bin":
			SfxManager.play("ui_click")
			EventBus.open_shipping_bin_requested.emit()
		"ruin_chest":
			GameManager.world_node.open_ruin_chest(anchor, sdata)
		"wood_fence":
			sdata["gate_open"] = not bool(sdata.get("gate_open", false))
			GameManager.world_node._refresh_view(anchor.x, anchor.y, "structure")
			SfxManager.play("ui_click")
		"tent":
			respawn_position = GameManager.world_node.tile_to_world_center(Vector2i(anchor.x, anchor.y + 2))
			if TimeManager.can_sleep():
				if EventBus.sleep_prompt_requested.get_connections().is_empty():
					SfxManager.play("sleep")
					TimeManager.advance_to_next_morning(true)
				else:
					EventBus.sleep_prompt_requested.emit(false)
			else:
				EventBus.toast_requested.emit("复活点已绑定！黄昏或夜晚可在帐篷睡觉至天亮。", Color("#81d4fa"))
		"campfire":
			if sdata.has("job") and KitchenRules.minutes_left(sdata) == 0:
				if KitchenRules.collect(sdata):
					_refresh_structure_view(anchor)
				return
			if held_def.has("fuel_value"):
				var cur_f := float(sdata.get("fuel", 0.0))
				if cur_f >= 175.0:
					EventBus.toast_requested.emit("篝火柴火已经很旺了！", Color("#ffcc80"))
					return
				sdata["fuel"] = minf(180.0, cur_f + float(held_def["fuel_value"]))
				GameManager.consume_slot(GameManager.selected_slot, 1)
				_refresh_structure_view(anchor)
				SfxManager.play("craft")
				EventBus.toast_requested.emit("已向篝火添柴！", Color("#ffb74d"))
				return
			if sdata.has("job"):
				var r_left := KitchenRules.minutes_left(sdata)
				EventBus.toast_requested.emit("篝火正在烤制 %s（还需 %s），烤熟后按 E 直接取下。" % [ItemDB.get_item_name(String(sdata.job.output)), KitchenRules.duration(r_left)], Color("#ffcc80"))
				return
			if held_def.has("roast_to"):
				if float(sdata.get("fuel", 0.0)) <= 0.0:
					EventBus.toast_requested.emit("篝火已熄灭，请先添柴点火！", Color("#ef5350"))
					return
				var qty := mini(int(slot["count"]), 4 if Input.is_key_pressed(KEY_SHIFT) else 1)
				var cooked_id := String(held_def["roast_to"])
				var r_mins := 16 * qty
				GameManager.consume_slot(GameManager.selected_slot, qty)
				sdata["job"] = {
					"output": cooked_id,
					"count": qty,
					"finish": TimeManager.game_minutes() + float(r_mins),
					"minutes": r_mins
				}
				_refresh_structure_view(anchor)
				SfxManager.play("craft")
				EventBus.floating_text_requested.emit(GameManager.world_node.tile_to_world_center(anchor) + Vector2(0, -24), "架火烤制 ×%d" % qty, Color("#ffcc80"))
				return
			if float(sdata.get("fuel", 0.0)) <= 0.0:
				if GameManager.remove_item("wood", 1):
					sdata["fuel"] = 90.0
					_refresh_structure_view(anchor)
					SfxManager.play("craft")
					EventBus.toast_requested.emit("消耗 1 个木头重新点燃了篝火！", Color("#ffb74d"))
				else:
					EventBus.toast_requested.emit("篝火已熄灭，需要木头、木炭、干草或凝胶点燃。", Color("#ffb74d"))
			else:
				EventBus.toast_requested.emit("篝火燃烧中（剩余 %.0f 秒）— 手持生食按 E 架火烘烤（Shift+E 连烤 4 份）。" % float(sdata["fuel"]), Color("#ffcc80"))
		"workbench":
			EventBus.toast_requested.emit("已靠近工作台，按 Tab 即可打造金属工具、三级自动洒水器与农舍木屋。", Color("#81c784"))

# ==================== 悬停检测与交互提示 ====================

func _update_hover_inspection() -> void:
	var world = GameManager.world_node
	if world == null:
		return
	var mpos := get_global_mouse_position()
	if mpos.distance_to(global_position) > 7.5 * TILE_SIZE:
		_emit_hover("", "", -1.0)
		return

	if not world.in_interior:
		for mob in get_tree().get_nodes_in_group("creatures"):
			if is_instance_valid(mob) and mob.visible and mpos.distance_to(mob.global_position + Vector2(0, -10)) <= 18.0:
				var ratio := clampf(float(mob.hp) / float(maxi(1, mob.max_hp)), 0.0, 1.0)
				_emit_hover(String(mob.display_name), "生命：%d / %d" % [int(mob.hp), int(mob.max_hp)], ratio)
				return

	var mt: Vector2i = world.world_to_tile(mpos)
	var info: Dictionary = world.inspect_tile(mt.x, mt.y)
	if info.is_empty():
		_emit_hover("", "", -1.0)
	else:
		_emit_hover(String(info.get("title", "")), String(info.get("detail", "")), float(info.get("hp_ratio", -1.0)))

func _emit_hover(title_s: String, detail_s: String, ratio: float) -> void:
	var sig := "%s|%s|%.2f" % [title_s, detail_s, ratio]
	if sig == _last_hover_sig:
		return
	_last_hover_sig = sig
	EventBus.hover_info_changed.emit(title_s, detail_s, ratio)

func _update_interaction_hint() -> void:
	var current = GameManager.get_selected_item()
	if current != null and current.id == "fishing_rod" and not GameManager.world_node.in_interior:
		EventBus.interaction_prompt_changed.emit(fishing.prompt())
		return
	var world = GameManager.world_node
	if world == null:
		return
	var tt := get_target_tile()
	if world.ranch.flying:
		EventBus.interaction_prompt_changed.emit("巡风巨隼   耐力 %d%%    [R] 在空地降落"%world.ranch.herd[world.ranch.riding].energy)
		return
	if _is_near_indoor_exit(tt):
		EventBus.interaction_prompt_changed.emit("[右键 / E] 推门离开农舍回到室外")
		return

	var crop: Dictionary = world.get_crop_at(tt.x, tt.y)
	var held := ItemDB.get_item(current.id) if current!=null else {}
	var tilled: bool = not world.in_interior and world.get_tile_type(tt.x,tt.y) in ["tilled_dry","tilled_wet"]
	if held.has("fertility_bonus") and tilled:
		EventBus.interaction_prompt_changed.emit(SoilRules.fertilizer_preview(held,world.get_fertility(tt.x,tt.y),crop))
		return
	if not crop.is_empty():
		var c := ItemDB.get_crop(crop.id)
		var hint := "[G] 作物图鉴"
		if crop.get("mature", false):
			hint = "%s · %s" % [SoilRules.harvest_tip(c), c.name]
		elif not ItemDB.is_crop_in_season(crop.id, TimeManager.get_season()):
			hint = "休眠中 · 适种 " + ItemDB.format_crop_seasons(crop.id)
		EventBus.interaction_prompt_changed.emit(hint + "    [Ctrl + 右键] 清株" + ("并收回藤架" if crop.get("trellis", false) else ""))
		return
	if held.has("crop_id"):
		var c := ItemDB.get_crop(held.crop_id)
		var info := "%s · %s" % [c.name, CropRules.summary(c)]
		if tilled:
			var level: int = world.get_fertility(tt.x,tt.y)
			var speed := SoilRules.rate(c,level)
			info = "%s · %s · 地力 %d · 速度 %d%% · 预计 %d 天首收" % [
				c.name, SoilRules.TOOLS[c.harvest_tool], level, speed*10, ceili(c.grow_days*10.0/speed)]
			if not ItemDB.is_crop_in_season(c.id,TimeManager.get_season()):
				info = "%s · 适合%s播种" % [c.name,ItemDB.format_crop_seasons(c.id)]
		if CropRules.needs_trellis(c):
			info += "（藤架 %d）" % GameManager.count_item("trellis")
		EventBus.interaction_prompt_changed.emit(info + "    [G] 图鉴")
		return

	var direct_hint_s: Dictionary = world.get_structure_info_at(tt.x, tt.y)
	var direct_hint_id := String(direct_hint_s["data"].get("id", "")) if not direct_hint_s.is_empty() else ""
	if _is_held_consumable_or_equip() and (direct_hint_s.is_empty() or direct_hint_id == "workbench"):
		var hs = GameManager.get_selected_item()
		var hdef := ItemDB.get_item(String(hs["id"]))
		var hcat := String(hdef.get("category", ""))
		if hcat == "equipment":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 穿戴 %s" % hdef.get("name", ""))
			return
		elif hcat == "food":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 食用 %s   [J]一键干粮  [H]一键回血" % hdef.get("name", ""))
			return
		elif String(hs["id"]) == "herb_salve":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 使用草药回血膏 (+35 HP)   [H]一键回血")
			return

	var sinfo := _find_interactable_structure(tt)
	if not sinfo.is_empty():
		var sid := String(sinfo["data"].get("id", ""))
		if ItemDB.get_item(sid).get("ranch",false):
			EventBus.interaction_prompt_changed.emit("[E] 管理"+ItemDB.get_item_name(sid)+"   [V] 牧场手册")
			return
		if ItemDB.preparations.has(sid):
			var sd: Dictionary = sinfo.data
			if sd.has("job") and KitchenRules.minutes_left(sd) == 0:
				EventBus.interaction_prompt_changed.emit("[右键 / E] 一键领取 %s ×%d   [K] 食谱" % [ItemDB.get_item_name(String(sd.job.output)), int(sd.job.count)])
			else:
				EventBus.interaction_prompt_changed.emit("[右键 / E] %s · %s   [K] 食谱" % [ItemDB.get_item_name(sid), KitchenRules.status(sd)])
			return
		match sid:
			"farmhouse":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 推门进入温馨农舍木屋")
				return
			"indoor_bed":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 在舒适大木床休息过夜 (+70 HP 并存档)" if TimeManager.can_sleep() else "[右键 / E] 农舍舒适大木床（黄昏/夜晚可睡）")
				return
			"stone_furnace":
				var fd: Dictionary = sinfo.data
				if fd.has("job") and KitchenRules.minutes_left(fd) == 0:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 一键取出 %s ×%d" % [ItemDB.get_item_name(String(fd.job.output)), int(fd.job.count)])
				elif fd.has("job"):
					EventBus.interaction_prompt_changed.emit("[右键 / E] 石制熔炉 · %s" % KitchenRules.status(fd))
				else:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 打开石制熔炉（冶炼铜/铁/金锭、木炭与精钻）")
				return
			"repair_bench":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开铁砧修补台（用少量材料修补残血/破损工具）")
				return
			"sprinkler_t1", "sprinkler_t2", "sprinkler_t3":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 手动触发洒水器喷淋")
				return
			"shop_stall":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开家园自助货摊")
				return
			"ruin_chest":
				if not bool(sinfo["data"].get("opened", false)):
					EventBus.interaction_prompt_changed.emit("[右键 / E] 开启古老遗迹宝箱！")
					return
			"chest":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开储物木箱")
				return
			"shipping_bin":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开出货箱")
				return
			"tent":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 睡觉过夜并存档" if TimeManager.can_sleep() else "[右键 / E] 绑定帐篷复活点")
				return
			"campfire":
				var cd: Dictionary = sinfo.data
				if cd.has("job") and KitchenRules.minutes_left(cd) == 0:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 取下烤好的 %s ×%d" % [ItemDB.get_item_name(String(cd.job.output)), int(cd.job.count)])
				elif cd.has("job"):
					EventBus.interaction_prompt_changed.emit("[右键 / E] 篝火烤制中 · %s" % KitchenRules.status(cd))
				else:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 篝火（添柴 / 架烤手中生食，Shift+E 连烤 4 份）")
				return
			"wood_fence":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 开关木栅栏门")
				return

	var r_hint: String = world.ranch.context_hint()
	if not r_hint.is_empty() and world.ranch.riding=="":
		EventBus.interaction_prompt_changed.emit(r_hint)
		return
	var slot = GameManager.get_selected_item()
	if slot != null:
		var idef := ItemDB.get_item(String(slot["id"]))
		var cat := String(idef.get("category", ""))
		if cat == "equipment":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 穿戴 %s" % idef.get("name", ""))
			return
		elif cat == "food":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 食用 %s" % idef.get("name", ""))
			return
		elif String(slot["id"]) == "herb_salve":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 使用草药回血膏 (+35 HP)")
			return
	if not r_hint.is_empty():
		EventBus.interaction_prompt_changed.emit(r_hint)
		return
	if _sneaking:
		EventBus.interaction_prompt_changed.emit("潜行慢走中（降低野生动物警戒范围）   靠近按 [F] 互动")
		return
	EventBus.interaction_prompt_changed.emit("")

# ==================== 四方向纸娃娃 + 手持物品 + 蓄力/洒水器覆盖网格渲染 ====================

func _get_facing_dir_name() -> String:
	if absf(facing.x) > absf(facing.y):
		return "right" if facing.x >= 0.0 else "left"
	return "down" if facing.y >= 0.0 else "up"

func _draw() -> void:
	var tint := Color(1.0,0.46,0.46) if _hurt_flash>0.0 else Color.WHITE
	if _invuln_timer>0.0 and int(_invuln_timer*10.0)%2==0 and _hurt_flash<=0.0:
		tint.a = 0.72
	var slot = GameManager.get_selected_item()
	var id := String(slot.id) if slot!=null else ""
	var pose := motion.pose(id,facing,_charge_timer if _charging_tool else -1.0,_dash_timer,_hurt_flash>0)
	if not fishing.state.is_empty():
		fishing.update_pose(pose)
	var aim: Vector2 = pose.aim
	var dir := "right" if aim.x>=0.0 else "left"
	if absf(aim.y)>=absf(aim.x):
		dir = "down" if aim.y>=0.0 else "up"
	motion.draw_trail(self)
	var origin := Vector2.ZERO
	var farm = GameManager.world_node.ranch
	if farm.riding!="":
		origin.y = -13-farm.height
		draw_set_transform(Vector2.ZERO,0,Vector2(1,0.34))
		draw_circle(Vector2.ZERO,16-farm.height*0.14,Color("#38252a70"))
		draw_set_transform(Vector2(0,-farm.height),0,Vector2(-1 if facing.x<0 else 1,1))
		var frame := int(Time.get_ticks_msec()/155)%2 if farm.flying or Input.get_vector("move_left","move_right","move_up","move_down")!=Vector2.ZERO else 0
		draw_texture_rect(ArtDB.animals[farm.ride_id()+str(frame)],Rect2(-34,-47,68,53),false)
		draw_set_transform(Vector2.ZERO)
	elif _sneaking:
		origin.y += 2.0
		draw_arc(Vector2(0, 0), 11.0, 0.0, TAU, 16, Color(0.62, 0.94, 0.72, 0.45), 1.4)
	var outfit := GameManager.equipment.duplicate()
	for part in outfit:
		if outfit[part]!=null:
			var def := ItemDB.get_item(outfit[part].id)
			if def.has("visual_base"):
				outfit[part] = {"id":def.visual_base}
	var tip: Vector2 = ArtDB.farmer.paint(self, origin, dir, outfit, GameManager.appearance, 1.0, tint, pose)
	if not fishing.state.is_empty():
		fishing.draw_line_and_float(self,tip)

	if _charging_tool:
		var prog := clampf(_charge_timer / 0.30, 0.0, 1.0)
		var ring_col := Color(1.0, 0.88, 0.25, 0.85) if prog >= 1.0 else Color(0.75, 0.92, 1.0, 0.7)
		draw_arc(Vector2(0, -14), 16.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 20, ring_col, 2.2)

	if _shelter_timer > 0.0:
		draw_arc(Vector2(0, -12), 18.0, 0.0, TAU, 24, Color(0.5, 0.88, 1.0, 0.55), 1.6)

func draw_placement_preview(canvas: Node2D) -> void:
	if GameManager.world_node.ranch.flying:
		return
	if GameManager.ui_modal_open or GameManager.world_node == null:
		return
	var world = GameManager.world_node
	var selected = GameManager.get_selected_item()
	if selected!=null and selected.id=="fishing_rod":
		if fishing.state.is_empty() and not world.in_interior:
			var spot: Vector2i = world.world_to_tile(get_global_mouse_position())
			var at: Vector2 = world.tile_to_world_center(spot)
			if world.get_tile_type(spot.x,spot.y)=="water":
				var ok := at.distance_to(global_position) <= TILE_SIZE*5
				canvas.draw_arc(at,9.0,0,TAU,16,Color("#feecad") if ok else Color("#f46955"),1.4)
		return

	if _pending.get("action", "") == "gather":
		var gpos: Vector2 = world.tile_to_world_center(_pending.tile) + Vector2(0, -14)
		var gprog := clampf(1.0 - float(_pending.remaining) / maxf(0.05, float(_pending.duration)), 0.0, 1.0)
		canvas.draw_arc(gpos, 11.0, 0.0, TAU, 20, Color(0.08, 0.08, 0.10, 0.65), 3.2)
		canvas.draw_arc(gpos, 11.0, -PI * 0.5, -PI * 0.5 + TAU * gprog, 20, Color("#a5d6a7").lerp(Color("#ffd54f"), gprog), 2.4)

	# 1. 鼠标悬停已放置洒水器时：显示其 3×3 / 4×4 / 5×5 精准蓝色覆盖网格
	var mpos := get_global_mouse_position()
	if mpos.distance_to(global_position) <= 7.5 * TILE_SIZE:
		var mt: Vector2i = world.world_to_tile(mpos)
		var hover_struct: Dictionary = world.get_structure_info_at(mt.x, mt.y)
		if not hover_struct.is_empty():
			var hsid := String(hover_struct["data"].get("id", ""))
			var sp_offsets := ItemDB.get_sprinkler_offsets(hsid)
			if not sp_offsets.is_empty():
				var h_anchor: Vector2i = hover_struct["anchor"]
				for off in sp_offsets:
					var srect := Rect2(Vector2((h_anchor.x + off.x) * TILE_SIZE, (h_anchor.y + off.y) * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
					canvas.draw_rect(srect, Color(0.20, 0.75, 1.0, 0.20), true)
					canvas.draw_rect(srect, Color(0.35, 0.88, 1.0, 0.70), false, 1.1)
		elif not world.get_crop_at(mt.x, mt.y).is_empty() or not world.get_prop_at(mt.x, mt.y).is_empty():
			var hrect := Rect2(Vector2(mt.x * TILE_SIZE, mt.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			canvas.draw_rect(hrect, Color(1.0, 1.0, 1.0, 0.25), false, 1.0)

	# 2. 正在蓄力的高阶锄头 / 水壶金色多格预览框
	if _charging_tool:
		var aoe_tiles := _get_charged_aoe_tiles()
		var charged := _charge_timer >= 0.30
		var fill_c := Color(1.0, 0.85, 0.22, 0.30) if charged else Color(1.0, 0.96, 0.70, 0.16)
		var line_c := Color(1.0, 0.90, 0.30, 0.92) if charged else Color(1.0, 0.95, 0.65, 0.55)
		for at in aoe_tiles:
			var arect := Rect2(Vector2(at.x * TILE_SIZE, at.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			canvas.draw_rect(arect, fill_c, true)
			canvas.draw_rect(arect, line_c, false, 1.5)
		return

	# 3. 建筑放置（含手持三级洒水器时的 3×3 / 4×4 / 5×5 覆盖网格预览！）
	var tt := get_target_tile()
	var slot = GameManager.get_selected_item()
	if slot != null:
		var item_id := String(slot["id"])
		var idef := ItemDB.get_item(item_id)
		var cat := String(idef.get("category", ""))
		if cat == "structure":
			var held_sp_offsets := ItemDB.get_sprinkler_offsets(item_id)
			for off2 in held_sp_offsets:
				var wrect := Rect2(Vector2((tt.x + off2.x) * TILE_SIZE, (tt.y + off2.y) * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
				canvas.draw_rect(wrect, Color(0.20, 0.75, 1.0, 0.22), true)
				canvas.draw_rect(wrect, Color(0.40, 0.90, 1.0, 0.72), false, 1.1)

			var ok: bool = world.can_place_structure(tt.x, tt.y, item_id)
			var sz_arr: Array = idef.get("size", [1, 1])
			var rect := Rect2(Vector2(tt.x * TILE_SIZE, tt.y * TILE_SIZE), Vector2(int(sz_arr[0]) * TILE_SIZE, int(sz_arr[1]) * TILE_SIZE))
			var fill := Color(0.2, 0.95, 0.35, 0.30) if ok else Color(0.95, 0.25, 0.25, 0.32)
			var border := Color(0.3, 1.0, 0.45, 0.90) if ok else Color(1.0, 0.35, 0.35, 0.90)
			canvas.draw_rect(rect, fill, true)
			canvas.draw_rect(rect, border, false, 1.6)
			return
		elif cat in ["tool", "seed"] or idef.has("fertility_bonus"):
			var rect2 := Rect2(Vector2(tt.x * TILE_SIZE, tt.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			var color := Color(1.0, 0.95, 0.65, 0.46)
			if idef.has("fertility_bonus"):
				var allowed: bool = world.get_tile_type(tt.x,tt.y) in ["tilled_wet","tilled_dry"] and world.get_fertility(tt.x,tt.y) < 100
				color = Color("#c1f872") if allowed else Color("#f88570")
			if cat == "seed" and idef.has("crop_id"):
				var c := ItemDB.get_crop(idef.crop_id)
				var valid: bool = world.sowing_error(tt.x, tt.y, c).is_empty()
				color = Color("#aff288") if valid else Color("#f88570")
				if valid:
					var spr := ArtDB.get_crop_texture(c.id, 1)
					canvas.draw_texture(spr, rect2.position + Vector2(16 - spr.get_width()/2, 31 - spr.get_height()), Color(1, 1, 1, 0.58))
			canvas.draw_rect(rect2, color, false, 1.3)
