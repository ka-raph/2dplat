class_name SlimeEnemy
extends SimpleEnemy

@export var ooze_speed: float = 14.0
@export var chase_speed: float = 30.0
@export var attack_range: float = 56.0
@export var attack_cooldown: float = 1.2
@export var crouch_time: float = 0.3
@export var turn_pause: float = 0.18
@export var hop_speed: float = 110.0
@export var hop_velocity: float = 200.0
@export var wobble_amount: float = 0.07
@export var wobble_speed: float = 9.0
@export_group("Walls")
@export var can_climb_walls: bool = true
@export var climb_chance: float = 0.5
@export var crawl_speed: float = 18.0
@export var wall_leap_range: float = 140.0
@export var wall_leap_speed: float = 120.0
@export var wall_leap_lift: float = 110.0
@export var wall_regrab_delay: float = 0.4
@export_group("")

enum Phase { REST, CROUCH, AIR, WALL }

var phase: Phase = Phase.REST
var wall_side: float = 0.0
var _timer: float = 0.0
var _hop_dir: float = 1.0
var _chasing: bool = false
var _attacking: bool = false
var _attack_cd: float = 0.0
var _crawl_dir: float = -1.0
var _crawl_pause: float = 0.0
var _regrab_timer: float = 0.0
var _wall_crouching: bool = false
var _climb_timer: float = 0.0
var _climb_dir: float = 0.0
var _wall_grace: float = 0.0
var _wander_pause: float = 0.0
var _wander_time: float = 2.0
var _wall_rolled: bool = false
var _wobble_t: float = 0.0


func _enemy_ready() -> void:
	_wander_pause = randf_range(0.3, 1.2)
	if absf(rotation) < 0.1:
		return
	var feet := Vector2.DOWN.rotated(rotation)
	var middle := global_position + Vector2(0.0, -center_height).rotated(rotation)
	rotation = 0.0
	global_position = middle + Vector2(0.0, center_height)
	reset_physics_interpolation()
	if can_climb_walls and absf(feet.x) > 0.7:
		_attach(signf(feet.x))


func _behave(delta: float) -> void:
	_behave_inner(delta)
	_apply_flip()
	_wobble(delta)


func _behave_inner(delta: float) -> void:
	_regrab_timer = maxf(_regrab_timer - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	match phase:
		Phase.REST:
			_ground_behave(delta)
		Phase.CROUCH:
			velocity.x = 0.0
			_timer -= delta
			if _timer <= 0.0:
				velocity = Vector2(_hop_dir * hop_speed, -hop_velocity)
				_attacking = true
				phase = Phase.AIR
				play(&"jump")
		Phase.AIR:
			if _climb_timer > 0.0:
				_climb_timer -= delta
				velocity.x = _climb_dir * 60.0
			if _try_grab_wall():
				return
			if is_on_floor() and velocity.y >= 0.0:
				velocity.x = 0.0
				phase = Phase.REST
				if _attacking:
					_attacking = false
					_attack_cd = attack_cooldown
					sprite.play(&"land")
		Phase.WALL:
			_wall_behave(delta)


func _ground_behave(delta: float) -> void:
	if not is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 200.0 * delta)
		_try_grab_wall()
		return
	if sprite.animation == &"land" and sprite.is_playing():
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		return
	if is_aware():
		_chasing = true
		var p := get_player()
		var dx := p.global_position.x - global_position.x
		var dir := signf(dx) if dx != 0.0 else facing()
		var level := absf(p.global_position.y - global_position.y) < 40.0
		if level and absf(dx) <= attack_range and _attack_cd <= 0.0:
			_start_crouch(dir)
			return
		if turn_towards(p.global_position.x, delta) and absf(dx) > 10.0:
			_ooze(dir, chase_speed, delta, p.global_position.y < global_position.y - 20.0)
		else:
			_stop(delta)
		return
	_chasing = false
	_wander(delta)


func _ooze(dir: float, speed: float, delta: float, may_climb: bool) -> void:
	if can_walk(dir):
		face_dir(dir)
		velocity.x = move_toward(velocity.x, dir * speed, 200.0 * delta)
		play(&"idle")
	elif may_climb and can_climb_walls and wall_ahead(dir):
		_attach(dir)
	else:
		_stop(delta)


