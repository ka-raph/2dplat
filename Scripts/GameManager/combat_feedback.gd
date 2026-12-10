extends Node

@export var shake_decay: float = 30.0
@export var kick_decay: float = 40.0
@export_group("Hitstop")
@export var hit_stop: float = 0.0
@export var finisher_stop: float = 0.03
@export var poise_break_stop: float = 0.04
@export var guard_stop: float = 0.03
@export var player_hurt_stop: float = 0.03
@export var stop_time_scale: float = 0.25
@export_group("")

var _shake: float = 0.0
var _kick: Vector2 = Vector2.ZERO
var _hitstop_id: int = 0
var _flash_rect: ColorRect
var _flash_tween: Tween

const SLASH_DIR := "res://Assets/Props Items and VFX/Grotto-escape-2-FX/sprites/"
const SLASH_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(mix(c.rgb, tint.rgb, 0.85), c.a * tint.a);
}
"""
var _slash_frames: SpriteFrames
var _slash_material: ShaderMaterial


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1, 0, 0, 0)
	layer.add_child(_flash_rect)
	# Load the slash VFX up front so the first hit doesn't stall while ~30 PNGs load from disk.
	_build_slash_frames()


func hitstop(duration: float, slow_scale: float = -1.0) -> void:
	if duration <= 0.0:
		return
	if slow_scale < 0.0:
		slow_scale = stop_time_scale
	_hitstop_id += 1
	var my_id := _hitstop_id
	Engine.time_scale = slow_scale

	await get_tree().create_timer(duration, true, false, true).timeout
	if my_id == _hitstop_id:
		Engine.time_scale = 1.0


func hitstop_then_slowmo(stop_time: float, slowmo_time: float, slowmo_scale: float) -> void:
	_hitstop_id += 1
	var my_id := _hitstop_id
	Engine.time_scale = 0.05
	await get_tree().create_timer(stop_time, true, false, true).timeout
	if my_id != _hitstop_id:
		return
	Engine.time_scale = slowmo_scale
	await get_tree().create_timer(slowmo_time, true, false, true).timeout
	if my_id == _hitstop_id:
		Engine.time_scale = 1.0


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func kick(direction: Vector2, strength: float) -> void:
	_kick += direction.normalized() * strength


func flash(color: Color, duration: float = 0.3) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash_rect.color = color
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, duration)


func slash_impact(at: Vector2, dir: Vector2, big: bool = false) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if _slash_frames == null:
		_build_slash_frames()
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = _slash_frames
	fx.material = _slash_material
	fx.z_index = 55
	var vertical := absf(dir.y) > absf(dir.x)
	if vertical:
		fx.rotation = PI / 2.0 if dir.y > 0.0 else -PI / 2.0
	else:
		fx.flip_h = dir.x < 0.0
	fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	scene.add_child(fx)
	fx.global_position = at + (dir * 4.0 if vertical else Vector2(dir.x * 4.0, -2.0))
	if big:
		fx.play(&"circular")
	else:
		fx.play(&"horizontal" if randf() < 0.6 else &"upward")
	fx.animation_finished.connect(fx.queue_free)


func _build_slash_frames() -> void:
	_slash_frames = SpriteFrames.new()
	_slash_frames.remove_animation(&"default")
	for anim: String in ["horizontal", "upward", "circular"]:
		_slash_frames.add_animation(anim)
		_slash_frames.set_animation_loop(anim, false)
		_slash_frames.set_animation_speed(anim, 30.0)
		var folder := SLASH_DIR + "slash-" + anim + "/"
		var files := Array(ResourceLoader.list_directory(folder))
		files.sort()
		for file in files:
			if file.ends_with(".png"):
				_slash_frames.add_frame(anim, load(folder + file))
	var shader := Shader.new()
	shader.code = SLASH_SHADER
	_slash_material = ShaderMaterial.new()
	_slash_material.shader = shader
	_slash_material.set_shader_parameter("tint", Color(1.0, 1.0, 1.0, 0.95))


func swing_slash(player: Node2D, aim: int) -> void:
	if _slash_frames == null:
		_build_slash_frames()
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = _slash_frames
	fx.material = _slash_material
	fx.z_index = 5
	fx.rotation = -PI / 2.0 if aim < 0 else PI / 2.0
	fx.position = Vector2(0, -20 if aim < 0 else 22)
	# Sfx.play("sword_swing", player.global_position, 0.0, 1.1)
	player.add_child(fx)
	fx.reset_physics_interpolation()
	fx.play(&"horizontal")
	fx.animation_finished.connect(fx.queue_free)


func rumble(weak: float, strong: float, duration: float) -> void:
	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(device, weak, strong, duration)


func sparks(at: Vector2, direction: Vector2, color: Color = Color(1.0, 0.95, 0.75), amount: int = 10) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(amount, 1)
	p.lifetime = 0.3
	p.explosiveness = 1.0
	p.direction = direction
	p.spread = 45.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 150.0
	p.gravity = Vector2(0, 350)
	p.damping_min = 80.0
	p.damping_max = 160.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = ramp
	p.z_index = 50
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	scene.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


func hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, damage: float, knockback: Vector2, killed: bool) -> void:
	var target := hurtbox.owner
	var dir := Vector2(signf(knockback.x), 0.0)
	if dir.x == 0.0:
		dir.x = 1.0
	var at := hurtbox.global_position

	if target and target.is_in_group("Player"):
		_on_player_hit(damage, dir, at)
		# Sfx.play("player_hurt", at, 2.0 if damage >= 2.0 else 0.0)
		return

	# if hitbox.owner is Player:
		# Sfx.play("sword_hit", at, 2.0 if killed else 0.0, 0.85 if killed else 1.0)

	var impact := hitbox.impact
	if hitbox.owner is Player:
		var slash_dir := dir
		var aim: int = int(hitbox.get("aim")) if "aim" in hitbox else 0
		if aim != 0:
			slash_dir = Vector2(0.0, signf(aim))
		slash_impact(at, slash_dir, impact >= 1.5)
	var broke_poise: bool = hurtbox.health.max_poise > 0.0 and hurtbox.health.last_hit_broke_poise
	sparks(at - dir * 4.0, dir, Color(1.0, 0.95, 0.75), int(6 * impact) + 6)

	if killed and target is CharacterBody2D:
		sparks(at, -dir, Color(1.0, 0.8, 0.5), 8)
		rumble(0.6, 0.6, 0.25)
	elif broke_poise:
		sparks(at, Vector2.UP, Color(1.0, 1.0, 1.0), 12)
		hitstop(poise_break_stop)
		rumble(0.5, 0.7, 0.2)
		shake(3.0 * impact)
		kick(dir, 6.0)
		flash(Color(1, 1, 1, 0.12), 0.15)
	elif not hitbox.once_per_swing or hitbox.is_first_hit_of_swing():
		hitstop(finisher_stop if impact >= 1.5 else hit_stop)
		rumble(0.35 * impact, 0.15 * impact, 0.1)
		shake(1.5 * impact)
		kick(dir, 2.0 * impact)


func deflect(_attacker: Hitbox, defender: Hurtbox) -> void:
	var at := defender.global_position
	# Sfx.play("parry", at, 1.0, 1.05)
	sparks(at, Vector2.UP, Color(1.0, 0.95, 0.6), 16)
	sparks(at, Vector2.LEFT, Color(1.0, 1.0, 1.0), 6)
	sparks(at, Vector2.RIGHT, Color(1.0, 1.0, 1.0), 6)
	flash(Color(1, 1, 1, 0.25), 0.2)
	hitstop_then_slowmo(0.08, 0.15, 0.5)
	shake(4.0)
	rumble(0.8, 0.4, 0.15)


func guard(attacker: Hitbox, defender: Hurtbox) -> void:
	var at := defender.global_position
	var origin: Vector2 = attacker.owner.global_position if attacker.owner is Node2D else attacker.global_position
	var dir := Vector2(signf(at.x - origin.x), 0.0)
	if dir.x == 0.0:
		dir.x = 1.0
	# Sfx.play("parry", at, -4.0, 0.8)
	sparks(at - dir * 6.0, -dir, Color(0.75, 0.85, 1.0), 8)
	hitstop(guard_stop)
	shake(2.0)
	kick(dir, 2.0)
	rumble(0.4, 0.2, 0.1)


func _on_player_hit(damage: float, dir: Vector2, at: Vector2) -> void:
	var heavy := damage >= 2.0
	sparks(at, dir, Color(0.9, 0.15, 0.15), 12 if heavy else 8)
	flash(Color(0.75, 0.0, 0.0, 0.35 if heavy else 0.22), 0.35)
	shake(3.5 if heavy else 2.5)
	kick(dir, 3.0 if heavy else 2.0)
	rumble(0.5, 1.0 if heavy else 0.6, 0.35 if heavy else 0.2)
	hitstop(player_hurt_stop * (1.5 if heavy else 1.0))


func _process(delta: float) -> void:
	if _shake <= 0.0 and _kick == Vector2.ZERO:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	_shake = move_toward(_shake, 0.0, shake_decay * real_delta)
	_kick = _kick.move_toward(Vector2.ZERO, kick_decay * real_delta)
	var wobble := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake + _kick
	if "shake_offset" in cam:
		cam.shake_offset = wobble
	else:
		cam.offset = wobble
