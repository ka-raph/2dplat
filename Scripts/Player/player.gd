class_name Player extends CharacterBody2D

@export var movement_component: MovementComponent
@export var input_component: InputComponent
@export var health: HealthComponent
@export var sword: Hitbox
@export var sprite: AnimatedSprite2D
@export var animation: AnimationPlayer
@export var hitbox_area: Hurtbox

@export var is_attacking: bool = false
@export var is_hurt: bool = false
@export var is_recovering: bool = false
@export var is_parrying: bool = false
@export var is_perfect_parry: bool = false
@export var is_dashing: bool = false
@export var dash_cooldown: Timer

@export_group("Stamina")
@export var use_stamina: bool = false
@export var max_stamina: float = 100.0
@export var stamina_regen: float = 55.0
@export var stamina_regen_delay: float = 0.6
@export var attack_stamina_cost: float = 18.0
@export var dash_stamina_cost: float = 25.0
@export var guard_enabled: bool = false
@export var guard_stamina_per_damage: float = 12.5
@export var guard_pushback: float = 120.0
@export_group("")

@export_group("Pogo")
@export var pogo_grants_air_jump: bool = true
@export_group("")

@export_group("Air Hang")
@export var air_hang_enabled: bool = true
@export var air_hang_idle_time: float = 0.5
@export var air_hang_max_time: float = 1.0
@export var air_hang_move_multiplier: float = 0.3
@export_group("")

@export_group("Squash & Stretch")
@export var squash_enabled: bool = true
@export var feet_offset: float = 19.0
@export var land_squash_speed: float = 150.0
@export_group("")

var stamina: float
var _was_on_floor: bool = true
var _squash_tween: Tween
var _hang_time: float = -1.0
var _hang_idle: float = 0.0
var _hang_last_input: float = 0.0
var _hang_used: bool = false

const LAYER_WALLS := 1
const LAYER_PLAYER := 2
const LAYER_ENEMIES := 4

@onready var _body_shape: CollisionShape2D = $CollisionShape2D
var _stamina_spent_ms: int = -100000

var last_knockback: Vector2 = Vector2.ZERO # Better kockback handling
var just_deflected: bool = false
var attack_aim: int = 0
var air_jumps: int = 0

signal facing_direction_changed(is_facing_right: bool)
# Emitted when a dash starts. In case we want that rune system to affect dash
signal dashed


func _ready() -> void:
	health.damaged.connect(_on_damaged)
	health.deflected.connect(func(_a): just_deflected = true)
	stamina = max_stamina
	var hud := PlayerHUD.new()
	hud.player = self
	add_child(hud)


func _physics_process(delta: float) -> void:
	_update_damage_rules()
	_regen_stamina(delta)
	_update_enemy_collision()
	_update_iframe_blink()
	var fall_speed := velocity.y
	_update_air_hang(delta)
	movement_component.handle_movement(delta)
	_check_landing(fall_speed)


func _update_damage_rules() -> void:
	if is_perfect_parry:
		health.damage_multiplier = 0.0
	else:
		health.damage_multiplier = 1.0
	health.deflecting = is_perfect_parry
	health.guarding = guard_enabled and is_parrying and not is_perfect_parry
	health.invulnerable = is_hurt or is_recovering or is_dashing


func _on_damaged(amount: float, knockback: Vector2) -> void:
	print("Player took " + str(amount) + " damage, health: " + str(health.health))
	last_knockback = knockback
	is_hurt = true
	health.invulnerable = true
	var tween := create_tween().set_ignore_time_scale(true)
	sprite.modulate = Color(2.0, 0.6, 0.6)
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)


func update_facing_direction(is_facing_right: bool) -> void:
	facing_direction_changed.emit(is_facing_right)


func _on_recovering_timeout() -> void:
	is_recovering = false
	_update_damage_rules()
	# Still standing in an enemy or an attack? Take that hit now.
	hitbox_area.recheck_overlaps()


func has_stamina() -> bool:
	return not use_stamina or stamina > 0.0


