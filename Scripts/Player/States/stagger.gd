extends PlayerState


@export var stagger_time: float = 4.0
@export var pushback: float = 160.0
@export var tint: Color = Color(1.0, 0.85, 0.45)

var _timer: float = 0.0

func Enter() -> void:
	_timer = stagger_time
	player.movement_component.control_enabled = false
	player.sprite.play("hurt")
	var away := signf(player.velocity.x)
	player.velocity.x = (away if away != 0.0 else (1.0 if player.sprite.flip_h else -1.0)) * pushback

func Physics_Update(delta: float) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
	player.sprite.modulate = Color.WHITE.lerp(tint, pulse)

	if player.health.is_dead():
		Transition(self, DEATH)
		return
	if player.is_hurt and not player.is_recovering:
		Transition(self, HURT)
		return

	_timer -= delta
	if _timer <= 0.0:
		try_movement_transitions()

func Exit() -> void:
	player.movement_component.control_enabled = true
	player.sprite.modulate = Color.WHITE
