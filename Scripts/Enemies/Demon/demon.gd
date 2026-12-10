class_name Demon
extends CharacterBody2D

@export var sprite: AnimatedSprite2D
@export var health: HealthComponent
@export var state_machine: StateMachine
@export var first_attack_delay_min: float = 0.8
@export var first_attack_delay_max: float = 1.6
@export var turn_delay: float = 0.35
@export var sight_range: float = 170.0
@export var sight_range_behind: float = 60.0
@export_group("Enemy Sense")
@export var feel_radius: float = 70.0
@export var hearing_radius: float = 100.0
@export var loud_hearing_radius: float = 180.0
@export var memory_time: float = 3.0
@export var share_radius: float = 100.0
@export_group("Retreat")
@export var retreat_speed: float = 90.0
@export var retreat_time: float = 0.4
@export var retreat_lift: float = 0.35
@export_group("")

var last_knockback: Vector2 = Vector2.ZERO
var attack_ready_at_ms: int = 0
var _player: Node2D
var _behind_time: float = 0.0
var sense: EnemySense
var _retreat_left: float = 0.0
var _retreat_dir: Vector2 = Vector2.ZERO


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
	attack_ready_at_ms = Time.get_ticks_msec() + int(randf_range(first_attack_delay_min, first_attack_delay_max) * 1000.0)


func _physics_process(delta: float) -> void:
	var state := state_machine.current_state
	if state == null or not (state.name in [&"Hurt", &"Death"]):
		_apply_retreat(delta)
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
	if sense:
		sense.alert()
	last_knockback = knockback
	if not health.is_dead():
		state_machine.change_state("Hurt")
		start_retreat()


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


func can_see(_target: Node2D) -> bool:
	return sense != null and sense.is_aware()


var _shape_base_x: Dictionary = {}


func _store_shape_positions() -> void:
	for s in find_children("*", "CollisionShape2D", true, false):
		if not s is FacingCollisionShape2D:
			_shape_base_x[s] = s.position.x


func _mirror_shapes(flipped: bool) -> void:
	for s in _shape_base_x:
		if is_instance_valid(s):
			s.position.x = -_shape_base_x[s] if flipped else _shape_base_x[s]

func start_retreat() -> void:
	var p := get_tree().get_first_node_in_group("Player") as Node2D
	if not is_instance_valid(p):
		return
	var away := global_position - p.global_position
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	_retreat_dir = (away.normalized() + Vector2(0.0, -retreat_lift)).normalized()
	_retreat_left = retreat_time


func _apply_retreat(delta: float) -> void:
	if _retreat_left <= 0.0:
		return
	_retreat_left -= delta
	velocity = _retreat_dir * retreat_speed * lerpf(0.4, 1.0, clampf(_retreat_left / retreat_time, 0.0, 1.0))
