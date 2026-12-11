extends PlayerState

@export var climb_time: float = 0.28

var _climbing: bool = false
var _t: float = 0.0
var _from: Vector2
var _to: Vector2


func Enter() -> void:
	var d := player.ledge_dir
	player.movement_locked = true
	player.restore_air_dashes()
	player.velocity = Vector2.ZERO
	player.movement_component.can_turn = false
	player.sprite.flip_h = d < 0.0
	player.update_facing_direction(d > 0.0)
	player.global_position = Vector2(player.ledge_point.x - d * player.ledge_hang_offset.x, player.ledge_point.y + player.ledge_hang_offset.y)
	player.sprite.play("ledge_hang")
	_climbing = false
	_t = 0.0


func Physics_Update(delta: float) -> void:
	if player.is_hurt and not player.is_recovering:
		_release()
		Transition(self, HURT)
		return
	if _climbing:
		_t += delta
		var k := clampf(_t / climb_time, 0.0, 1.0)
		var ky := clampf(k * 1.6, 0.0, 1.0)
		var kx := clampf((k - 0.4) / 0.6, 0.0, 1.0)
		player.global_position = Vector2(lerpf(_from.x, _to.x, kx), lerpf(_from.y, _to.y, ky))
		if k >= 1.0:
			player.movement_locked = false
			player.velocity = Vector2.ZERO
			Transition(self, IDLE)
		return
	var input := player.input_component
	var input_x := input.get_input_direction_x()
	if input.get_jump_input() or input.get_aim() < 0:
		_climbing = true
		_t = 0.0
		_from = player.global_position
		_to = Vector2(player.ledge_point.x + player.ledge_dir * player.ledge_climb_inset, player.ledge_point.y - player.feet_offset - 0.5)
		player.sprite.play("ledge_climb")
	elif input.get_aim() > 0 or (input_x != 0.0 and input_x != player.ledge_dir):
		_release()
		Transition(self, FALLING)


func _release() -> void:
	player.movement_locked = false
	player.start_ledge_cooldown()


func Exit() -> void:
	player.movement_locked = false
	player.movement_component.can_turn = true
