class_name SimpleEnemy
extends CharacterBody2D

const HURT_SHADER := preload("res://Shaders/enemyHurt.gdshader")
const LAYER_WALLS := 1

@export var sprite: AnimatedSprite2D
@export var health: HealthComponent
@export var contact_hitbox: Hitbox
@export var attack_hitbox: Hitbox
@export var flying: bool = false
@export var native_facing_right: bool = true
@export var center_height: float = 8.0
@export var gravity: float = 900.0
@export var max_fall_speed: float = 450.0
@export var stun_time: float = 0.25
@export var parry_stun_time: float = 0.8
@export var knockback_scale: float = 1.0
@export var knockback_friction: float = 900.0
@export var turn_delay: float = 0.25
@export var death_fade_time: float = 0.5
@export var hurt_flash_color: Color = Color(0.76, 0.25, 0.23)
@export_group("Enemy Sense")
@export var sight_range: float = 130.0
@export var sight_range_behind: float = 45.0
@export var feel_radius: float = 50.0
@export var hearing_radius: float = 90.0
@export var loud_hearing_radius: float = 150.0
@export var memory_time: float = 3.0
@export var share_radius: float = 100.0
@export_group("Retreat")
@export var retreat_on_hit: bool = false
@export var retreat_speed: float = 90.0
@export var retreat_time: float = 0.4
@export var retreat_lift: float = 0.35
@export_group("")

var sense: EnemySense
var is_facing_right: bool = true
var stun_timer: float = 0.0
var dead: bool = false
var use_gravity: bool = true
var _behind_time: float = 0.0
var _retreat_left: float = 0.0
var _retreat_dir: Vector2 = Vector2.ZERO
var _shape_base_x: Dictionary = {}
var _flash_tween: Tween
var _material: ShaderMaterial
var _player: Node2D
var _patrol_dir: float = 1.0
var _patrol_pause: float = 0.0
var _patrol_walk: float = 2.0


func _ready() -> void:
	add_to_group("enemies")
	sense = EnemySense.attach(self, {
		"sight_range": sight_range, "sight_range_behind": sight_range_behind,
		"feel_radius": feel_radius, "hearing_radius": hearing_radius,
		"loud_hearing_radius": loud_hearing_radius, "memory_time": memory_time,
		"share_radius": share_radius, "eye_offset": Vector2(0.0, -center_height),
	})
	for s in find_children("*", "CollisionShape2D", true, false):
		_shape_base_x[s] = s.position.x
	_material = ShaderMaterial.new()
	_material.shader = HURT_SHADER
	_material.set_shader_parameter("flash_color", hurt_flash_color)
	_material.set_shader_parameter("flash_value", 0.0)
	sprite.material = _material
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	if attack_hitbox:
		attack_hitbox.monitoring = false
	face(global_position.x + (1.0 if randf() < 0.5 else -1.0))
	_enemy_ready()


func _enemy_ready() -> void:
	pass


func _behave(_delta: float) -> void:
	pass


func _interrupt() -> void:
	pass


func _can_be_interrupted() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
		if flying:
			velocity.y = move_toward(velocity.y, 60.0, knockback_friction * delta)
	elif stun_timer > 0.0:
		stun_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
		if flying:
			velocity.y = move_toward(velocity.y, 0.0, knockback_friction * delta)
	elif flying and _retreat_left > 0.0:
		_retreat_left -= delta
		velocity = _retreat_dir * retreat_speed * lerpf(0.4, 1.0, clampf(_retreat_left / retreat_time, 0.0, 1.0))
	else:
		_behave(delta)
	if not flying and use_gravity:
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()


func get_player() -> Node2D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
	return _player


func center() -> Vector2:
	return global_position + Vector2(0.0, -center_height)


func player_center() -> Vector2:
	var p := get_player()
	return p.global_position + Vector2(0.0, -4.0) if p else center()


func is_aware() -> bool:
	return sense != null and sense.is_aware() and is_instance_valid(get_player())


func facing() -> float:
	return 1.0 if is_facing_right else -1.0


func is_in_front(point: Vector2) -> bool:
	return (point.x - global_position.x > 0.0) == is_facing_right


func face(target_x: float) -> void:
	var dx := target_x - global_position.x
	if absf(dx) < 1.0:
		return
	is_facing_right = dx > 0.0
	sprite.flip_h = is_facing_right != native_facing_right
	for s in _shape_base_x:
		if is_instance_valid(s):
			s.position.x = _shape_base_x[s] if is_facing_right else -_shape_base_x[s]


func face_dir(dir: float) -> void:
	face(global_position.x + dir * 4.0)


