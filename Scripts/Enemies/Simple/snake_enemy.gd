class_name SnakeEnemy
extends SimpleEnemy

@export var walk_speed: float = 22.0
@export var approach_speed: float = 38.0
@export var lunge_range: float = 44.0
@export var lunge_windup: float = 0.3
@export var lunge_speed: float = 170.0
@export var lunge_time: float = 0.3
@export var shoot_min_range: float = 50.0
@export var shoot_range: float = 150.0
@export var shoot_cooldown: float = 2.2
@export var spit_speed: float = 130.0
@export var spit_damage: float = 1.0
@export var recover_time: float = 0.45
@export var lunge_cooldown: float = 0.9

enum Phase { ROAM, WINDUP, LUNGE, SHOOT, RECOVER }

var phase: Phase = Phase.ROAM
var _timer: float = 0.0
var _shoot_ready: float = 0.0
var _lunge_ready: float = 0.0
var _spat: bool = false


func _behave(delta: float) -> void:
	_shoot_ready = maxf(_shoot_ready - delta, 0.0)
	_lunge_ready = maxf(_lunge_ready - delta, 0.0)
	match phase:
		Phase.ROAM:
			if not is_aware():
				patrol(delta, walk_speed, &"walk", &"idle")
				return
			var p := get_player()
			var dx := p.global_position.x - global_position.x
			var dist := absf(dx)
			var level := absf(p.global_position.y - global_position.y) < 24.0
			if level and dist <= lunge_range and _lunge_ready <= 0.0 and is_in_front(p.global_position):
				phase = Phase.WINDUP
				_timer = lunge_windup
				velocity.x = 0.0
				sprite.play(&"lunge")
				sprite.pause()
				sprite.frame = 0
				return
			if dist >= shoot_min_range and dist <= shoot_range and _shoot_ready <= 0.0 \
					and is_in_front(p.global_position) and has_line_of_sight_to_player():
				phase = Phase.SHOOT
				velocity.x = 0.0
				_spat = false
				sprite.play(&"shoot")
				return
			chase(delta, approach_speed, lunge_range * 0.7, &"walk", &"idle")
		Phase.WINDUP:
			velocity.x = 0.0
			sprite.offset.x = randf_range(-0.6, 0.6)
			_timer -= delta
			if _timer <= 0.0:
				sprite.offset.x = 0.0
				sprite.play(&"lunge")
				phase = Phase.LUNGE
				_timer = lunge_time
				velocity = Vector2(facing() * lunge_speed, -60.0)
				set_attack_active(true)
		Phase.LUNGE:
			_timer -= delta
			if not can_walk(facing()):
				velocity.x = 0.0
			if _timer <= 0.0:
				set_attack_active(false)
				_to_recover()
		Phase.SHOOT:
			velocity.x = 0.0
			if not _spat and sprite.frame >= 3:
				_spat = true
				_spit()
			if anim_done():
				_shoot_ready = shoot_cooldown
				_to_recover()
		Phase.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
			if anim_done():
				play(&"idle")
			_timer -= delta
			if _timer <= 0.0:
				phase = Phase.ROAM


func _to_recover() -> void:
	phase = Phase.RECOVER
	_timer = recover_time
	_lunge_ready = lunge_cooldown


func _spit() -> void:
	var spit := SnakeSpit.new()
	var mouth := global_position + Vector2(facing() * 9.0, -12.0)
	var aim := (player_center() - mouth).normalized()
	if aim.x * facing() < 0.2:
		aim = Vector2(facing(), aim.y).normalized()
	spit.velocity = aim * spit_speed
	spit.damage = spit_damage
	get_parent().add_child(spit)
	spit.global_position = mouth
	spit.reset_physics_interpolation()


func _interrupt() -> void:
	sprite.offset.x = 0.0
	phase = Phase.RECOVER
	_timer = recover_time
