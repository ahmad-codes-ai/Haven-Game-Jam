extends Area2D

@export_file("*.tscn") var target_scene_path: String
@export var point_cost: int = 50
@export var custom_spawn_position: Vector2 = Vector2(200.0, 120.0)
@export var allow_negative_score: bool = false

var _triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _triggered or target_scene_path.is_empty():
		return
	if not body.is_in_group("player"):
		return

	_triggered = true
	set_deferred("monitoring", false)

	_deduct_points(point_cost)
	ScoreManager.set_next_spawn(custom_spawn_position)

	get_tree().call_deferred("change_scene_to_file", target_scene_path)

func _deduct_points(amount: int) -> void:
	if amount <= 0:
		return
	if ScoreManager.has_method("add_score"):
		var current: int = ScoreManager.score if "score" in ScoreManager else 0
		if not allow_negative_score:
			amount = min(amount, max(current, 0))
		ScoreManager.add_score(-amount)
