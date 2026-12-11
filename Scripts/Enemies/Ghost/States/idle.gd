class_name GhostIdle
extends State

@export var ghost: Ghost
@export var move_speed: float = 10.0

var player: CharacterBody2D

var move_direction: Vector2
var wander_time: float

func randomize_wander():
	move_direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
	wander_time = randf_range(1, 3)

func Enter():
	ghost.sprite.play("idle")
	player = get_tree().get_first_node_in_group("Player")
	randomize_wander()

func Update(delta: float):
	if wander_time > 0:
		wander_time -= delta
	else:
		randomize_wander()

func Physics_Update(_delta: float):
	if ghost.is_stunned():
		return  # Let knockback play out
	ghost.velocity = move_direction * move_speed
	if absf(move_direction.x) > 0.2:
		ghost.face_towards(ghost.global_position.x + move_direction.x)

	if not is_instance_valid(player):
		return
	if ghost.can_see(player):
		Transition(self, "Follow")
