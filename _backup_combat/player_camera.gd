class_name PlayerCamera
extends Camera2D

@export_group("Look Ahead")
@export var look_ahead_distance: float = 22.0
@export_range(0.0, 1.0) var lag_compensation: float = 0.8
@export var lead_switch_time: float = 0.4
@export var vertical_bias: float = -10.0
@export_group("Looking Around")
@export var peek_distance: float = 55.0
@export var peek_hold_time: float = 0.35
@export var free_look_distance: Vector2 = Vector2(80.0, 60.0)
@export_group("Smoothing")
@export var look_speed: float = 1.8
@export var follow_speed: float = 7.0
@export_group("Dead Zone")
@export_range(0.0, 1.0) var dead_zone_horizontal: float = 0.05
@export_range(0.0, 1.0) var dead_zone_up: float = 0.25
@export_range(0.0, 1.0) var dead_zone_down: float = 0.12

var shake_offset: Vector2 = Vector2.ZERO
var _look: Vector2 = Vector2.ZERO
var _lead_dir: float = 1.0
var _peek_timer: float = 0.0
var _switch_timer: float = 0.0
var _player: Player


func _ready() -> void:
	_player = get_parent() as Player
	position_smoothing_enabled = true
	position_smoothing_speed = follow_speed
	drag_horizontal_enabled = true
	drag_vertical_enabled = true
	drag_horizontal_offset = 0.0
	drag_vertical_offset = 0.0
	drag_left_margin = dead_zone_horizontal
	drag_right_margin = dead_zone_horizontal
	drag_top_margin = dead_zone_up
	drag_bottom_margin = dead_zone_down
	_look = Vector2(look_ahead_distance, vertical_bias)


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
	var target := Vector2(_lead_dir * look_ahead_distance, vertical_bias)
	target.x += _player.velocity.x / follow_speed * lag_compensation

	var aim := _player.input_component.get_aim()
	var standing_still := _player.is_on_floor() and absf(_player.velocity.x) < 5.0 and not _player.is_attacking
	if aim != 0 and standing_still:
		_peek_timer += real_delta
	else:
		_peek_timer = 0.0
	if _peek_timer >= peek_hold_time:
		target.y = aim * peek_distance

	var stick := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
	if stick.length() > 0.25:
		target = stick.limit_length(1.0) * free_look_distance

	_look = _look.lerp(target, 1.0 - exp(-look_speed * real_delta))
	offset = _look + shake_offset


func snap() -> void:
	_look = Vector2(_lead_dir * look_ahead_distance, vertical_bias)
	offset = _look + shake_offset
	reset_smoothing()
