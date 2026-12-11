class_name HealthComponent
extends Node

signal damaged(amount: float, knockback: Vector2)
signal died
signal invulnerability_ended
signal deflected(attacker: Hitbox)

@export var max_health: float = 100.0
@export var invulnerability_time: float = 0.2
@export var max_poise: float = 0.0
@export var poise_regen_delay: float = 2.0

var health: float
var damage_multiplier: float = 1.0
var deflecting: bool = false
var guarding: bool = false
var invulnerable: bool = false
var _iframes_active: bool = false
var poise: float
var last_hit_broke_poise: bool = true
var _last_poise_hit_ms: int = -100000


func _ready() -> void:
	health = max_health
	poise = max_poise


func is_dead() -> bool:
	return health <= 0.0


# Returns true if the hit actually landed.
func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, poise_damage: float = 0.0) -> bool:
	var final_amount := amount * damage_multiplier
	if is_dead() or invulnerable or _iframes_active or final_amount <= 0.0:
		return false

	health = maxf(health - final_amount, 0.0)
	_apply_poise_damage(poise_damage)
	damaged.emit(final_amount, knockback)
	if is_dead():
		died.emit()
	elif invulnerability_time > 0.0:
		_start_iframes()
	return true


# Kept separate so take_damage() so its nota duplicate call.
func _start_iframes() -> void:
	_iframes_active = true
	await get_tree().create_timer(invulnerability_time).timeout
	_iframes_active = false
	invulnerability_ended.emit()


func _apply_poise_damage(poise_damage: float) -> void:
	if max_poise <= 0.0:
		last_hit_broke_poise = true
		return
	var now := Time.get_ticks_msec()
	if now - _last_poise_hit_ms > int(poise_regen_delay * 1000.0):
		poise = max_poise
	_last_poise_hit_ms = now
	poise -= poise_damage
	last_hit_broke_poise = poise <= 0.0
	if last_hit_broke_poise:
		poise = max_poise
