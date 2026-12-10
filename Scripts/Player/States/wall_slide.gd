extends PlayerState

var _dir: float = 1.0


func Enter() -> void:
	_dir = player.wall_dir_pressed()
	if _dir == 0.0:
		_dir = player.facing_dir()
	player.is_wall_sliding = true
	player.restore_air_dashes()
	player.movement_component.can_turn = false
	player.sprite.flip_h = _dir < 0.0
	player.update_facing_direction(_dir > 0.0)
	player.sprite.play("wall_slide")


func Physics_Update(_delta: float) -> void:
	var input := player.input_component
	if player.is_hurt and not player.is_recovering:
		Transition(self, HURT)
		return
	if player.is_on_floor():
		try_movement_transitions()
		return
	if Abilities.has(Abilities.WALL_JUMP) and input.get_jump_input():
		player.velocity = Vector2(-_dir * player.wall_jump_velocity.x, -player.wall_jump_velocity.y)
		player.wall_jump_lock = player.wall_jump_control_lock
		player.sprite.flip_h = _dir > 0.0
		player.update_facing_direction(_dir < 0.0)
		player.squash(0.8, 1.2)
		Transition(self, JUMPING)
		return
	if player.can_dash() and input.consume(&"dash"):
		player.sprite.flip_h = _dir > 0.0
		player.update_facing_direction(_dir < 0.0)
		Transition(self, DASH)
		return
	if player.find_ledge():
		Transition(self, LEDGE_GRAB)
		return
	if player.wall_dir_pressed() != _dir:
		Transition(self, FALLING)


func Exit() -> void:
	player.is_wall_sliding = false
	player.movement_component.can_turn = true