func _stop(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
	play(&"idle")


func _wander(delta: float) -> void:
	if _wander_pause > 0.0:
		_wander_pause -= delta
		_stop(delta)
		return
	var dir := _patrol_dir
	if can_climb_walls and wall_ahead(dir):
		if not _wall_rolled:
			_wall_rolled = true
			if randf() < climb_chance:
				_attach(dir)
				return
	else:
		_wall_rolled = false
	if not can_walk(dir):
		_patrol_dir = -dir
		_wander_pause = randf_range(0.6, 1.4)
		_wall_rolled = false
		_stop(delta)
		return
	_ooze(dir, ooze_speed, delta, false)
	_wander_time -= delta
	if _wander_time <= 0.0:
		_wander_time = randf_range(2.0, 4.0)
		_wander_pause = randf_range(0.8, 2.0)
		if randf() < 0.4:
			_patrol_dir = -dir


func _start_crouch(dir: float) -> void:
	var turning := dir != facing()
	face_dir(dir)
	_hop_dir = dir
	velocity.x = 0.0
	phase = Phase.CROUCH
	_timer = crouch_time + (turn_pause if turning else 0.0)
	play(&"crouch")


func _wobble(delta: float) -> void:
	var moving := (phase == Phase.REST and is_on_floor() and absf(velocity.x) > 2.0) \
			or (phase == Phase.WALL and absf(velocity.y) > 2.0)
	if moving:
		_wobble_t += delta * wobble_speed
		var w := sin(_wobble_t) * wobble_amount
		sprite.scale = Vector2(1.0 + w, 1.0 - w)
		sprite.speed_scale = 1.6
	else:
		sprite.scale = sprite.scale.lerp(Vector2.ONE, minf(delta * 12.0, 1.0))
		sprite.speed_scale = 1.0


func _apply_flip() -> void:
	if phase == Phase.WALL:
		var want_up: bool
		if _wall_crouching or is_aware():
			want_up = player_center().y < center().y
		else:
			want_up = _crawl_dir < 0.0
		sprite.flip_h = (not want_up) if wall_side < 0.0 else want_up
		return
	sprite.flip_h = is_facing_right != (sprite.animation == &"jump")


func _try_grab_wall() -> bool:
	if not can_climb_walls or _regrab_timer > 0.0 or is_on_floor():
		return false
	var side := 0.0
	if is_on_wall():
		side = -signf(get_wall_normal().x)
	elif wall_ahead(1.0, 2.0):
		side = 1.0
	elif wall_ahead(-1.0, 2.0):
		side = -1.0
	if side == 0.0:
		return false
	_attach(side)
	return true


func _attach(side: float) -> void:
	phase = Phase.WALL
	wall_side = side
	_wall_grace = 0.15
	use_gravity = false
	velocity = Vector2.ZERO
	move_and_collide(Vector2(side * 8.0, 0.0))
	_crawl_dir = -1.0 if is_on_floor() or randf() < 0.6 else 1.0
	_crawl_pause = 0.3
	_wall_crouching = false
	_timer = randf_range(0.5, 1.0)
	sprite.rotation = -wall_side * PI * 0.5
	sprite.position = Vector2(wall_side * _half_width(), -center_height)
	play(&"land")


func _detach() -> void:
	if phase == Phase.WALL:
		_regrab_timer = wall_regrab_delay
	use_gravity = true
	wall_side = 0.0
	sprite.rotation = 0.0
	sprite.position = Vector2.ZERO


func _wall_behave(delta: float) -> void:
	if _wall_grace > 0.0:
		_wall_grace -= delta
		velocity = Vector2(wall_side * 10.0, 0.0)
		play(&"idle")
		return
	if not wall_ahead(wall_side, 3.0) and not _wall_at(-2.0):
		if _wall_at(6.0):
			_climb_over()
			return
		_detach()
		phase = Phase.AIR
		return
	if is_on_floor() and _crawl_dir > 0.0:
		_detach()
		phase = Phase.REST
		_wander_pause = 0.4
		return
	if is_aware():
		var p := get_player()
		var dx := p.global_position.x - global_position.x
		var facing_away_from_wall := signf(dx) == -wall_side
		if facing_away_from_wall and _attack_cd <= 0.0 and center().distance_to(player_center()) <= wall_leap_range:
			velocity = Vector2(wall_side * 10.0, 0.0)
			if _wall_crouching:
				_timer -= delta
				if _timer <= 0.0:
					_leap_off(p)
				return
			_timer -= delta
			if _timer <= 0.0:
				_wall_crouching = true
				_timer = crouch_time
				play(&"crouch")
			return
	_wall_crouching = false
	if _crawl_pause > 0.0:
		_crawl_pause -= delta
		velocity = Vector2(wall_side * 10.0, 0.0)
		play(&"idle")
		return
	var wall_continues := _wall_at(-2.0 if _crawl_dir < 0.0 else 10.0 - center_height)
	if not wall_continues:
		if _crawl_dir < 0.0:
			_climb_over()
			return
		if _ground_below():
			_detach()
			phase = Phase.REST
			_wander_pause = 0.4
			return
		_crawl_dir = -_crawl_dir
		_crawl_pause = randf_range(0.4, 1.0)
		return
	if is_on_ceiling() and _crawl_dir < 0.0:
		_crawl_dir = 1.0
		_crawl_pause = randf_range(0.4, 1.0)
		return
	velocity = Vector2(wall_side * 10.0, _crawl_dir * crawl_speed)
	play(&"idle")
	if randf() < delta * 0.3:
		_crawl_pause = randf_range(0.5, 1.2)
		if randf() < 0.4:
			_crawl_dir = -_crawl_dir


func _wall_at(height: float) -> bool:
	var probe := global_position + Vector2(0.0, height)
	var query := PhysicsRayQueryParameters2D.create(probe, probe + Vector2(wall_side * (_half_width() + 4.0), 0.0), LAYER_WALLS)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _ground_below() -> bool:
	var from := global_position + Vector2(0.0, -2.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 6.0), LAYER_WALLS)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _leap_off(p: Node2D) -> void:
	var dir := -wall_side
	_detach()
	_chasing = true
	_attacking = true
	var drop := clampf((p.global_position.y - global_position.y) / 100.0, -0.5, 1.0)
	velocity = Vector2(dir * wall_leap_speed, -wall_leap_lift * (1.0 - drop * 0.6))
	face_dir(dir)
	phase = Phase.AIR
	play(&"jump")


func _climb_over() -> void:
	var side := wall_side
	_detach()
	_regrab_timer = 0.6
	_climb_dir = side
	_climb_timer = 0.3
	move_and_collide(Vector2(0.0, -4.0))
	velocity = Vector2(side * 60.0, -110.0)
	face_dir(side)
	phase = Phase.AIR
	play(&"idle")


func _interrupt() -> void:
	_climb_timer = 0.0
	_attacking = false
	_attack_cd = maxf(_attack_cd, 0.6)
	_detach()
	sprite.scale = Vector2.ONE
	sprite.speed_scale = 1.0
	phase = Phase.REST
