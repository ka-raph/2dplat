class_name LizardEnemy
extends SimpleEnemy

@export var walk_speed: float = 30.0
@export var run_speed: float = 105.0
@export var tongue_range: float = 42.0
@export var tongue_windup: float = 0.12
@export var tongue_active_start: float = 0.15
@export var tongue_active_end: float = 0.32
@export var tongue_cooldown: float = 0.8
@export var recover_time: float = 0.35
@export var jump_velocity: float = 230.0
@export var jump_forward_speed: float = 80.0

enum Phase { ROAM, WINDUP, TONGUE, RECOVER, JUMP }

var phase: Phase = Phase.ROAM
var _timer: float = 0.0
var _tongue_ready: float = 0.0


func _behave(delta: float) -> void:
	_tongue_ready = maxf(_tongue_ready - delta, 0.0)
	match phase:
		Phase.ROAM:
			if not is_aware():
				patrol(delta, walk_speed, &"walk", &"idle")
				return
			var p := get_player()
			var dx := p.global_position.x - global_position.x
			var level := absf(p.global_position.y - global_position.y) < 22.0
			if level and absf(dx) <= tongue_range and _tongue_ready <= 0.0 and is_in_front(p.global_position):
				phase = Phase.WINDUP
				_timer = tongue_windup
				velocity.x = 0.0
				play(&"idle")
				return
			var dir := signf(dx)
			if is_on_floor() and dir == facing() and absf(dx) > tongue_range and wall_ahead(dir) and ground_ahead(dir, 0.0):
				phase = Phase.JUMP
				velocity = Vector2(dir * jump_forward_speed, -jump_velocity)
				play(&"jump")
				return
			chase(delta, run_speed, tongue_range * 0.8, &"run", &"idle")
		Phase.WINDUP:
			velocity.x = 0.0
			_timer -= delta
			if _timer <= 0.0:
				phase = Phase.TONGUE
				_timer = 0.0
				sprite.play(&"tongue")
		Phase.TONGUE:
			velocity.x = 0.0
			_timer += delta
			set_attack_active(_timer >= tongue_active_start and _timer < tongue_active_end)
			if anim_done():
				set_attack_active(false)
				_tongue_ready = tongue_cooldown
				phase = Phase.RECOVER
				_timer = recover_time
				play(&"idle")
		Phase.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
			play(&"idle")
			_timer -= delta
			if _timer <= 0.0:
				phase = Phase.ROAM
		Phase.JUMP:
			if is_on_floor() and velocity.y >= 0.0:
				phase = Phase.ROAM


func _interrupt() -> void:
	phase = Phase.RECOVER
	_timer = recover_time
