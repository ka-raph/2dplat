extends DemonState

@export var move_speed: float = 120.0
@export var acceleration: float = 420.0
@export var preferred_distance: float = 85.0
@export var hover_height: float = 45.0
@export var attack_range: float = 170.0
@export var lose_range: float = 260.0

var _t: float = 0.0

func Enter() -> void:
	demon.sprite.play("flying")

func Physics_Update(delta: float) -> void:
	var p := demon.get_player()
	if not is_instance_valid(p):
		Transition(self, IDLE)
		return
	var to_player := p.global_position - demon.global_position
	var distance := to_player.length()
	if distance > lose_range and not demon.sense.is_aware():
		Transition(self, IDLE)
		return

	_t += delta
	var side := -signf(to_player.x) if absf(to_player.x) > 1.0 else 1.0
	var target := p.global_position + Vector2(side * preferred_distance, -hover_height + sin(_t * 3.0) * 4.0)
	var offset := target - demon.global_position
	var want := offset.normalized() * minf(move_speed, offset.length() * 3.0)
	demon.velocity = demon.velocity.move_toward(want, acceleration * delta)
	var is_facing_player := demon.turn_towards(p.global_position.x, delta)

	if is_facing_player and Time.get_ticks_msec() >= demon.attack_ready_at_ms and distance <= attack_range:
		Transition(self, ATTACK)
