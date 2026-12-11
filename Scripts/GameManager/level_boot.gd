extends Node

const GAME_SCENE := "res://Scenes/game.tscn"


func _ready() -> void:
	if get_tree().current_scene == owner:
		_boot.call_deferred()


func _boot() -> void:
	var tree := get_tree()
	var level_root := tree.current_scene
	var game := (load(GAME_SCENE) as PackedScene).instantiate()
	game.start_level = load(level_root.scene_file_path) as PackedScene
	tree.root.remove_child(level_root)
	level_root.queue_free()
	tree.root.add_child(game)
	tree.current_scene = game
