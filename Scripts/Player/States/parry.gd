extends PlayerState


@export var perfect_window: float = 0.1

var _elapsed: float = 0.0

func Enter() -> void:
	player.animation.play("parry")
	player.is_parrying = true
	player.is_perfect_parry = true
	player.just_deflected = false
	_elapsed = 0.0
	player._update_damage_rules()

func Physics_Update(delta: float) -> void:
	_elapsed += delta
	if player.is_perfect_parry and _elapsed >= perfect_window:
		player.is_perfect_parry = false
		player._update_damage_rules()

	if player.just_deflected:
		if try_action_transitions():
			return
	if player.is_parrying and not player.is_hurt and not player.is_recovering:
		return
	if try_action_transitions():
		return
	try_movement_transitions()

func Exit() -> void:
	if player.animation.current_animation == "parry":
		player.animation.stop(true)
	player.is_parrying = false
	player.is_perfect_parry = false
	player.just_deflected = false
	player._update_damage_rules()
