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
@export var sight_range: float = 130.0
@export var sight_range_behind: float = 50.0
@export_group("Enemy Sense")
@export var feel_radius: float = 60.0
@export var hearing_radius: float = 90.0
@export var loud_hearing_radius: float = 160.0
@export var memory_time: float = 3.0
@export var share_radius: float = 100.0
@export_group("Retreat")
@export var retreat_speed: float = 90.0
@export var retreat_time: float = 0.4
@export var retreat_lift: float = 0.35
@export_group("Bob")
@export var bob_height: float = 3.0
@export var bob_speed: float = 2.5
@export_group("Orbs")
@export var max_orbit_orbs: int = 3
@export var orbit_radius: float = 16.0
@export var orbit_speed: float = 3.0
@export var orbit_lifetime: float = 7.0
@export var orb_damage: float = 1.0
@export_group("")

var stun_timer: float = 0.0
var charge_ready_at_ms: int = 0
var target_position: Vector2
var _player: Node2D
var is_facing_right: bool = true
var _behind_time: float = 0.0
var sense: EnemySense
var orbit_orbs: Array = []
var _orbit_angle: float = 0.0
var _burst_count: int = 0
var _bob_t: float = 0.0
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
	_bob_t = randf() * TAU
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
	else:
		_apply_retreat(delta)
	move_and_slide()
	_apply_bob(delta)
	_update_orbit(delta)


func _apply_bob(delta: float) -> void:
	var before := sin(_bob_t) * bob_height
	_bob_t = fmod(_bob_t + delta * bob_speed, TAU)
	move_and_collide(Vector2(0.0, sin(_bob_t) * bob_height - before))


func is_aggressive() -> bool:
	return orbit_orbs.size() > 0


func shoot_orb(target: Vector2, speed: float) -> void:
	var orb := GhostOrb.new()
	orb.velocity = (target - global_position).normalized() * speed
	orb.damage = orb_damage
	get_parent().add_child(orb)
	orb.global_position = global_position
	orb.reset_physics_interpolation()


func can_add_orbit_orb() -> bool:
	return orbit_orbs.size() < max_orbit_orbs and (orbit_orbs.is_empty() or _burst_count < max_orbit_orbs)


func add_orbit_orb() -> void:
	if not can_add_orbit_orb():
		return
	if orbit_orbs.is_empty():
		_burst_count = 0
	_burst_count += 1
	var orb := GhostOrb.new()
	orb.orbiting = true
	orb.lifetime = orbit_lifetime
	orb.damage = orb_damage
	add_child(orb)
	orbit_orbs.append(orb)
	orb.popped.connect(func(): orbit_orbs.erase(orb))
	_place_orbit_orbs()
	orb.reset_physics_interpolation()


func _update_orbit(delta: float) -> void:
	for i in range(orbit_orbs.size() - 1, -1, -1):
		if not is_instance_valid(orbit_orbs[i]):
			orbit_orbs.remove_at(i)
	if orbit_orbs.is_empty():
		return
	_orbit_angle = fmod(_orbit_angle + orbit_speed * delta, TAU)
	_place_orbit_orbs()


func _place_orbit_orbs() -> void:
	var count := orbit_orbs.size()
	for i in count:
		orbit_orbs[i].position = Vector2.from_angle(_orbit_angle + TAU * i / count) * orbit_radius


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
	if sense:
		sense.alert()
	hurt_animation.play("hurt")
	velocity = knockback
	stun_timer = stun_time
	if not health.is_dead():
		start_retreat()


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
