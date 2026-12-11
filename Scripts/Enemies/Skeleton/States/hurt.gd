extends SkeletonState

@export var stun_time: float = 0.25
@export var stagger_time: float = 1.1
@export var stagger_knockback_mult: float = 1.5
@export var friction: float = 1200.0
@export var sprite: AnimatedSprite2D

var _timer: float = 0.0
var _staggering: bool = false

func is_staggering() -> bool:
	return _staggering and _timer > 0.0

func Enter():
	var staggered := skeleton.is_staggered
	skeleton.is_staggered = false
	_staggering = staggered
	_timer = stagger_time if staggered else stun_time
	sprite.play("hit")
	var mult := stagger_knockback_mult if staggered else 1.0
	skeleton.velocity.x = skeleton.last_knockback.x * mult

func Physics_Update(delta: float):
	skeleton.velocity.x = move_toward(skeleton.velocity.x, 0.0, friction * delta)
	_timer -= delta
	if _timer <= 0.0:
		Transition(self, FOLLOWING)
