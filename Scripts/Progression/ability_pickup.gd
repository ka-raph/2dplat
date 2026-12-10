class_name AbilityPickup
extends Area2D

@export_enum("wall_slide", "wall_jump", "ledge_grab", "double_jump") var ability: String = "wall_slide"
@export var also_unlock: Array[String] = []
@export var display_name: String = ""

var _t: float = 0.0
@onready var _visual: Node2D = get_node_or_null("Visual")


func _ready() -> void:
	if Abilities.is_collected(StringName(ability)):
		queue_free()
		return
	monitoring = false
	body_entered.connect(_on_body_entered)
	await get_tree().physics_frame
	await get_tree().physics_frame
	monitoring = true


func _process(delta: float) -> void:
	_t += delta
	if _visual:
		_visual.position.y = sin(_t * 3.0) * 2.0


func _on_body_entered(body: Node2D) -> void:
	if not body is Player:
		return
	Abilities.unlock(StringName(ability))
	for a in also_unlock:
		Abilities.unlock(StringName(a))
	var label := Label.new()
	label.text = (display_name if display_name != "" else ability.capitalize()) + " unlocked!"
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.position = Vector2(-40, -30)
	label.z_index = 100
	body.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", -45.0, 1.5)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.5).set_delay(0.6)
	tween.tween_callback(label.queue_free)
	queue_free()
