class_name Lift
extends AnimatableBody2D

signal departed
signal arrived

@export var source_layer: TileMapLayer
@export var cells: Rect2i = Rect2i(0, 0, 4, 1)
@export var travel: Vector2 = Vector2(0, 128)
@export var speed: float = 70.0
@export var start_delay: float = 0.6
@export var ride_both_ways: bool = true
@export var deck_thickness: float = 8.0
@export var arrive_shake: float = 1.5

enum Mode { WAITING, DELAY, MOVING }

var state: Mode = Mode.WAITING
var at_end: bool = false
var _from: Vector2
var _to: Vector2
var _t: float = 0.0
var _duration: float = 1.0
var _delay: float = 0.0
var _needs_reboard: bool = false
var _start_position: Vector2
var _player: Node2D


func _ready() -> void:
	sync_to_physics = true
	_start_position = position
	if source_layer == null:
		return
	var tiles := TileMapLayer.new()
	tiles.name = "Tiles"
	tiles.tile_set = source_layer.tile_set
	tiles.z_index = source_layer.z_index
	tiles.collision_enabled = false
	tiles.position = to_local(source_layer.global_position)
	add_child(tiles)
	for x in range(cells.position.x, cells.end.x):
		for y in range(cells.position.y, cells.end.y):
			var c := Vector2i(x, y)
			var sid := source_layer.get_cell_source_id(c)
			if sid == -1:
				continue
			tiles.set_cell(c, sid, source_layer.get_cell_atlas_coords(c), source_layer.get_cell_alternative_tile(c))
			source_layer.erase_cell(c)
	var tile_size := Vector2(source_layer.tile_set.tile_size)
	var top_left := tiles.position + Vector2(cells.position) * tile_size
	var width := cells.size.x * tile_size.x
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, deck_thickness)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = top_left + Vector2(width * 0.5, deck_thickness * 0.5)
	add_child(collision)


func _physics_process(delta: float) -> void:
	var riding := _player_on_deck()
	match state:
		Mode.WAITING:
			if not riding:
				_needs_reboard = false
			elif not _needs_reboard and (ride_both_ways or not at_end):
				state = Mode.DELAY
				_delay = start_delay
		Mode.DELAY:
			if not riding:
				state = Mode.WAITING
				return
			_delay -= delta
			if _delay <= 0.0:
				_depart()
		Mode.MOVING:
			_t = minf(_t + delta / _duration, 1.0)
			var next := _from.lerp(_to, smoothstep(0.0, 1.0, _t))
			var step := next - position
			var rider := _rider(step)
			position = next
			if rider:
				rider.global_position += step
			if _t >= 1.0:
				_arrive()


func _depart() -> void:
	_from = position
	_to = _start_position + (Vector2.ZERO if at_end else travel)
	_duration = maxf(_from.distance_to(_to) / maxf(speed, 1.0), 0.1) * 1.25
	_t = 0.0
	state = Mode.MOVING
	CombatFeedback.shake(arrive_shake * 0.5)
	departed.emit()


func _arrive() -> void:
	at_end = not at_end
	state = Mode.WAITING
	_needs_reboard = true
	CombatFeedback.shake(arrive_shake)
	arrived.emit()


func _player_on_deck() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
	if not _player is CharacterBody2D:
		return false
	var body := _player as CharacterBody2D
	if not body.is_on_floor():
		return false
	for i in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		if hit.get_collider() == self and hit.get_normal().y < -0.5:
			return true
	return false


func _rider(step: Vector2) -> CharacterBody2D:
	if not _player is CharacterBody2D:
		return null
	var body := _player as CharacterBody2D
	if body.velocity.y < -1.0:
		return null
	var hit := KinematicCollision2D.new()
	if body.test_move(body.global_transform, Vector2(0.0, 3.0 + maxf(step.y, 0.0)), hit) and hit.get_collider() == self:
		return body
	return null
