extends Hitbox

@export var animatedSprite: AnimatedSprite2D
@export var skeleton: Skeleton
@export var facing_shape: FacingCollisionShape2D
@export var active_from_frame: int = 7
@export var active_to_frame: int = 8

var _active: bool = false

func _ready() -> void:
	super()
	monitoring = false

func _on_animated_sprite_2d_frame_changed() -> void:
	var active := animatedSprite.animation == "attack" and animatedSprite.frame >= active_from_frame and animatedSprite.frame <= active_to_frame
	if active and not _active:
		begin_swing()
		# Sfx.play("axe_swing", global_position)
	_active = active
	set_deferred("monitoring", active)

func _on_enemy_facing_direction_changed(is_enemy_facing_right: bool) -> void:
	if is_enemy_facing_right:
		facing_shape.position = facing_shape.facing_right_postion
	else:
		facing_shape.position = facing_shape.facing_left_postion


func _on_animated_sprite_2d_animation_finished() -> void:
	if animatedSprite.animation == "attack":
		_active = false
		set_deferred("monitoring", false)
