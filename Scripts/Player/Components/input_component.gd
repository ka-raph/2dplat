class_name InputComponent
extends Node

@export var buffer_time: float = 0.25

const BUFFERED_ACTIONS: Array[StringName] = [&"attack1", &"parry", &"dash"]

var _pressed_at: Dictionary = {}
var _held: Dictionary = {}
var _last_press: Dictionary = {}
var _game_time: float = 0.0


func _process(delta: float) -> void:
	_game_time += delta


func last_press(action: StringName) -> float:
	return _last_press.get(action, -1000.0)


func now() -> float:
	return _game_time


func _unhandled_input(event: InputEvent) -> void:
	for action in BUFFERED_ACTIONS:
		if event is InputEventJoypadMotion:
			if event.is_action_pressed(action) and not _held.get(action, false):
				_held[action] = true
				_pressed_at[action] = _game_time
				_last_press[action] = _game_time
			elif event.is_action_released(action):
				_held[action] = false
		elif event.is_action_pressed(action):
			_pressed_at[action] = _game_time
			_last_press[action] = _game_time


func consume(action: StringName) -> bool:
	var pressed_at: float = _pressed_at.get(action, -1000.0)
	if _game_time - pressed_at <= buffer_time:
		_pressed_at.erase(action)
		return true
	return false


func get_input_direction_x() -> float:
	return signf(Input.get_axis("move_left", "move_right"))


func get_aim() -> int:
	var v := Input.get_axis("aim_up", "aim_down")
	if v <= -0.5:
		return -1
	if v >= 0.5:
		return 1
	return 0


func get_jump_input() -> bool:
	return Input.is_action_just_pressed("jump")


func get_jump_input_released() -> bool:
	return Input.is_action_just_released("jump")
