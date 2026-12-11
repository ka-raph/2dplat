extends PlayerState

@export var start_speed: float = 520.0
@export var end_speed: float = 220.0
@export var dash_time: float = 0.16
@export var afterimage_interval: float = 0.035
@export var afterimage_color: Color = Color(0.6, 0.85, 1.0, 0.55)

var _direction: float = 1.0
var _elapsed: float = 0.0
var _afterimage_timer: float = 0.0

func Enter() -> void:
	if not player.is_on_floor():
		player.air_dashes_left -= 1
	player.is_dashing = true
	player.spend_stamina(player.dash_stamina_cost)
	player.animation.play("dash")

	_direction = player.input_component.get_input_direction_x()
	if _direction == 0.0:
		_direction = 1.0 if not player.sprite.flip_h else -1.0
	_direction = signf(_direction)
	player.movement_component.handle_horizontal_flip(_direction)

	_elapsed = 0.0
	_afterimage_timer = 0.0
	player.velocity = Vector2(_direction * start_speed, 0.0)
	_spawn_afterimage()
	player.squash(1.3, 0.8, 0.2)
	# Sfx.play("dash", player.global_position)
	CombatFeedback.kick(Vector2(_direction, 0.0), 2.0)
	player.dashed.emit() # Signal for if we use say a rune system on dash (something happens) Can be removed otherwise

func Physics_Update(delta: float) -> void:
	if player.is_dashing:
		_elapsed += delta
		var t := clampf(_elapsed / dash_time, 0.0, 1.0)
		var speed := lerpf(start_speed, end_speed, 1.0 - pow(1.0 - t, 2.0))
		player.velocity = Vector2(_direction * speed, 0.0)

		if afterimage_interval > 0.0:
			_afterimage_timer += delta
			if _afterimage_timer >= afterimage_interval:
				_afterimage_timer = 0.0
				_spawn_afterimage()
		return

	if try_action_transitions():
		return
	try_movement_transitions()

func Exit() -> void:
	player.is_dashing = false
	var max_speed := player.movement_component.speed
	player.velocity.x = clampf(player.velocity.x, -max_speed, max_speed)

func _spawn_afterimage() -> void:
	var frames := player.sprite.sprite_frames
	if frames == null or player.get_parent() == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = frames.get_frame_texture(player.sprite.animation, player.sprite.frame)
	ghost.flip_h = player.sprite.flip_h
	ghost.centered = player.sprite.centered
	ghost.offset = player.sprite.offset
	ghost.modulate = afterimage_color
	ghost.z_index = player.z_index
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var parent := player.get_parent()
	parent.add_child(ghost)
	parent.move_child(ghost, player.get_index())
	ghost.global_transform = player.sprite.global_transform
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tween.tween_callback(ghost.queue_free)
