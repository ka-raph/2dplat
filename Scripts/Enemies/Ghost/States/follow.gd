class_name GhostFollow
extends State

# Was CharacterBody2D but needed to be ghost so we can call is_stunned().
@export var ghost: Ghost
@export var move_speed: float = 55.0
@export var acceleration: float = 250.0
@export var can_charge: bool = false
@export var stop_distance: float = 4.0
@export var charge_min_distance: float = 30.0
@export var charge_max_distance: float = 110.0
var player: CharacterBody2D

func Enter():
	ghost.sprite.play("follow")
	player = get_tree().get_first_node_in_group("Player")

func Physics_Update(delta: float):
	if ghost.is_stunned() or not is_instance_valid(player):
		return
	var distance: float = player.global_position.distance_to(ghost.global_position)
	var direction: Vector2 = ghost.target_position - ghost.global_position

	if distance > 200:
		Transition(self, "Idle")
		return
	var is_facing_player := ghost.turn_towards(player.global_position.x, delta)
	if can_charge and is_facing_player and distance >= charge_min_distance and distance <= charge_max_distance \
			and Time.get_ticks_msec() >= ghost.charge_ready_at_ms:
		Transition(self, "Charge")
		return

	var target_velocity := Vector2.ZERO
	if direction.length() > stop_distance:
		target_velocity = direction.normalized() * move_speed
	ghost.velocity = ghost.velocity.move_toward(target_velocity, acceleration * delta)
