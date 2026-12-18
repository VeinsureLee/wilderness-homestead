extends CharacterBody2D
## 生态生物 AI 状态机（草原野兔：受惊逃跑；林间史莱姆：日间被动/夜间主动；矿区野猪：领地冲撞预警）

const TILE_SIZE := WorldGenerator.TILE_SIZE

var _manure_time := 36.0
var creature_id: String = "forest_slime"
var display_name: String = "林间史莱姆"
var max_hp: int = 55
var hp: int = 55
var attack_damage: int = 10
var move_speed: float = 2.6 * TILE_SIZE
var behavior: String = "slime" # "passive" | "slime" | "boar"

var home_pos: Vector2 = Vector2.ZERO
var state: String = "idle" # "idle" | "wander" | "chase" | "windup" | "flee" | "return"
var _state_timer: float = 1.0
var _wander_dir: Vector2 = Vector2.ZERO
var _provoked: bool = false
var _attack_cd: float = 0.0
var _hurt_flash: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _hop_phase: float = 0.0

func setup(p_id: String, spawn_pos: Vector2) -> void:
	creature_id = p_id
	global_position = spawn_pos
	home_pos = spawn_pos
	add_to_group("creatures")

	match creature_id:
		"wild_rabbit":
			display_name = "草原野兔"
			max_hp = 25
			hp = 25
			attack_damage = 0
			move_speed = 4.2 * TILE_SIZE
			behavior = "passive"
		"forest_slime":
			display_name = "林间史莱姆"
			max_hp = 55
			hp = 55
			attack_damage = 10
			move_speed = 2.6 * TILE_SIZE
			behavior = "slime"
		"rock_boar":
			display_name = "矿区野猪"
			max_hp = 115
			hp = 115
			attack_damage = 18
			move_speed = 3.3 * TILE_SIZE
			behavior = "boar"

	_state_timer = randf_range(0.5, 2.0)

func _physics_process(delta: float) -> void:
	if not GameManager.in_game or TimeManager.paused or GameManager.ui_modal_open:
		return

	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)

	if _knockback_vel.length_squared() > 4.0:
		_move_with_grid(_knockback_vel * delta)
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 520.0 * delta)
		queue_redraw()
		return

	var player: Node2D = GameManager.player_node
	var dist_player: float = global_position.distance_to(player.global_position) if player != null else 99999.0
	var dist_home := global_position.distance_to(home_pos)
	if behavior in ["passive","boar"] and dist_player < TILE_SIZE*9 and GameManager.world_node != null and not GameManager.world_node.in_interior:
		_manure_time -= delta * TimeManager.speed_multiplier
		if _manure_time <= 0:
			_manure_time = randf_range(90.0,140.0)
			GameManager.world_node.spawn_dropped_item(global_position,"manure",1)

	# 禁止怪物追入中心家园安全区，或超出 11 格自动脱战返回
	var in_safe_home := false
	if GameManager.world_node != null and player != null:
		var pt: Vector2i = GameManager.world_node.world_to_tile(global_position)
		if GameManager.world_node.get_biome_at(pt.x, pt.y) == "home_meadow":
			in_safe_home = true

	if behavior == "passive":
		if dist_player < 3.6 * TILE_SIZE:
			state = "flee"
			_state_timer = 1.6
	elif state in ["chase", "windup"]:
		if dist_home > 11.0 * TILE_SIZE or in_safe_home or dist_player > 9.0 * TILE_SIZE:
			state = "return"
			_provoked = false
	elif state != "return":
		var should_aggro := false
		if behavior == "boar" and dist_player <= 4.5 * TILE_SIZE:
			should_aggro = true
		elif behavior == "slime":
			if _provoked and dist_player <= 7.0 * TILE_SIZE:
				should_aggro = true
			elif TimeManager.is_night() and dist_player <= 4.5 * TILE_SIZE:
				should_aggro = true
		if should_aggro and not in_safe_home:
			state = "chase"

	match state:
		"idle":
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = "wander"
				_wander_dir = Vector2.RIGHT.rotated(randf() * TAU)
				_state_timer = randf_range(0.9, 2.0)
		"wander":
			_state_timer -= delta
			_hop_phase += delta * 9.0
			if not _move_with_grid(_wander_dir * (move_speed * 0.55) * delta) or global_position.distance_to(home_pos) > 5.0 * TILE_SIZE:
				_wander_dir = (home_pos - global_position).normalized()
			if _state_timer <= 0.0:
				state = "idle"
				_state_timer = randf_range(1.0, 2.4)
		"flee":
			_state_timer -= delta
			_hop_phase += delta * 15.0
			if player != null:
				var away := (global_position - player.global_position).normalized()
				_move_with_grid(away * (move_speed * 1.18) * delta)
			if _state_timer <= 0.0:
				state = "idle"
				_state_timer = 1.2
		"chase":
			if player != null:
				_hop_phase += delta * 12.0
				var to_p: Vector2 = (player.global_position - global_position).normalized()
				if dist_player > 26.0:
					_move_with_grid(to_p * move_speed * delta)
				elif _attack_cd <= 0.0:
					state = "windup"
					_state_timer = 0.38
					_wander_dir = to_p
		"windup":
			_state_timer -= delta
			if _state_timer <= 0.0:
				if player != null:
					var lunge_speed := 1.8 if behavior == "boar" else 1.2
					_move_with_grid(_wander_dir * move_speed * lunge_speed * 0.12)
					if global_position.distance_to(player.global_position) <= 38.0:
						player.take_damage(float(attack_damage), _wander_dir)
				_attack_cd = 1.15
				state = "chase"
		"return":
			_hop_phase += delta * 9.0
			var to_h := home_pos - global_position
			if to_h.length() < 16.0:
				state = "idle"
				_state_timer = 1.5
				hp = max_hp
			else:
				_move_with_grid(to_h.normalized() * move_speed * delta)

	queue_redraw()

