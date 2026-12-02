extends Hitbox

@export var player: Player
@export var facing_shape: FacingCollisionShape2D

var direction_modifier: float = 1
## How far behind the player (in pixels) an enemy can be and still get hit.
@export var behind_tolerance: float = 4.0

@export_group("Silksong-style")
@export var pogo_speed: float = 330.0
@export var hit_recoil: float = 90.0
@export_group("")

enum Aim { FORWARD = 0, UP = -1, DOWN = 1 }
var aim: int = Aim.FORWARD

const ATTACK_BOXES := {
	&"attack1": Rect2(18, -1, 36, 24),
	&"attack2": Rect2(19, -3, 38, 20),
	&"attack3": Rect2(16, 0, 34, 36),
}
const UP_BOX := Rect2(0, -20, 30, 28)
const DOWN_BOX := Rect2(0, 24, 28, 28)
var _forward_box: Rect2 = ATTACK_BOXES[&"attack1"]
var _base_size: Vector2 = Vector2.ONE

var base_damage: float
var base_knockback: float
var base_poise: float
var base_impact: float

var _pogoed_this_swing: bool = false


func _ready() -> void:
	# Runs Hitbox._ready()
	super()
	monitoring = false
	base_damage = damage
	base_knockback = knockback_force
	base_poise = poise_damage
	base_impact = impact
	if facing_shape and facing_shape.shape is RectangleShape2D:
		_base_size = (facing_shape.shape as RectangleShape2D).size
	_apply_shape()
	landed_hit.connect(_on_landed_hit)
	area_entered.connect(_on_area_entered_pogo)


func begin_swing() -> void:
	super()
	_pogoed_this_swing = false


func set_aim(new_aim: int) -> void:
	aim = new_aim
	_apply_shape()


func set_attack_shape(anim: StringName) -> void:
	_forward_box = ATTACK_BOXES.get(anim, ATTACK_BOXES[&"attack1"])
	_apply_shape()


func _apply_shape() -> void:
	if facing_shape == null:
		return
	var box: Rect2
	match aim:
		Aim.UP:
			box = UP_BOX
		Aim.DOWN:
			box = DOWN_BOX
		_:
			box = _forward_box
			box.position.x = box.position.x * direction_modifier
	facing_shape.rotation = 0.0
	facing_shape.position = box.position
	facing_shape.scale = box.size / _base_size


func can_hit(hurtbox: Hurtbox) -> bool:
	if not super(hurtbox):
		return false
	if aim != Aim.FORWARD:
		return true
	var facing := -1.0 if player.sprite.flip_h else 1.0
	var dx := hurtbox.global_position.x - player.global_position.x
	return dx * facing >= -behind_tolerance


func _on_landed_hit(_target: Hurtbox) -> void:
	if aim != Aim.DOWN:
		player.start_air_hang()
	if aim == Aim.FORWARD and is_first_hit_of_swing():
		var facing := -1.0 if player.sprite.flip_h else 1.0
		player.velocity.x = -facing * hit_recoil


func _on_area_entered_pogo(area: Area2D) -> void:
	if aim != Aim.DOWN or _pogoed_this_swing or not area is Hurtbox:
		return
	if area.owner == owner or area.owner == player:
		return
	_pogoed_this_swing = true
	player.pogo(pogo_speed)


func _on_player_facing_direction_changed(is_facing_right: bool) -> void:
	direction_modifier = 1 if is_facing_right else -1
	_apply_shape()


func transform_hitbox_attack_start() -> void:
	_apply_shape()


func transform_hitbox_attack_core() -> void:
	_apply_shape()
