extends DemonState

func Enter() -> void:
	demon.velocity = Vector2.ZERO
	demon.set_deferred("collision_layer", 0)
	demon.set_deferred("collision_mask", 0)
	for child in demon.get_children():
		if child is Area2D:
			child.set_deferred("monitoring", false)
			child.set_deferred("monitorable", false)
	demon.sprite.modulate = Color.WHITE
	demon.sprite.play("death")
	# Sfx.play("fireball_impact", demon.global_position, 2.0, 0.7)
	if not demon.sprite.animation_finished.is_connected(_on_finished):
		demon.sprite.animation_finished.connect(_on_finished)

func Physics_Update(_delta: float) -> void:
	demon.velocity = Vector2.ZERO

func _on_finished() -> void:
	if demon.sprite.animation == "death":
		demon.queue_free()
