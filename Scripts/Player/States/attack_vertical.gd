extends PlayerState


@export var windup: float = 0.05
@export var active_time: float = 0.13
@export var recovery: float = 0.1
@export var show_slash: bool = true

var _t: float = 0.0
var _aim: int = 0
var _active: bool = false

func Enter() -> void:
	_aim = player.attack_aim
	_t = 0.0
	_active = false
	player.movement_component.can_turn = false

	var sword := player.sword
	sword.damage = sword.base_damage
	sword.knockback_force = sword.base_knockback
	sword.poise_damage = sword.base_poise
	sword.impact = sword.base_impact
	sword.set_aim(_aim)
	player.spend_stamina(player.attack_stamina_cost)

	player.animation.stop(true)
	player.sprite.play(&"attack_up" if _aim < 0 else &"attack_down")
	player.is_attacking = true
	if _aim < 0:
		player.squash(0.9, 1.12, 0.15)
	else:
		player.squash(1.1, 0.9, 0.15)
	if show_slash:
		CombatFeedback.swing_slash(player, _aim)

func Physics_Update(delta: float) -> void:
	if player.is_hurt and not player.is_recovering:
		Transition(self, HURT)
		return
	_t += delta
	if not _active and player.is_attacking and _t >= windup:
		_active = true
		player.sword.begin_swing()
		player.sword.set_deferred("monitoring", true)
	if _active and _t >= windup + active_time:
		_active = false
		player.sword.set_deferred("monitoring", false)
		player.is_attacking = false
	if player.is_attacking:
		if player.dash_cooldown.is_stopped() and player.has_stamina() and player.input_component.consume(&"dash"):
			Transition(self, DASH)
		return
	if try_action_transitions():
		return
	if _t >= windup + active_time + recovery or player.input_component.get_input_direction_x() != 0.0 or not player.is_on_floor():
		try_movement_transitions()

func end_swing_early() -> void:
	_active = false
	player.is_attacking = false
	player.sword.set_deferred("monitoring", false)

func Exit() -> void:
	player.is_attacking = false
	player.sword.set_deferred("monitoring", false)
	player.sword.set_aim(0)
	player.movement_component.can_turn = true
