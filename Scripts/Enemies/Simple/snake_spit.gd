class_name SnakeSpit
extends Node2D

const FRAMES_PATH := "res://Scenes/Enemy Scenes/snake_spit_frames.tres"

var velocity: Vector2 = Vector2.RIGHT * 130.0
var damage: float = 1.0
var reflected_damage: float = 50.0
var gravity: float = 60.0
var lifetime: float = 3.0
var hitbox: Hitbox
var _sprite: AnimatedSprite2D
var _done: bool = false


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = load(FRAMES_PATH)
	_sprite.play(&"fly")
	add_child(_sprite)
	hitbox = Hitbox.new()
	hitbox.target_group = &"Player"
	hitbox.damage = damage
	hitbox.knockback_force = 110.0
	hitbox.knockback_lift = 50.0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 3.5
	shape.shape = circle
	hitbox.add_child(shape)
	add_child(hitbox)
	hitbox.owner = self
	hitbox.landed_hit.connect(func(_target): _burst())
	hitbox.body_entered.connect(_on_body_entered)
	_update_facing()


func _physics_process(delta: float) -> void:
	velocity.y += gravity * delta
	global_position += velocity * delta
	_update_facing()
	lifetime -= delta
	if lifetime <= 0.0:
		_burst()


func _update_facing() -> void:
	if _sprite:
		_sprite.flip_h = velocity.x < 0.0


func on_parried(_from_position: Vector2) -> void:
	velocity = -velocity * 1.3
	lifetime = 3.0
	hitbox.target_group = &"enemies"
	hitbox.damage = reflected_damage
	hitbox.begin_swing()


func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		return
	_burst()


func _burst() -> void:
	if _done:
		return
	_done = true
	CombatFeedback.sparks(global_position, -velocity.normalized(), Color(0.55, 0.9, 0.3), 6)
	queue_free()
