class_name MovementComponent
extends Node

@export_subgroup("Settings")
@export var speed: float = 150.0
@export var ground_accel: float = 1800.0
@export var ground_decel: float = 2400.0
## Used on the ground when input points against current velocity (turning around).
@export var ground_turn: float = 3600.0
## Friction while knocked back, staggered or lunging in an attack, so those slides keep their length.
@export var slide_decel: float = 1200.0
@export var air_accel: float = 600.0
@export var air_decel: float = 1080.0
@export var gravity: float = 1000.0
@export var max_fall_speed: float = 450.0
@export var dash: float = 350.0

@export_subgroup("Nodes")
@export var player: Player
@export var input_component: InputComponent
@export var jump_component: JumpComponent

var speed_multiplier: float = 1.0
var control_enabled: bool = true
var can_turn: bool = true

var dash_velocity: float = 0.0


func handle_movement(delta: float) -> void:
	if player.is_dashing:
		player.move_and_slide()
		return
		
	var input_direction_x: float = input_component.get_input_direction_x() if control_enabled else 0.0
	var rate: float
	if player.is_on_floor():
		if not control_enabled or speed_multiplier < 1.0:
			rate = slide_decel
		elif input_direction_x == 0:
			rate = ground_decel
		elif signf(player.velocity.x) == -input_direction_x:
			rate = ground_turn
		else:
			rate = ground_accel
	else:
		rate = air_accel if input_direction_x != 0 else air_decel

	var mult: float = speed_multiplier if player.is_on_floor() else 1.0
	if player.wall_jump_lock <= 0.0:
		player.velocity.x = move_toward(player.velocity.x, input_direction_x * speed * mult, rate * delta)
	player.velocity.y = minf(player.velocity.y + gravity * delta, max_fall_speed)
	if player.is_wall_sliding:
		player.velocity.y = minf(player.velocity.y, player.wall_slide_speed)

	# Attacks lock facing so you can't spin around mid-swing.
	if can_turn:
		handle_horizontal_flip(input_direction_x)
	# No jumping while hurt or dead.
	if control_enabled and not player.is_wall_sliding:
		jump_component.handle_jump()
	player.move_and_slide()


func handle_horizontal_flip(move_direction: float) -> void:
	if move_direction == 0:
		return

	player.sprite.flip_h = false if move_direction > 0 else true
	player.update_facing_direction(!player.sprite.flip_h)


func handle_dashing(move_direction: float) -> void:
	dash_velocity = dash * move_direction
	player.velocity.x = dash_velocity
	player.velocity.y = 0