func spend_stamina(amount: float) -> void:
	if not use_stamina:
		return
	stamina = maxf(stamina - amount, 0.0)
	_stamina_spent_ms = Time.get_ticks_msec()


func _regen_stamina(delta: float) -> void:
	if is_attacking or is_dashing:
		return
	if Time.get_ticks_msec() - _stamina_spent_ms < int(stamina_regen_delay * 1000.0):
		return
	stamina = minf(stamina + stamina_regen * delta, max_stamina)


func _update_enemy_collision() -> void:
	var phasing := is_dashing or _is_inside_enemy()
	collision_layer = LAYER_PLAYER if phasing else LAYER_WALLS
	collision_mask = LAYER_WALLS if phasing else (LAYER_WALLS | LAYER_ENEMIES)


func _is_inside_enemy() -> bool:
	if _body_shape == null or _body_shape.shape == null:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _body_shape.shape
	query.transform = _body_shape.global_transform
	query.collision_mask = LAYER_ENEMIES
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_iframe_blink() -> void:
	if is_recovering:
		sprite.self_modulate.a = 0.35 if (Time.get_ticks_msec() / 60) % 2 == 0 else 1.0
	else:
		sprite.self_modulate.a = 1.0


func try_guard(attacker: Hitbox) -> bool:
	var origin: Vector2 = attacker.owner.global_position if attacker.owner is Node2D else attacker.global_position
	var away := signf(global_position.x - origin.x)
	if away == 0.0:
		away = 1.0
	var cost := attacker.damage * guard_stamina_per_damage
	if stamina < cost:
		stamina = 0.0
		_stamina_spent_ms = Time.get_ticks_msec()
		velocity.x = away
		CombatFeedback.flash(Color(1.0, 0.8, 0.3, 0.25), 0.3)
		CombatFeedback.shake(4.0)
		$"State Machine".change_state(PlayerState.STAGGER)
		return true
	spend_stamina(cost)
	velocity.x = away * guard_pushback
	return true


func squash(sx: float, sy: float, time: float = 0.16) -> void:
	if not squash_enabled:
		return
	if _squash_tween:
		_squash_tween.kill()
	_set_squash(Vector2(sx, sy))
	_squash_tween = create_tween()
	_squash_tween.tween_method(_set_squash, Vector2(sx, sy), Vector2.ONE, time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_squash(s: Vector2) -> void:
	sprite.scale = s
	sprite.position.y = (1.0 - s.y) * feet_offset


func _check_landing(fall_speed: float) -> void:
	var on_floor := is_on_floor()
	if on_floor:
		_hang_used = false
		air_jumps = 0
	if on_floor and not _was_on_floor and fall_speed > land_squash_speed:
		var amount := clampf(fall_speed / 600.0, 0.1, 0.3)
		squash(1.0 + amount, 1.0 - amount)
		# Sfx.play("land", global_position, lerpf(-6.0, 0.0, (amount - 0.1) / 0.2))
	_was_on_floor = on_floor


func pogo(speed: float) -> void:
	velocity.y = -speed
	if pogo_grants_air_jump:
		air_jumps = 1
	squash(0.85, 1.15, 0.15)
	var state = $"State Machine".current_state
	if state and state.has_method("end_swing_early"):
		state.end_swing_early()


func start_air_hang() -> void:
	if not air_hang_enabled or is_on_floor() or _hang_used:
		return
	if _hang_time < 0.0:
		_hang_time = 0.0
		_hang_last_input = input_component.last_press(&"attack1")
	_hang_idle = 0.0
	velocity.y = 0.0


func is_air_hanging() -> bool:
	return _hang_time >= 0.0


func _update_air_hang(delta: float) -> void:
	if _hang_time < 0.0:
		return
	_hang_time += delta
	_hang_idle += delta
	var last := input_component.last_press(&"attack1")
	if last > _hang_last_input:
		_hang_last_input = last
		_hang_idle = 0.0
	var done := _hang_idle >= air_hang_idle_time or _hang_time >= air_hang_max_time
	if done or is_on_floor() or is_hurt or is_dashing:
		_end_air_hang()


func _end_air_hang() -> void:
	_hang_time = -1.0
	_hang_used = true
