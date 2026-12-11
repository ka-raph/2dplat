class_name GhostCharge
extends State


@export var ghost: Ghost
@export var hitbox: Hitbox

@export_group("Wind-up")
@export var windup_time: float = 0.6
@export var pullback_speed: float = 35.0
@export var windup_tint: Color = Color(1.6, 0.6, 0.6)

@export_group("Dash")
@export var dash_speed: float = 280.0
@export var max_dash_time: float = 0.45
@export var dash_knockback_mult: float = 1.8

@export_group("Bounce")
@export var bounce_speed: float = 170.0
@export var recover_time: float = 0.6
@export var recover_friction: float = 450.0
@export var cooldown: float = 1.6

enum Phase { WINDUP, DASH, RECOVER }

var phase: Phase = Phase.WINDUP
var timer: float = 0.0
var dir: Vector2 = Vector2.RIGHT
var player: Node2D
var _base_knockback: float = -1.0
var _tint_tween: Tween

func Enter():
	player = get_tree().get_first_node_in_group("Player")
	if not is_instance_valid(player):
		Transition(self, "Follow")
		return
	if _base_knockback < 0.0:
		_base_knockback = hitbox.knockback_force
	if not hitbox.landed_hit.is_connected(_on_landed_hit):
		hitbox.landed_hit.connect(_on_landed_hit)

	phase = Phase.WINDUP
	timer = windup_time
	# Sfx.play("ghost_charge", ghost.global_position)
	dir = (ghost.target_position - ghost.global_position).normalized()
	ghost.velocity = -dir * pullback_speed
	_tint_tween = create_tween()
	_tint_tween.tween_property(ghost.sprite, "modulate", windup_tint, windup_time)

func Physics_Update(delta: float):
	if ghost.is_stunned():
		Transition(self, "Follow")
		return

	timer -= delta
	match phase:
		Phase.WINDUP:
			ghost.velocity = ghost.velocity.move_toward(Vector2.ZERO, 80.0 * delta)
			ghost.sprite.offset = Vector2(randf_range(-1.0, 1.0), 0.0)
			if timer <= 0.0:
				_start_dash()
		Phase.DASH:
			ghost.velocity = dir * dash_speed
			if ghost.get_slide_collision_count() > 0:
				_bounce(dir.bounce(ghost.get_slide_collision(0).get_normal()))
			elif timer <= 0.0:
				_start_recover(ghost.velocity * 0.6)
		Phase.RECOVER:
			ghost.velocity = ghost.velocity.move_toward(Vector2.ZERO, recover_friction * delta)
			if timer <= 0.0:
				Transition(self, "Follow")

func Exit():
	if _tint_tween:
		_tint_tween.kill()
	ghost.sprite.modulate = Color.WHITE
	ghost.sprite.offset = Vector2.ZERO
	hitbox.knockback_force = _base_knockback
	ghost.charge_ready_at_ms = Time.get_ticks_msec() + int(cooldown * 1000.0)
	_ignore_player_body(false)

func _start_dash() -> void:
	phase = Phase.DASH
	timer = max_dash_time
	# Sfx.play("dash", ghost.global_position, 0.0, 0.75)
	ghost.sprite.offset = Vector2.ZERO
	dir = (ghost.target_position - ghost.global_position).normalized()
	if not ghost.is_in_front(ghost.target_position):
		dir = Vector2(1.0 if ghost.is_facing_right else -1.0, 0.0)
	ghost.velocity = dir * dash_speed
	hitbox.knockback_force = _base_knockback * dash_knockback_mult
	_ignore_player_body(true)

func _on_landed_hit(_target: Hurtbox) -> void:
	if phase == Phase.DASH:
		_bounce(-dir)

func _bounce(away: Vector2) -> void:
	CombatFeedback.shake(2.0)
	_start_recover(away.normalized() * bounce_speed)

func _start_recover(start_velocity: Vector2) -> void:
	phase = Phase.RECOVER
	timer = recover_time
	ghost.velocity = start_velocity
	hitbox.knockback_force = _base_knockback
	_ignore_player_body(false)
	if _tint_tween:
		_tint_tween.kill()
	_tint_tween = create_tween()
	_tint_tween.tween_property(ghost.sprite, "modulate", Color.WHITE, 0.2)

func _ignore_player_body(ignore: bool) -> void:
	if not is_instance_valid(player) or not player is PhysicsBody2D:
		return
	if ignore:
		ghost.add_collision_exception_with(player)
	elif player in ghost.get_collision_exceptions():
		ghost.remove_collision_exception_with(player)
