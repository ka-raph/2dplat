class_name PlayerHUD
extends CanvasLayer

const HEALTH_COLOR := Color(0.95, 0.95, 0.92)
const HEALTH_LOST_COLOR := Color(1.0, 0.35, 0.3)
const STAMINA_WIDTH := 56.0
const STAMINA_COLOR := Color(0.3, 0.75, 0.35)
const STAMINA_EMPTY_COLOR := Color(0.85, 0.5, 0.2)

var player: Player

var _health_label: Label
var _stamina_back: ColorRect
var _stamina_fill: ColorRect
var _last_health: int = -1
var _flash: float = 0.0


func _ready() -> void:
	layer = 5
	_health_label = Label.new()
	_health_label.position = Vector2(6, 2)
	_health_label.add_theme_font_size_override("font_size", 12)
	_health_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_health_label.add_theme_constant_override("outline_size", 3)
	_health_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_health_label)
	_stamina_back = _make_rect(Vector2(6, 20), Vector2(STAMINA_WIDTH + 2, 5), Color(0, 0, 0, 0.6))
	_stamina_fill = _make_rect(Vector2(7, 21), Vector2(STAMINA_WIDTH, 3), STAMINA_COLOR)


func _make_rect(pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = pos
	rect.size = size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)

	var hp := int(ceil(player.health.health))
	if _last_health >= 0 and hp < _last_health:
		_flash = 0.35
	_last_health = hp
	_flash = maxf(_flash - real_delta, 0.0)
	_health_label.text = "HP %d" % hp
	_health_label.add_theme_color_override("font_color", HEALTH_LOST_COLOR if _flash > 0.0 else HEALTH_COLOR)

	var show_stamina := player.use_stamina
	_stamina_back.visible = show_stamina
	_stamina_fill.visible = show_stamina
	if show_stamina:
		var st := clampf(player.stamina / player.max_stamina, 0.0, 1.0)
		_stamina_fill.size.x = STAMINA_WIDTH * st
		_stamina_fill.color = STAMINA_EMPTY_COLOR if st <= 0.0 else STAMINA_COLOR