func _move_with_grid(step: Vector2) -> bool:
	var world = GameManager.world_node
	if world == null:
		global_position += step
		return true
	var moved := false
	var try_x := global_position + Vector2(step.x, 0.0)
	if world.is_circle_walkable(try_x, 7.5):
		global_position.x = try_x.x
		moved = true
	var try_y := global_position + Vector2(0.0, step.y)
	if world.is_circle_walkable(try_y, 7.5):
		global_position.y = try_y.y
		moved = true
	return moved

func take_damage(amount: int, hit_dir: Vector2) -> void:
	hp -= amount
	_hurt_flash = 0.18
	_knockback_vel = hit_dir.normalized() * 165.0
	SfxManager.play("hit")
	EventBus.floating_text_requested.emit(global_position + Vector2(0, -18), "-%d" % amount, Color("#ffab91"))

	if behavior == "passive":
		state = "flee"
		_state_timer = 2.4
	else:
		_provoked = true
		if state != "windup":
			state = "chase"

	if hp <= 0:
		_die()

func _die() -> void:
	var world = GameManager.world_node
	if world != null:
		match creature_id:
			"wild_rabbit":
				world.spawn_dropped_item(global_position, "raw_meat", 1)
				if randf() < 0.5:
					world.spawn_dropped_item(global_position, "fiber", 1)
			"forest_slime":
				world.spawn_dropped_item(global_position,"bone_meal",1)
				world.spawn_dropped_item(global_position, "slime_gel", randi_range(1, 2))
				if randf() < 0.5:
					world.spawn_dropped_item(global_position, "raw_meat", 1)
			"rock_boar":
				world.spawn_dropped_item(global_position,"bone_meal",2)
				world.spawn_dropped_item(global_position, "raw_meat", 2)
				world.spawn_dropped_item(global_position, "stone", randi_range(1, 2))
				if randf() < 0.65:
					world.spawn_dropped_item(global_position, "iron_ore", randi_range(1, 2))
	queue_free()

func _draw() -> void:
	var tex := ArtDB.get_entity_texture(creature_id)
	if tex != null:
		var hop := absf(sin(_hop_phase)) * 3.0 if state in ["wander", "chase", "flee", "return"] else 0.0
		var col := Color(1.0, 0.35, 0.35, 1.0) if _hurt_flash > 0.0 else Color.WHITE
		if state == "windup":
			col = Color(1.0, 0.72, 0.45, 1.0)
		var sz := tex.get_size()
		draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y + 4.0 - hop), col)

	if hp < max_hp:
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-12, -26, 24, 3), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(-12, -26, 24 * ratio, 3), Color("#ef5350"))

	if state == "windup":
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-4, -30), "!", HORIZONTAL_ALIGNMENT_CENTER, 12, 14, Color("#ff5252"))
