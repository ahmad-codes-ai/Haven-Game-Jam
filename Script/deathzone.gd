extends Area2D

@export_file("*.tscn") var death_menu_path: String = "res://Scene/deathmenu.tscn"

var _triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return
	if body.is_in_group("player"):
		_triggered = true
		set_deferred("monitoring", false)
		if ScoreManager.has_method("on_player_died"):
			ScoreManager.on_player_died()
		if ScoreManager.has_method("reset_score"):
			ScoreManager.reset_score()
		if death_menu_path.is_empty():
			get_tree().call_deferred("reload_current_scene")
		else:
			get_tree().call_deferred("change_scene_to_file", death_menu_path)
