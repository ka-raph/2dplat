extends PlayerState

const COMBO: Array[StringName] = [&"attack1", &"attack2", &"attack3"]
const DAMAGE_MULT: Array[float] = [1.0, 1.0, 1.5]
const KNOCKBACK_MULT: Array[float] = [1.0, 1.0, 1.8]
const LUNGE_MULT: Array[float] = [1.0, 1.0, 1.5]
const POISE_MULT: Array[float] = [1.0, 1.0, 1.5]
const IMPACT_MULT: Array[float] = [1.0, 1.0, 1.7]
const STAMINA_MULT: Array[float] = [1.0, 1.0, 1.4]

@export var move_multiplier: float = 0.5
@export var lunge_speed: float = 150.0
@export var combo_reset_time: float = 0.3
@export var attack_speed: float = 1.3
@export var combo_speeds: Array[float] = [1.0, 0.75, 1.0]

var combo_step: int = 0
var _last_swing_end: float = -1000.0

func Enter() -> void:
	_pick_combo_step()

	player.movement_component.handle_horizontal_flip(player.input_component.get_input_direction_x())
	player.movement_component.can_turn = false

	var sword := player.sword
	sword.set_aim(0)
	sword.set_attack_shape(COMBO[combo_step])
	sword.damage = sword.base_damage * DAMAGE_MULT[combo_step]
	sword.knockback_force = sword.base_knockback * KNOCKBACK_MULT[combo_step]
	sword.poise_damage = sword.base_poise * POISE_MULT[combo_step]
	sword.impact = sword.base_impact * IMPACT_MULT[combo_step]
	player.spend_stamina(player.attack_stamina_cost * STAMINA_MULT[combo_step])

	player.animation.play(COMBO[combo_step], -1, attack_speed * (combo_speeds[combo_step] if combo_step < combo_speeds.size() else 1.0))
	player.is_attacking = true
	player.sword.begin_swing()
	# Sfx.play("sword_swing", player.global_position, 0.0, 1.0 + combo_step * 0.07)
	player.movement_component.speed_multiplier = move_multiplier

	var lean := 0.06 * IMPACT_MULT[combo_step]
	player.squash(1.0 + lean, 1.0 - lean * 0.6, 0.18)

	if player.is_on_floor():
		var facing := -1.0 if player.sprite.flip_h else 1.0
		player.velocity.x = facing * lunge_speed * LUNGE_MULT[combo_step]

func Physics_Update(_delta: float) -> void:
	if player.is_hurt and not player.is_recovering:
		Transition(self, HURT)
		return
	if player.is_attacking:
		if player.can_dash() and player.input_component.consume(&"dash"):
			Transition(self, DASH)
		return

	if try_action_transitions():
		return
	var wants_to_move := player.input_component.get_input_direction_x() != 0.0 or not player.is_on_floor()
	if wants_to_move or not player.animation.is_playing():
		try_movement_transitions()

func Exit() -> void:
	if player.animation.current_animation in COMBO:
		player.animation.stop(true)
	_last_swing_end = player.input_component.now()
	player.is_attacking = false
	player.sword.set_deferred("monitoring", false)
	player.movement_component.speed_multiplier = 1.0
	player.movement_component.can_turn = true

func _pick_combo_step() -> void:
	var since_last_swing := player.input_component.now() - _last_swing_end
	if since_last_swing <= combo_reset_time and combo_step < COMBO.size() - 1:
		combo_step += 1
	else:
		combo_step = 0
