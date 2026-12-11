class_name GhostOrb
extends Node2D

signal popped

var velocity: Vector2 = Vector2.ZERO
var orbiting: bool = false
var damage: float = 1.0
var reflected_damage: float = 50.0
var lifetime: float = 3.0
var radius: float = 3.0
var color: Color = Color(0.72, 0.35, 1.0)
var hitbox: Hitbox
var _done: bool = false
var _t: float = 0.0


func _ready() -> void:
	_t = randf() * TAU
	hitbox = Hitbox.new()
	hitbox.target_group = &"Player"
	hitbox.damage = damage
	hitbox.knockback_force = 120.0
	hitbox.knockback_lift = 50.0
	hitbox.once_per_swing = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius + 1.0
	shape.shape = circle
	hitbox.add_child(shape)
	add_child(hitbox)
	hitbox.owner = self
	hitbox.landed_hit.connect(func(_target): pop())
	hitbox.body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_t += delta
	lifetime -= delta
	if not orbiting:
		global_position += velocity * delta
	if lifetime <= 0.0:
		pop()
		return
	for area in hitbox.get_overlapping_areas():
		if area is Hitbox and area.owner is Player and area.monitoring:
			pop()
			return
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + 0.15 * sin(_t * 12.0)
	draw_circle(Vector2.ZERO, (radius + 2.0) * pulse, Color(color, 0.25))
	draw_circle(Vector2.ZERO, radius * pulse, color)
	draw_circle(Vector2(-0.8, -0.8), radius * 0.4, Color(0.95, 0.85, 1.0))


func on_parried(_from_position: Vector2) -> void:
	if orbiting:
		pop()
		return
	velocity = -velocity * 1.4
	lifetime = 3.0
	hitbox.target_group = &"enemies"
	hitbox.damage = reflected_damage
	hitbox.once_per_swing = true
	hitbox.begin_swing()


func _on_body_entered(body: Node2D) -> void:
	if orbiting or body is CharacterBody2D:
		return
	pop()


func pop() -> void:
	if _done:
		return
	_done = true
	CombatFeedback.sparks(global_position, Vector2.UP, color, 6)
	popped.emit()
	queue_free()
