class_name Fireball
extends Node2D

const TEXTURE_PATH := "res://Assets/Characters/Enemies and NPC/Flying Demon 2D Pixel Art/Sprites/projectile.png"

var velocity: Vector2 = Vector2.LEFT * 150.0
var damage: float = 1.0
var reflected_damage: float = 80.0
var lifetime: float = 3.0
var hitbox: Hitbox
var _done: bool = false


func _ready() -> void:
	rotation = velocity.angle() + PI
	var sprite := Sprite2D.new()
	sprite.texture = load(TEXTURE_PATH)
	add_child(sprite)

	hitbox = Hitbox.new()
	hitbox.target_group = &"Player"
	hitbox.damage = damage
	hitbox.knockback_force = 140.0
	hitbox.knockback_lift = 60.0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	shape.position = Vector2(-10, 1)
	hitbox.add_child(shape)
	add_child(hitbox)
	hitbox.owner = self
	hitbox.landed_hit.connect(func(_t): _explode())
	hitbox.body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		_explode()


func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		return
	_explode()


func on_parried(_from_position: Vector2) -> void:
	velocity = -velocity * 1.4
	rotation = velocity.angle() + PI
	lifetime = 3.0
	hitbox.target_group = &"enemies"
	hitbox.damage = reflected_damage
	hitbox.begin_swing()


func _explode() -> void:
	if _done:
		return
	_done = true
	# Sfx.play("fireball_impact", global_position)
	CombatFeedback.sparks(global_position, -velocity.normalized(), Color(1.0, 0.6, 0.2), 10)
	queue_free()
