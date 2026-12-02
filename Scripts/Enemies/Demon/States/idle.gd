extends DemonState

@export var bob_height: float = 5.0

var _home_y: float
var _t: float = 0.0

func Enter() -> void:
	demon.sprite.play("idle")
	_home_y = demon.global_position.y

func Physics_Update(delta: float) -> void:
	_t += delta
	var target_y := _home_y + sin(_t * 2.5) * bob_height
	var want := Vector2(0.0, (target_y - demon.global_position.y) * 4.0)
	demon.velocity = demon.velocity.move_toward(want, 200.0 * delta)
	var p := demon.get_player()
	if p and demon.can_see(p):
		Transition(self, CHASE)
