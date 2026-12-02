class_name Ghost
extends CharacterBody2D

@onready var hurt_animation: AnimationPlayer = $HurtAnimation

@export var sprite: AnimatedSprite2D
@export var health: HealthComponent
@export var stun_time: float = 0.2
@export var knockback_friction: float = 1200.0
@export var parry_stun_time: float = 0.8
@export var reaction_speed: float = 5.0
@export var turn_delay: float = 0.35
@export var sight_range: float = 100.0
@export var sight_range_behind: float = 35.0

var stun_timer: float = 0.0
var charge_ready_at_ms: int = 0
var target_position: Vector2
var _player: Node2D
var is_facing_right: bool = true
var _behind_time: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	_store_shape_positions()
	health.damaged.connect(_on_damaged)
	health.died.connect(func():
		# Sfx.play("ghost_charge", global_position, 0.0, 0.6)
		queue_free())
	charge_ready_at_ms = Time.get_ticks_msec() + randi_range(600, 1500)


func _physics_process(delta: float) -> void:
	_update_target_position(delta)
	if is_stunned():
		stun_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	move_and_slide()


func on_parried(from_position: Vector2) -> void:
	var away := (global_position - from_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	velocity = away * 220.0
	stun_timer = parry_stun_time
	hurt_animation.play("hurt")


func is_stunned() -> bool:
	return stun_timer > 0.0


func _on_damaged(_amount: float, knockback: Vector2) -> void:
	hurt_animation.play("hurt")
	velocity = knockback
	stun_timer = stun_time


func _update_target_position(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player")
		if not is_instance_valid(_player):
			return
		target_position = _player.global_position
	target_position = target_position.lerp(_player.global_position, 1.0 - exp(-reaction_speed * delta))


func face_towards(target_x: float) -> void:
	var dx := target_x - global_position.x
	if absf(dx) < 1.0:
		return
	is_facing_right = dx > 0.0
	sprite.flip_h = not is_facing_right
	_mirror_shapes(not is_facing_right)


func turn_towards(target_x: float, delta: float) -> bool:
	var dx := target_x - global_position.x
	if absf(dx) < 2.0 or (dx > 0.0) == is_facing_right:
		_behind_time = 0.0
		return true
	_behind_time += delta
	if _behind_time >= turn_delay:
		_behind_time = 0.0
		face_towards(target_x)
		return true
	return false


func is_in_front(point: Vector2) -> bool:
	return (point.x - global_position.x > 0.0) == is_facing_right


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
