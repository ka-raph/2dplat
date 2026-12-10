class_name PlayerCamera
extends Camera2D

@export_group("Look Ahead")
@export var look_ahead_distance: float = 12.0
@export var lead_switch_time: float = 0.4
@export var lead_change_speed: float = 1.5
@export var vertical_bias: float = -10.0
@export_group("Looking Around")
@export var peek_distance: float = 55.0
@export var peek_hold_time: float = 0.35
@export var free_look_distance: Vector2 = Vector2(80.0, 60.0)
@export var look_speed: float = 3.0
@export_group("Follow")
@export var follow_speed_x: float = 25.0
@export var follow_speed_y: float = 5.0
@export var dead_zone_up: float = 28.0
@export var dead_zone_down: float = 10.0
@export_group("Falling")
@export var fall_look_distance: float = 55.0
@export var fall_look_start_speed: float = 400.0
@export var fall_follow_speed: float = 16.0
@export var fall_look_change_speed: float = 6.0

var shake_offset: Vector2 = Vector2.ZERO
var _center: Vector2
var _lead: float = 0.0
var _lead_target: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _look_target: Vector2 = Vector2.ZERO
var _lead_dir: float = 1.0
var _peek_timer: float = 0.0
var _switch_timer: float = 0.0
var _on_floor: bool = true
var _fall_speed: float = 0.0
var _fall_look: float = 0.0
var _prev_pos: Vector2
var _cur_pos: Vector2
var _player: Player


func _ready() -> void:
	_player = get_parent() as Player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	position_smoothing_enabled = false
	drag_horizontal_enabled = false
	drag_vertical_enabled = false
	offset = Vector2.ZERO
	snap()


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	_prev_pos = _cur_pos
	_cur_pos = _player.global_position
	_on_floor = _player.is_on_floor()
	_fall_speed = 0.0 if _on_floor else maxf(_player.velocity.y, 0.0)

	var input_x := _player.input_component.get_input_direction_x()
	var steering := input_x != 0.0 and _player.movement_component.control_enabled and not _player.is_attacking
	if steering and signf(input_x) != _lead_dir:
		_switch_timer += real_delta
		if _switch_timer >= lead_switch_time:
			_lead_dir = signf(input_x)
			_switch_timer = 0.0
	else:
		_switch_timer = 0.0
	_lead_target = _lead_dir * look_ahead_distance

	_look_target = Vector2.ZERO
	var aim := _player.input_component.get_aim()
	var standing_still := _on_floor and absf(_player.velocity.x) < 5.0 and not _player.is_attacking
	if aim != 0 and standing_still:
		_peek_timer += real_delta
	else:
		_peek_timer = 0.0
	if _peek_timer >= peek_hold_time:
		_look_target.y = aim * peek_distance
	var stick := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
	if stick.length() > 0.25:
		_look_target = stick.limit_length(1.0) * free_look_distance


func _process(delta: float) -> void:
	if _player == null:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	var fraction := Engine.get_physics_interpolation_fraction()
	var player_pos := _prev_pos.lerp(_cur_pos, fraction)

	_lead = move_toward(_lead, _lead_target, look_ahead_distance * lead_change_speed * real_delta)
	_look = _look.lerp(_look_target, 1.0 - exp(-look_speed * real_delta))

	var max_fall := maxf(_player.movement_component.max_fall_speed, fall_look_start_speed + 1.0)
	var fall_t := clampf((_fall_speed - fall_look_start_speed) / (max_fall - fall_look_start_speed), 0.0, 1.0)
	_fall_look = lerpf(_fall_look, fall_t * fall_look_distance, 1.0 - exp(-fall_look_change_speed * real_delta))

	var anchor := player_pos + Vector2(0.0, vertical_bias)
	_center.x = lerpf(_center.x, anchor.x + _lead, 1.0 - exp(-follow_speed_x * real_delta))
	var target_y := _center.y
	var dy := anchor.y - _center.y
	var speed_y := follow_speed_y
	if fall_t > 0.0 or _fall_look > 1.0:
		speed_y = lerpf(follow_speed_y, fall_follow_speed, maxf(fall_t, _fall_look / fall_look_distance))
		target_y = anchor.y + _fall_look + _fall_speed / speed_y * fall_t
	elif _on_floor:
		target_y = anchor.y
	elif dy < -dead_zone_up:
		target_y = anchor.y + dead_zone_up
	elif dy > dead_zone_down:
		target_y = anchor.y - dead_zone_down
	_center.y = lerpf(_center.y, target_y, 1.0 - exp(-speed_y * real_delta))

	global_position = _center + _look + shake_offset


func snap() -> void:
	if _player == null:
		return
	_cur_pos = _player.global_position
	_prev_pos = _cur_pos
	_lead = _lead_dir * look_ahead_distance
	_lead_target = _lead
	_center = _cur_pos + Vector2(_lead, vertical_bias)
	_look = Vector2.ZERO
	_fall_look = 0.0
	_fall_speed = 0.0
	global_position = _center + shake_offset
	reset_smoothing()
