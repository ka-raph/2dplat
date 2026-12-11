extends SkeletonState

@export var move_speed: float = 45.0
@export var acceleration: float = 400.0
@export var sprite: AnimatedSprite2D
@export var lose_distance: float = 150.0
@export var blocked_give_up_time: float = 1.0
@export var ignore_time: float = 3.0

var player: CharacterBody2D
var _blocked_time: float = 0.0

func Enter():
	player = get_tree().get_first_node_in_group("Player")
	_blocked_time = 0.0
	sprite.play("walk")

func Update(_delta: float):
	if not player or not is_instance_valid(player):
		Transition(self, IDLE)
		return

	var distance := player.global_position.distance_to(skeleton.global_position)
	if distance <= skeleton.attack_range:
		Transition(self, ATTACK)
	elif distance > lose_distance and not skeleton.sense.is_aware():
		_give_up()

func Physics_Update(delta: float):
	if not player or not is_instance_valid(player):
		return
	var direction = player.global_position - skeleton.global_position
	var is_facing_player := skeleton.turn_towards(player.global_position.x, sprite, delta)

	var target_speed := 0.0
	var out_of_reach := direction.length() > skeleton.attack_range
	var blocked := out_of_reach and skeleton.is_path_blocked(signf(direction.x))
	if is_facing_player and out_of_reach and not blocked:
		target_speed = signf(direction.x) * move_speed
	_blocked_time = _blocked_time + delta if blocked else 0.0
	if _blocked_time >= blocked_give_up_time:
		_give_up()
		return
	if target_speed != 0.0:
		if sprite.animation != "walk":
			sprite.play("walk")
	elif sprite.animation != "idle":
		sprite.play("idle")
	skeleton.velocity.x = move_toward(skeleton.velocity.x, target_speed, acceleration * delta)


func _give_up() -> void:
	skeleton.ignore_player_time = ignore_time
	Transition(self, IDLE)
