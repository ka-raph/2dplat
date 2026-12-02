extends Node2D

@export var start_level: PackedScene
@export var fall_margin: float = 200.0

@onready var level_holder: Node2D = $World/Level
@onready var player: Player = $World/Player
@onready var fade_rect: ColorRect = $World/FadeLayer/FadeRect

var current_level: Node
var is_transitioning := false
var spawn_position := Vector2.ZERO
var kill_y := INF

func _ready() -> void:
	_swap_level(start_level, "Start")

func change_level(level_path: String, spawn_name: String) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	player.set_physics_process(false)             # freeze the player during the fade
	ResourceLoader.load_threaded_request(level_path)  # start loading in the background
	await _fade(1.0)                              # fade to black
	while ResourceLoader.load_threaded_get_status(level_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var packed := ResourceLoader.load_threaded_get(level_path) as PackedScene
	if packed == null:
		packed = load(level_path) as PackedScene
	if packed:
		_swap_level(packed, spawn_name)
	else:
		push_error("Could not load level: %s" % level_path)
	await _fade(0.0)                              # fade back in
	fade_rect.visible = false
	player.set_physics_process(true)
	is_transitioning = false

func _swap_level(scene: PackedScene, spawn_name: String) -> void:
	if current_level:
		current_level.queue_free()                # truly unloads it: physics, audio, everything
	current_level = scene.instantiate()
	current_level.visible = true
	level_holder.add_child(current_level)
	kill_y = _find_level_bottom(current_level) + fall_margin
	var spawn := current_level.find_child(spawn_name) as Marker2D
	if spawn == null:
		var markers := current_level.find_children("*", "Marker2D", true, false)
		if not markers.is_empty():
			spawn = markers[0]
	spawn_position = spawn.global_position if spawn else player.global_position
	if spawn:
		player.global_position = spawn.global_position
		player.velocity = Vector2.ZERO
		player.reset_physics_interpolation()
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam is PlayerCamera:
			cam.snap()
		elif cam:
			cam.reset_smoothing()

func _physics_process(_delta: float) -> void:
	if is_transitioning or player.global_position.y < kill_y:
		return
	player.global_position = spawn_position
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam is PlayerCamera:
		cam.snap()
	if not player.health.invulnerable:
		player.health.take_damage(1.0, Vector2.ZERO, 0.0)


func _find_level_bottom(level: Node) -> float:
	var bottom := -INF
	for layer in level.find_children("*", "TileMapLayer", true, false):
		var used: Rect2i = layer.get_used_rect()
		if used.size == Vector2i.ZERO:
			continue
		var y: float = layer.to_global(layer.map_to_local(used.end)).y
		bottom = maxf(bottom, y)
	return bottom if bottom > -INF else 2000.0


func _fade(alpha: float) -> Signal:
	fade_rect.visible = true
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", alpha, 0.3)
	return tween.finished
