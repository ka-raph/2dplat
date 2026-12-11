extends SkeletonState

@export var attack_cooldown: float = 0.8
@export var sprite: AnimatedSprite2D
@export var lunge_speed: float = 90.0
@export var friction: float = 600.0
@export var start_frame: int = 2
@export var swing_frame: int = 7
@export var recovery_frame: int = 9
@export var recovery_speed_scale: float = 3.5
@export var hyper_armor_frame: int = 5
@export var tell_frame: int = 4
@export var tell_color: Color = Color(1.9, 1.7, 1.2)

var player: Node2D
var _swinging := false
var _cooldown := 0.0
var _base_speed_scale := -1.0

func Enter():
	player = get_tree().get_first_node_in_group("Player")
	if _base_speed_scale < 0.0:
		_base_speed_scale = sprite.speed_scale
	if not sprite.frame_changed.is_connected(_on_frame_changed):
		sprite.frame_changed.connect(_on_frame_changed)
		sprite.animation_finished.connect(_on_animation_finished)
	_cooldown = 0.0
	if is_instance_valid(player) and (player.global_position.x > skeleton.global_position.x) == skeleton.is_facing_right:
		_start_swing()
	else:
		_swinging = false
		sprite.play("idle")

func Physics_Update(delta: float):
	skeleton.velocity.x = move_toward(skeleton.velocity.x, 0.0, friction * delta)
	if _swinging:
		return

	if not is_instance_valid(player):
		Transition(self, IDLE)
		return
	var is_facing_player := skeleton.turn_towards(player.global_position.x, sprite, delta)

	_cooldown -= delta
	var distance := player.global_position.distance_to(skeleton.global_position)
	if distance > 200:
		Transition(self, IDLE)
	elif distance > skeleton.attack_range:
		Transition(self, FOLLOWING)
	elif _cooldown <= 0.0 and is_facing_player:
		_start_swing()

func Exit():
	_swinging = false
	sprite.modulate = Color.WHITE
	sprite.speed_scale = _base_speed_scale
	skeleton.axe.set_deferred("monitoring", false)

func is_swinging() -> bool:
	return _swinging and sprite.animation == "attack" and sprite.frame >= hyper_armor_frame

func _start_swing() -> void:
	_swinging = true
	sprite.speed_scale = _base_speed_scale
	sprite.play("attack")
	sprite.frame = start_frame

func _on_frame_changed() -> void:
	if not _swinging or sprite.animation != "attack":
		return
	if sprite.frame == tell_frame:
		sprite.modulate = tell_color
		var tween := sprite.create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)
	elif sprite.frame == swing_frame:
		var facing := 1.0 if skeleton.is_facing_right else -1.0
		if not skeleton.is_path_blocked(facing):
			skeleton.velocity.x = facing * lunge_speed
	elif sprite.frame == recovery_frame:
		sprite.speed_scale = _base_speed_scale * recovery_speed_scale

func _on_animation_finished() -> void:
	if not _swinging or sprite.animation != "attack":
		return
	_swinging = false
	sprite.speed_scale = _base_speed_scale
	_cooldown = attack_cooldown
	sprite.play("idle")
