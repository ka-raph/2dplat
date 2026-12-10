extends PlayerState

func Enter() -> void:
	player.sprite.play("fall")

func Physics_Update(_delta: float) -> void:
	if try_action_transitions():
		return
	if try_wall_transitions():
		return
	try_movement_transitions()
