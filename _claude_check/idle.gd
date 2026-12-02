extends SkeletonState

@export var move_speed: float = 10.0
@export var sprite: AnimatedSprite2D

var player: CharacterBody2D
var move_direction: Vector2
var wander_time: float = 5.0

func randomize_wander():
	move_direction = Vector2(randf_range(-1, 1), 0).normalized()
	wander_time = randf_range(1, 3)

func Enter():
	player = get_tree().get_first_node_in_group("Player")
	randomize_wander()
	if skeleton.ignore_player_time > 0.0 and player and is_instance_valid(player):
		move_direction.x = -signf(player.global_position.x - skeleton.global_position.x)
	sprite.play("idle")

func Update(delta: float):
	wander_time -= delta
	if wander_time <= 0:
		randomize_wander()

	if skeleton.ignore_player_time <= 0.0 and player and is_instance_valid(player) and skeleton.can_see(player):
		Transition(self, FOLLOWING)

func Physics_Update(_delta: float):
	var dir := signf(move_direction.x)
	if dir != 0.0 and skeleton.is_path_blocked(dir):
		move_direction.x = -move_direction.x
		dir = -dir
	skeleton.velocity.x = move_direction.x * move_speed
	if dir != 0.0:
		skeleton.face_towards(skeleton.global_position.x + dir, sprite)
