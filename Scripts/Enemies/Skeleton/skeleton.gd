class_name Skeleton
extends CharacterBody2D

signal enemy_facing_direction_changed(is_enemy_facing_right: bool)

@export var health: HealthComponent
@export var state_machine: StateMachine
@export var axe: Hitbox
@export var attack_range: float = 35.0
@export var gravity: float = 1000.0
@export var max_fall_speed: float = 500.0
@export var turn_delay: float = 0.35
@export var sight_range: float = 140.0
@export var sight_range_behind: float = 45.0
@export_group("Enemy Sense")
@export var feel_radius: float = 55.0
@export var hearing_radius: float = 90.0
@export var loud_hearing_radius: float = 160.0
@export var memory_time: float = 3.0
@export var share_radius: float = 100.0
@export_group("")
@export var feet_offset: float = 17.0
@export var ledge_look_ahead: float = 10.0
@export var ledge_drop_tolerance: float = 12.0

@onready var hurt_animation: AnimationPlayer = $HurtAnimation

var last_knockback: Vector2 = Vector2.ZERO
var is_facing_right: bool = true
var _behind_time: float = 0.0
var is_staggered: bool = false
var ignore_player_time: float = 0.0
var sense: EnemySense


func _ready() -> void:
	add_to_group("enemies")
	sense = EnemySense.attach(self, {
		"sight_range": sight_range, "sight_range_behind": sight_range_behind,
		"feel_radius": feel_radius, "hearing_radius": hearing_radius,
		"loud_hearing_radius": loud_hearing_radius, "memory_time": memory_time,
		"share_radius": share_radius,
	})
	_store_shape_positions()
	health.damaged.connect(_on_damaged)
	health.died.connect(func(): state_machine.change_state("Death"))


func _physics_process(delta: float) -> void:
	ignore_player_time = maxf(ignore_player_time - delta, 0.0)
	if is_on_floor():
		velocity.y = maxf(velocity.y, 0.0)
	else:
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()


func _on_damaged(_amount: float, knockback: Vector2) -> void:
	if sense:
		sense.alert()
	hurt_animation.play("hurt")
	last_knockback = knockback
	if health.is_dead():
		axe.set_deferred("monitoring", false)
		return

	var state := state_machine.current_state
	var swinging: bool = state != null and state.has_method("is_swinging") and state.is_swinging()
	if swinging and not health.last_hit_broke_poise:
		return
	var staggering: bool = state != null and state.has_method("is_staggering") and state.is_staggering()
	if staggering:
		return

	is_staggered = health.max_poise > 0.0 and health.last_hit_broke_poise
	axe.set_deferred("monitoring", false)
	state_machine.change_state("Hurt")


func on_parried(from_position: Vector2) -> void:
	if health.is_dead():
		return
	var away := signf(global_position.x - from_position.x)
	last_knockback = Vector2((away if away != 0.0 else 1.0) * 50.0, 0.0)
	health.poise = health.max_poise
	is_staggered = true
	axe.set_deferred("monitoring", false)
	hurt_animation.play("hurt")
	state_machine.change_state("Hurt")


func face_towards(target_x: float, sprite: AnimatedSprite2D) -> void:
	var dx := target_x - global_position.x
	if dx == 0.0:
		return
	sprite.flip_h = dx < 0
	var facing_right := dx > 0
	if facing_right != is_facing_right:
		is_facing_right = facing_right
		_mirror_shapes(not is_facing_right)
		enemy_facing_direction_changed.emit(is_facing_right)


func turn_towards(target_x: float, sprite: AnimatedSprite2D, delta: float) -> bool:
	var dx := target_x - global_position.x
	if absf(dx) < 2.0 or (dx > 0.0) == is_facing_right:
		_behind_time = 0.0
		return true
	_behind_time += delta
	if _behind_time >= turn_delay:
		_behind_time = 0.0
		face_towards(target_x, sprite)
		return true
	return false


func can_see(_target: Node2D) -> bool:
	return sense != null and sense.is_aware()


func is_in_front(point: Vector2) -> bool:
	return (point.x - global_position.x > 0.0) == is_facing_right


func is_path_blocked(dir: float) -> bool:
	if dir == 0.0 or not is_on_floor():
		return false
	var space := get_world_2d().direct_space_state
	var x := global_position.x + signf(dir) * ledge_look_ahead
	var feet_y := global_position.y + feet_offset
	var ray := PhysicsRayQueryParameters2D.create(Vector2(x, feet_y - 4.0), Vector2(x, feet_y + ledge_drop_tolerance), 1)
	ray.exclude = [get_rid()]
	if space.intersect_ray(ray).is_empty():
		return true
	var hit := KinematicCollision2D.new()
	if test_move(global_transform, Vector2(signf(dir) * 3.0, 0.0), hit):
		if not hit.get_collider() is CharacterBody2D and absf(hit.get_normal().x) > 0.7:
			return true
	return false


var _shape_base_x: Dictionary = {}


func _store_shape_positions() -> void:
	for s in find_children("*", "CollisionShape2D", true, false):
		if not s is FacingCollisionShape2D:
			_shape_base_x[s] = s.position.x


func _mirror_shapes(flipped: bool) -> void:
	for s in _shape_base_x:
		if is_instance_valid(s):
			s.position.x = -_shape_base_x[s] if flipped else _shape_base_x[s]
