extends DemonState

@export var stun_time: float = 0.3
@export var friction: float = 600.0

var _t: float = 0.0

func Enter() -> void:
	demon.sprite.play("hurt")
	demon.velocity = demon.last_knockback * 0.8
	_t = stun_time

func Physics_Update(delta: float) -> void:
	demon.velocity = demon.velocity.move_toward(Vector2.ZERO, friction * delta)
	_t -= delta
	if _t <= 0.0:
		Transition(self, CHASE)
