class_name EnemySense
extends Node

const LAYER_WALLS := 1

var sight_range: float = 140.0
var sight_range_behind: float = 45.0
var feel_radius: float = 55.0
var hearing_radius: float = 90.0
var loud_hearing_radius: float = 160.0
var memory_time: float = 3.0
var share_radius: float = 100.0
var check_interval: float = 0.1
var eye_offset: Vector2 = Vector2(0.0, -8.0)

var alert_time: float = 0.0
var _check_timer: float = 0.0
var _body: Node2D
var _player: Node2D


static func attach(body: Node2D, settings: Dictionary) -> EnemySense:
	var sense := EnemySense.new()
	sense.name = "EnemySense"
	for key in settings:
		sense.set(key, settings[key])
	body.add_child(sense)
	return sense


func _ready() -> void:
	_body = get_parent() as Node2D
	_check_timer = randf() * check_interval


func _physics_process(delta: float) -> void:
	alert_time = maxf(alert_time - delta, 0.0)
	_check_timer -= delta
	if _check_timer > 0.0:
		return
	_check_timer = check_interval
	var p := get_player()
	if p and detects(p):
		alert()


func get_player() -> Node2D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
	return _player


func is_aware() -> bool:
	return alert_time > 0.0


func alert(duration: float = -1.0, share: bool = true) -> void:
	var was_aware := is_aware()
	alert_time = maxf(alert_time, memory_time if duration < 0.0 else duration)
	if not share or was_aware:
		return
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == _body or not other is Node2D:
			continue
		if (other as Node2D).global_position.distance_to(_body.global_position) > share_radius:
			continue
		var other_sense := other.get_node_or_null("EnemySense") as EnemySense
		if other_sense:
			other_sense.alert(memory_time, false)


func detects(target: Node2D) -> bool:
	var distance := target.global_position.distance_to(_body.global_position)
	if distance > maxf(sight_range, loud_hearing_radius):
		return false
	var in_front := true
	if _body.has_method("is_in_front"):
		in_front = _body.is_in_front(target.global_position)
	var los := has_line_of_sight(target)
	if los and (distance < feel_radius or distance < (sight_range if in_front else sight_range_behind)):
		return true
	var noise := _noise_radius(target)
	return noise > 0.0 and distance < noise and (los or distance < noise * 0.5)


func has_line_of_sight(target: Node2D) -> bool:
	var from := _body.global_position + eye_offset
	var to := target.global_position + Vector2(0.0, -4.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, LAYER_WALLS)
	var exclude: Array[RID] = []
	if _body is CollisionObject2D:
		exclude.append((_body as CollisionObject2D).get_rid())
	if target is CollisionObject2D:
		exclude.append((target as CollisionObject2D).get_rid())
	query.exclude = exclude
	return _body.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _noise_radius(target: Node2D) -> float:
	if not target is Player:
		return 0.0
	var p := target as Player
	if p.is_attacking or p.is_dashing:
		return loud_hearing_radius
	if p.is_on_floor() and absf(p.velocity.x) > 60.0:
		return hearing_radius
	if not p.is_on_floor() and p.velocity.y > 250.0:
		return hearing_radius
	return 0.0
