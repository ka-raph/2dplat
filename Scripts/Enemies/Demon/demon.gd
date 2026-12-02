class_name Demon
extends CharacterBody2D

@export var sprite: AnimatedSprite2D
@export var health: HealthComponent
@export var state_machine: StateMachine
@export var first_attack_delay_min: float = 0.8
@export var first_attack_delay_max: float = 1.6
@export var turn_delay: float = 0.35
@export var sight_range: float = 150.0
@export var sight_range_behind: float = 45.0

var last_knockback: Vector2 = Vector2.ZERO
var attack_ready_at_ms: int = 0
var _player: Node2D
var _behind_time: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	_store_shape_positions()
	health.damaged.connect(_on_damaged)
	health.died.connect(func(): state_machine.change_state("Death"))
	attack_ready_at_ms = Time.get_ticks_msec() + int(randf_range(first_attack_delay_min, first_attack_delay_max) * 1000.0)


func _physics_process(_delta: float) -> void:
	move_and_slide()


func get_player() -> Node2D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player")
	return _player


func face(target_x: float) -> void:
	if absf(target_x - global_position.x) > 2.0:
		sprite.flip_h = target_x > global_position.x
		_mirror_shapes(sprite.flip_h)


func is_facing_right() -> bool:
	return sprite.flip_h


func _on_damaged(_amount: float, knockback: Vector2) -> void:
	last_knockback = knockback
	if not health.is_dead():
		state_machine.change_state("Hurt")


func on_parried(from_position: Vector2) -> void:
	if health.is_dead():
		return
	last_knockback = (global_position - from_position).normalized() * 200.0
	state_machine.change_state("Hurt")


func turn_towards(target_x: float, delta: float) -> bool:
	var dx := target_x - global_position.x
	if absf(dx) < 2.0 or (dx > 0.0) == is_facing_right():
		_behind_time = 0.0
		return true
	_behind_time += delta
	if _behind_time >= turn_delay:
		_behind_time = 0.0
		face(target_x)
		return true
	return false


func is_in_front(point: Vector2) -> bool:
	return (point.x - global_position.x > 0.0) == is_facing_right()


func can_see(target: Node2D) -> bool:
	var d := target.global_position.distance_to(global_position)
	return d < (sight_range if is_in_front(target.global_position) else sight_range_behind)


var _shape_base_x: Dictionary = {}


func _store_shape_positions() -> void:
	for s in find_children("*", "CollisionShape2D", true, false):
		if not s is FacingCollisionShape2D:
			_shape_base_x[s] = s.position.x


func _mirror_shapes(flipped: bool) -> void:
	for s in _shape_base_x:
		if is_instance_valid(s):
			s.position.x = -_shape_base_x[s] if flipped else _shape_base_x[s]
