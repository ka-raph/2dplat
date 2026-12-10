class_name KoboldEnemy
extends SimpleEnemy

@export var walk_speed: float = 32.0
@export var chase_speed: float = 78.0
@export var attack_range: float = 28.0
@export var attack_active_start: float = 0.17
@export var attack_active_end: float = 0.34
@export var attack_lunge: float = 70.0
@export var attack_cooldown: float = 0.7
@export var recover_time: float = 0.3

enum Phase { ROAM, ATTACK, RECOVER }

var phase: Phase = Phase.ROAM
var _timer: float = 0.0
var _attack_ready: float = 0.0
var _lunged: bool = false


func _behave(delta: float) -> void:
	_attack_ready = maxf(_attack_ready - delta, 0.0)
	match phase:
		Phase.ROAM:
			if not is_aware():
				sprite.speed_scale = 0.6
				patrol(delta, walk_speed, &"run", &"idle")
				return
			sprite.speed_scale = 1.0
			var p := get_player()
			var dx := p.global_position.x - global_position.x
			var level := absf(p.global_position.y - global_position.y) < 26.0
			if level and absf(dx) <= attack_range and _attack_ready <= 0.0 and is_in_front(p.global_position):
				phase = Phase.ATTACK
				_timer = 0.0
				_lunged = false
				velocity.x = 0.0
				sprite.play(&"attack")
				return
			chase(delta, chase_speed, attack_range * 0.75, &"run", &"idle")
		Phase.ATTACK:
			_timer += delta
			var active := _timer >= attack_active_start and _timer < attack_active_end
			if active and not _lunged:
				_lunged = true
				if can_walk(facing()):
					velocity.x = facing() * attack_lunge
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			set_attack_active(active)
			if anim_done():
				set_attack_active(false)
				_attack_ready = attack_cooldown
				phase = Phase.RECOVER
				_timer = recover_time
		Phase.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
			play(&"idle")
			_timer -= delta
			if _timer <= 0.0:
				phase = Phase.ROAM


func _can_be_interrupted() -> bool:
	return phase != Phase.ATTACK or health.last_hit_broke_poise


func _interrupt() -> void:
	sprite.speed_scale = 1.0
	phase = Phase.RECOVER
	_timer = recover_time
