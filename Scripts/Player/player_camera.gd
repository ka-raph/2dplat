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

var shake_offset: Vector2 = Vector2.ZERO
var _center: Vector2
var _lead: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _lead_dir: float = 1.0
var _peek_timer: float = 0.0
var _switch_timer: float = 0.0
var _player: Player


func _ready() -> void:
	_player = get_parent() as Player
	position_smoothing_enabled = false
	drag_horizontal_enabled = false
	drag_vertical_enabled = false
	snap()


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)

	var input_x := _player.input_component.get_input_direction_x()
	var steering := input_x != 0.0 and _player.movement_component.control_enabled and not _player.is_attacking
	if steering and signf(input_x) != _lead_dir:
		_switch_timer += real_delta
		if _switch_timer >= lead_switch_time:
			_lead_dir = signf(input_x)
			_switch_timer = 0.0
	else:
		_switch_timer = 0.0
	_lead = move_toward(_lead, _lead_dir * look_ahead_distance, look_ahead_distance * lead_change_speed * real_delta)

	var look_target := Vector2.ZERO
	var aim := _player.input_component.get_aim()
	var standing_still := _player.is_on_floor() and absf(_player.velocity.x) < 5.0 and not _player.is_attacking
	if aim != 0 and standing_still:
		_peek_timer += real_delta
	else:
		_peek_timer = 0.0
	if _peek_timer >= peek_hold_time:
		look_target.y = aim * peek_distance
	var stick := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
	if stick.length() > 0.25:
		look_target = stick.limit_length(1.0) * free_look_distance
	_look = _look.lerp(look_target, 1.0 - exp(-look_speed * real_delta))

	var anchor := _player.global_position + Vector2(0.0, vertical_bias)
	var target_x := anchor.x + _lead
	_center.x = lerpf(_center.x, target_x, 1.0 - exp(-follow_speed_x * real_delta))
	var dy := anchor.y - _center.y
	var target_y := _center.y
	if dy < -dead_zone_up:
		target_y = anchor.y + dead_zone_up
	elif dy > dead_zone_down:
		target_y = anchor.y - dead_zone_down
	if _player.is_on_floor():
		target_y = anchor.y
	_center.y = lerpf(_center.y, target_y, 1.0 - exp(-follow_speed_y * real_delta))


func _process(_delta: float) -> void:
	offset = _center - _player.global_position + _look + shake_offset if _player else shake_offset


func snap() -> void:
	if _player == null:
		return
	_lead = _lead_dir * look_ahead_distance
	_center = _player.global_position + Vector2(_lead, vertical_bias)
	_look = Vector2.ZERO
	offset = _center - _player.global_position + shake_offset
	reset_smoothing()
