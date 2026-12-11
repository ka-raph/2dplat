class_name GhostFollow
extends State

@export var ghost: Ghost
@export var move_speed: float = 55.0
@export var acceleration: float = 250.0
@export var can_charge: bool = false
@export var stop_distance: float = 4.0
@export var charge_min_distance: float = 30.0
@export var charge_max_distance: float = 110.0
@export_group("Keep Away")
@export var keep_distance: float = 60.0
@export var keep_tolerance: float = 12.0
@export var hover_height: float = 18.0
@export var retreat_speed: float = 45.0
@export_group("Orbs")
@export var shoot_cooldown_min: float = 1.6
@export var shoot_cooldown_max: float = 2.6
@export var shoot_windup: float = 0.35
@export var shot_speed: float = 170.0
@export var orbit_chance: float = 0.35
@export var shoot_range: float = 150.0
@export var windup_tint: Color = Color(1.4, 0.7, 1.8)
@export_group("Aggressive")
@export var aggressive_speed: float = 70.0
@export_group("")

var player: CharacterBody2D
var _shoot_timer: float = 0.0
var _windup: float = -1.0


func Enter():
	ghost.sprite.play("follow")
	player = get_tree().get_first_node_in_group("Player")
	_shoot_timer = randf_range(0.6, 1.4)
	_windup = -1.0


func Physics_Update(delta: float):
	if ghost.is_stunned() or not is_instance_valid(player):
		_cancel_windup()
		return
	var to_player: Vector2 = player.global_position - ghost.global_position
	var distance: float = to_player.length()

	if distance > 200 and not ghost.sense.is_aware():
		Transition(self, "Idle")
		return
	var is_facing_player := ghost.turn_towards(player.global_position.x, delta)
	if can_charge and is_facing_player and distance >= charge_min_distance and distance <= charge_max_distance \
			and Time.get_ticks_msec() >= ghost.charge_ready_at_ms:
		Transition(self, "Charge")
		return

	var target_velocity := Vector2.ZERO
	if ghost.is_aggressive():
		var direction: Vector2 = ghost.target_position - ghost.global_position
		if direction.length() > stop_distance:
			target_velocity = direction.normalized() * aggressive_speed
	else:
		target_velocity = _keep_away_velocity(to_player)
	_update_shooting(delta, distance)
	ghost.velocity = ghost.velocity.move_toward(target_velocity, acceleration * delta)


func Exit():
	_cancel_windup()


func _keep_away_velocity(to_player: Vector2) -> Vector2:
	var side := -signf(to_player.x)
	if side == 0.0:
		side = -1.0 if ghost.is_facing_right else 1.0
	var spot: Vector2 = ghost.target_position + Vector2(side * keep_distance, -hover_height)
	var offset: Vector2 = spot - ghost.global_position
	if offset.length() < keep_tolerance * 0.5:
		return Vector2.ZERO
	var speed := move_speed
	if to_player.length() < keep_distance - keep_tolerance:
		speed = retreat_speed
	return offset.normalized() * minf(speed, offset.length() * 3.0)


func _update_shooting(delta: float, distance: float) -> void:
	if _windup >= 0.0:
		_windup -= delta
		ghost.sprite.offset = Vector2(randf_range(-0.6, 0.6), 0.0)
		if _windup < 0.0:
			_release()
		return
	_shoot_timer -= delta
	if _shoot_timer > 0.0 or distance > shoot_range or not ghost.sense.is_aware():
		return
	if ghost.is_aggressive() and not ghost.can_add_orbit_orb():
		_shoot_timer = shoot_cooldown_min
		return
	_windup = shoot_windup
	ghost.sprite.modulate = windup_tint


func _release() -> void:
	_cancel_windup()
	_shoot_timer = randf_range(shoot_cooldown_min, shoot_cooldown_max)
	if ghost.is_aggressive() or (randf() < orbit_chance and ghost.can_add_orbit_orb()):
		ghost.add_orbit_orb()
	else:
		ghost.shoot_orb(player.global_position, shot_speed)


func _cancel_windup() -> void:
	_windup = -1.0
	ghost.sprite.modulate = Color.WHITE
	ghost.sprite.offset = Vector2.ZERO
