class_name BatEnemy
extends SimpleEnemy

@export var start_hanging: bool = true
@export var wake_distance: float = 110.0
@export var cruise_height: float = 40.0
@export var cruise_distance: float = 36.0
@export var cruise_speed: float = 70.0
@export var cruise_accel: float = 320.0
@export var cruise_time_min: float = 1.0
@export var cruise_time_max: float = 1.8
@export var windup_time: float = 0.3
@export var swoop_speed: float = 160.0
@export var swoop_time: float = 0.65
@export var rise_time: float = 0.45
@export var return_speed: float = 50.0

enum Phase { HANG, WAKE, CRUISE, WINDUP, SWOOP, RISE, RETURN }

var phase: Phase = Phase.CRUISE
var home: Vector2
var _timer: float = 0.0
var _dir: Vector2 = Vector2.DOWN


func _enemy_ready() -> void:
	home = global_position
	if start_hanging:
		phase = Phase.HANG
		play(&"hang")
	else:
		phase = Phase.CRUISE
		play(&"fly")


func _behave(delta: float) -> void:
	sprite.offset.x = 0.0
	match phase:
		Phase.HANG:
			velocity = Vector2.ZERO
			play(&"hang")
			if is_aware() and center().distance_to(player_center()) <= wake_distance:
				phase = Phase.WAKE
				_timer = 0.3
				velocity = Vector2(0.0, 50.0)
				play(&"fly")
		Phase.WAKE:
			play(&"fly")
			velocity = velocity.move_toward(Vector2.ZERO, 200.0 * delta)
			_timer -= delta
			if _timer <= 0.0:
				_to_cruise()
		Phase.CRUISE:
			play(&"fly")
			if not is_aware():
				phase = Phase.RETURN
				return
			var p := player_center()
			var side := signf(center().x - p.x)
			if side == 0.0:
				side = 1.0
			var spot := p + Vector2(side * cruise_distance, -cruise_height)
			var offset := spot - center()
			var target := offset.normalized() * minf(cruise_speed, offset.length() * 4.0) if offset.length() > 2.0 else Vector2.ZERO
			velocity = velocity.move_toward(target, cruise_accel * delta)
			face(p.x)
			_timer -= delta
			if _timer <= 0.0 and has_line_of_sight_to_player():
				phase = Phase.WINDUP
				_timer = windup_time
		Phase.WINDUP:
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			sprite.offset.x = randf_range(-1.0, 1.0)
			face(player_center().x)
			_timer -= delta
			if _timer <= 0.0:
				_dir = (player_center() - center()).normalized()
				phase = Phase.SWOOP
				_timer = swoop_time
		Phase.SWOOP:
			velocity = _dir * swoop_speed
			_timer -= delta
			if _timer <= 0.0 or get_slide_collision_count() > 0:
				phase = Phase.RISE
				_timer = rise_time
				velocity = Vector2(_dir.x * 50.0, -90.0)
		Phase.RISE:
			velocity = velocity.move_toward(Vector2(0.0, -40.0), 300.0 * delta)
			_timer -= delta
			if _timer <= 0.0:
				_to_cruise()
		Phase.RETURN:
			play(&"fly")
			if is_aware():
				_to_cruise()
				return
			var to_home := home - global_position
			if to_home.length() < 3.0:
				global_position = home
				velocity = Vector2.ZERO
				phase = Phase.HANG if start_hanging else Phase.CRUISE
				return
			velocity = velocity.move_toward(to_home.normalized() * return_speed, cruise_accel * delta)
			face(home.x)


func _to_cruise() -> void:
	phase = Phase.CRUISE
	_timer = randf_range(cruise_time_min, cruise_time_max)


func _interrupt() -> void:
	sprite.offset.x = 0.0
	if phase != Phase.HANG:
		_to_cruise()
	else:
		phase = Phase.WAKE
		_timer = 0.2
