extends DemonState

@export var tell_frame: int = 1
@export var fire_frame: int = 3
@export var tell_color: Color = Color(1.9, 1.5, 1.1)
@export var projectile_speed: float = 320.0
@export var projectile_damage: float = 1.0
@export var reflected_damage: float = 80.0
@export var cooldown: float = 2.2
@export var mouth_offset: Vector2 = Vector2(-10, 8)

var _active: bool = false
var _fired: bool = false

func Enter() -> void:
	_active = true
	_fired = false
	if not demon.sprite.frame_changed.is_connected(_on_frame_changed):
		demon.sprite.frame_changed.connect(_on_frame_changed)
		demon.sprite.animation_finished.connect(_on_animation_finished)
	demon.sprite.play("attack")
	demon.velocity *= 0.3

func Physics_Update(delta: float) -> void:
	demon.velocity = demon.velocity.move_toward(Vector2.ZERO, 300.0 * delta)

func Exit() -> void:
	_active = false
	demon.sprite.modulate = Color.WHITE
	demon.attack_ready_at_ms = Time.get_ticks_msec() + int(cooldown * 1000.0)

func _on_frame_changed() -> void:
	if not _active or demon.sprite.animation != "attack":
		return
	if demon.sprite.frame == tell_frame:
		demon.sprite.modulate = tell_color
		var tween := demon.sprite.create_tween()
		tween.tween_property(demon.sprite, "modulate", Color.WHITE, 0.2)
	elif demon.sprite.frame == fire_frame and not _fired:
		_fired = true
		_fire()

func _on_animation_finished() -> void:
	if _active and demon.sprite.animation == "attack":
		Transition(self, CHASE)

func _fire() -> void:
	var p := demon.get_player()
	if not is_instance_valid(p):
		return
	var mouth := mouth_offset
	if demon.is_facing_right():
		mouth.x = -mouth.x
	var from := demon.global_position + mouth
	var dir := (p.global_position - from).normalized()
	if not demon.is_in_front(p.global_position):
		dir = Vector2(1.0 if demon.is_facing_right() else -1.0, 0.0)
	var fireball := Fireball.new()
	fireball.velocity = dir * projectile_speed
	fireball.damage = projectile_damage
	fireball.reflected_damage = reflected_damage
	demon.get_parent().add_child(fireball)
	# Sfx.play("fireball_cast", from)
	fireball.global_position = from
	fireball.reset_physics_interpolation()
