class_name Abilities
extends RefCounted

const WALL_SLIDE := &"wall_slide"
const WALL_JUMP := &"wall_jump"
const LEDGE_GRAB := &"ledge_grab"
const DOUBLE_JUMP := &"double_jump"
const ALL: Array[StringName] = [WALL_SLIDE, WALL_JUMP, LEDGE_GRAB, DOUBLE_JUMP]

const TESTING_UNLOCK_ALL := true

static var _unlocked: Dictionary = {}


static func has(ability: StringName) -> bool:
	if TESTING_UNLOCK_ALL and OS.has_feature("editor"):
		return true
	return _unlocked.has(ability)


static func is_collected(ability: StringName) -> bool:
	return _unlocked.has(ability)


static func unlock(ability: StringName) -> void:
	_unlocked[ability] = true


static func lock(ability: StringName) -> void:
	_unlocked.erase(ability)


static func unlock_all() -> void:
	for a in ALL:
		_unlocked[a] = true


static func reset() -> void:
	_unlocked.clear()
