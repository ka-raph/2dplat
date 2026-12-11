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
@export_group("")

@export_group("Dash")
@export var max_air_dashes: int = 1
@export_group("")

@export_group("Wall & Ledge")
@export var wall_slide_speed: float = 60.0
@export var wall_jump_velocity: Vector2 = Vector2(170.0, 340.0)
@export var wall_jump_control_lock: float = 0.18
@export var ledge_reach: float = 8.0
@export var ledge_hang_offset: Vector2 = Vector2(6.5, 10.0)
@export var ledge_climb_inset: float = 8.0
@export var ledge_regrab_delay: float = 0.3
@export var ledge_grab_height: float = 24.0
@export var ledge_grab_max_rise_speed: float = 220.0
@export_group("")

@export_group("Squash & Stretch")
@export var squash_enabled: bool = true
@export var feet_offset: float = 19.0
@export var land_squash_speed: float = 150.0
@export_group("")

var stamina: float
var _was_on_floor: bool = true
var _squash_tween: Tween

const LAYER_WALLS := 1
const LAYER_PLAYER := 2
const LAYER_ENEMIES := 4

@onready var _body_shape: CollisionShape2D = $CollisionShape2D
var _stamina_spent_ms: int = -100000

var last_knockback: Vector2 = Vector2.ZERO # Better kockback handling
var just_deflected: bool = false
var attack_aim: int = 0
var air_jumps: int = 0
var air_dashes_left: int = 1
var is_wall_sliding: bool = false
var movement_locked: bool = false
var wall_jump_lock: float = 0.0
var ledge_point: Vector2 = Vector2.ZERO
var ledge_dir: float = 1.0
var _ledge_cooldown: float = 0.0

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
	wall_jump_lock = maxf(wall_jump_lock - delta, 0.0)
	_ledge_cooldown = maxf(_ledge_cooldown - delta, 0.0)
	if not movement_locked:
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
		air_jumps = 1 if Abilities.has(Abilities.DOUBLE_JUMP) else 0
		restore_air_dashes()
	if on_floor and not _was_on_floor and fall_speed > land_squash_speed:
		var amount := clampf(fall_speed / 600.0, 0.1, 0.3)
		squash(1.0 + amount, 1.0 - amount)
		# Sfx.play("land", global_position, lerpf(-6.0, 0.0, (amount - 0.1) / 0.2))
	_was_on_floor = on_floor


func pogo(speed: float) -> void:
	velocity.y = -speed
	restore_air_dashes()
	if pogo_grants_air_jump:
		air_jumps = 1
	squash(0.85, 1.15, 0.15)
	var state = $"State Machine".current_state
	if state and state.has_method("end_swing_early"):
		state.end_swing_early()


func facing_dir() -> float:
	return -1.0 if sprite.flip_h else 1.0


func wall_dir_pressed() -> float:
	var input_x := input_component.get_input_direction_x()
	if input_x == 0.0 or not movement_component.control_enabled:
		return 0.0
	return input_x if not _wall_ray(input_x, 0.0, 9.0).is_empty() else 0.0


func can_wall_slide() -> bool:
	return Abilities.has(Abilities.WALL_SLIDE) and not is_on_floor() and velocity.y > 0.0 and wall_dir_pressed() != 0.0


func start_ledge_cooldown() -> void:
	_ledge_cooldown = ledge_regrab_delay


func find_ledge() -> bool:
	if not Abilities.has(Abilities.LEDGE_GRAB) or _ledge_cooldown > 0.0 or is_on_floor() or velocity.y < -ledge_grab_max_rise_speed:
		return false
	if not movement_component.control_enabled or is_dashing:
		return false
	var dir := facing_dir()
	var input_x := input_component.get_input_direction_x()
	if input_x != 0.0 and input_x != dir:
		return false
	var reach := 6.0 + ledge_reach
	var body_hit := _wall_ray(dir, -4.0, reach)
	if body_hit.is_empty() or absf(body_hit.normal.x) < 0.9:
		return false
	if not _wall_ray(dir, -ledge_grab_height, reach + 4.0).is_empty():
		return false
	var wall_x: float = body_hit.position.x
	var space := get_world_2d().direct_space_state
	var from := Vector2(wall_x + dir * 3.0, global_position.y - ledge_grab_height)
	var down := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, ledge_grab_height + 2.0), LAYER_WALLS)
	down.exclude = [get_rid()]
	var top := space.intersect_ray(down)
	if top.is_empty() or top.normal.y > -0.9:
		return false
	var top_y: float = top.position.y
	if _body_shape and _body_shape.shape:
		var stand := PhysicsShapeQueryParameters2D.new()
		stand.shape = _body_shape.shape
		stand.transform = Transform2D(0.0, Vector2(wall_x + dir * ledge_climb_inset, top_y - feet_offset - 1.0) + _body_shape.position)
		stand.collision_mask = LAYER_WALLS
		stand.exclude = [get_rid()]
		if not space.intersect_shape(stand, 1).is_empty():
			return false
	ledge_point = Vector2(wall_x, top_y)
	ledge_dir = dir
	return true


func _wall_ray(dir: float, y: float, length: float) -> Dictionary:
	var from := global_position + Vector2(0.0, y)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(signf(dir) * length, 0.0), LAYER_WALLS)
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q)


func can_dash() -> bool:
	return dash_cooldown.is_stopped() and has_stamina() and (is_on_floor() or air_dashes_left > 0)


func restore_air_dashes() -> void:
	air_dashes_left = max_air_dashes