func turn_towards(target_x: float, delta: float) -> bool:
	var dx := target_x - global_position.x
	if absf(dx) < 2.0 or (dx > 0.0) == is_facing_right:
		_behind_time = 0.0
		return true
	_behind_time += delta
	if _behind_time >= turn_delay:
		_behind_time = 0.0
		face(target_x)
		return true
	return false


func play(anim: StringName) -> void:
	if sprite.animation != anim or not sprite.is_playing():
		if sprite.sprite_frames.has_animation(anim):
			sprite.play(anim)


func anim_done() -> bool:
	return not sprite.is_playing()


func ground_ahead(dir: float, look: float = 10.0, drop: float = 14.0) -> bool:
	var from := global_position + Vector2(dir * look, -4.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, drop + 4.0), LAYER_WALLS)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func wall_ahead(dir: float, distance: float = 6.0) -> bool:
	var from := global_position + Vector2(0.0, -center_height)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * (distance + _half_width()), 0.0), LAYER_WALLS)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func can_walk(dir: float) -> bool:
	if flying:
		return true
	return ground_ahead(dir, _half_width() + 4.0) and not wall_ahead(dir)


func has_line_of_sight_to_player() -> bool:
	var p := get_player()
	return p != null and sense.has_line_of_sight(p)


func set_attack_active(active: bool) -> void:
	if attack_hitbox == null:
		return
	if active and not attack_hitbox.monitoring:
		attack_hitbox.begin_swing()
	attack_hitbox.set_deferred("monitoring", active)


func start_retreat() -> void:
	var p := get_player()
	if p == null:
		return
	var away := center() - p.global_position
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	_retreat_dir = (away.normalized() + Vector2(0.0, -retreat_lift)).normalized()
	_retreat_left = retreat_time


func patrol(delta: float, speed: float, walk_anim: StringName, idle_anim: StringName) -> void:
	if _patrol_pause > 0.0:
		_patrol_pause -= delta
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		play(idle_anim)
		return
	if not is_on_floor():
		return
	if not can_walk(_patrol_dir):
		_patrol_dir = -_patrol_dir
		_patrol_pause = randf_range(0.4, 0.9)
		velocity.x = 0.0
		return
	face_dir(_patrol_dir)
	velocity.x = _patrol_dir * speed
	play(walk_anim)
	_patrol_walk -= delta
	if _patrol_walk <= 0.0:
		_patrol_walk = randf_range(2.0, 4.0)
		_patrol_pause = randf_range(0.6, 1.4)
		if randf() < 0.4:
			_patrol_dir = -_patrol_dir


func chase(delta: float, speed: float, stop_distance: float, move_anim: StringName, idle_anim: StringName) -> void:
	var dx := get_player().global_position.x - global_position.x
	var dir := signf(dx)
	turn_towards(global_position.x + dx, delta)
	if absf(dx) > stop_distance and dir == facing() and is_on_floor() and can_walk(dir):
		velocity.x = move_toward(velocity.x, dir * speed, 900.0 * delta)
		play(move_anim)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		play(idle_anim)
	_patrol_dir = facing()


func _half_width() -> float:
	for s in _shape_base_x:
		if is_instance_valid(s) and s.get_parent() == self and s.shape:
			return s.shape.get_rect().size.x * 0.5
	return 6.0


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_material.set_shader_parameter("flash_value", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(v: float): _material.set_shader_parameter("flash_value", v), 1.0, 0.0, 0.15)


func _on_damaged(_amount: float, knockback: Vector2) -> void:
	if sense:
		sense.alert()
	_flash()
	if health.is_dead() or not _can_be_interrupted():
		return
	_interrupt()
	set_attack_active(false)
	if flying:
		velocity = knockback * 0.8 * knockback_scale
	else:
		velocity = Vector2(knockback.x, -absf(knockback.y) * 0.5) * knockback_scale
	stun_timer = stun_time
	sprite.offset.x = 0.0
	play(&"hurt")
	if retreat_on_hit:
		start_retreat()


func on_parried(from_position: Vector2) -> void:
	if dead:
		return
	_interrupt()
	set_attack_active(false)
	var away := (global_position - from_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	velocity = away * 160.0 if flying else Vector2(signf(away.x) * 120.0, -60.0)
	stun_timer = parry_stun_time
	_flash()
	play(&"hurt")


func _on_died() -> void:
	dead = true
	_interrupt()
	set_attack_active(false)
	if contact_hitbox:
		contact_hitbox.set_deferred("monitoring", false)
	for hurtbox in find_children("*", "Hurtbox", true, false):
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("monitoring", false)
	set_deferred("collision_layer", 0)
	sprite.offset.x = 0.0
	play(&"death")
	var tween := create_tween()
	tween.tween_interval(0.3)
	tween.tween_property(sprite, "modulate:a", 0.0, death_fade_time)
	tween.tween_callback(queue_free)
