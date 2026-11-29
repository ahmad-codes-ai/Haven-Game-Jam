extends Node

signal score_changed(new_score: int)
var score: int = 0
var high_score: int = 0
var last_run_score: int = 0
var custom_spawn_pos: Vector2 = Vector2.ZERO
var has_custom_spawn: bool = false

func add_score(amount: int) -> void:
	score += amount
	if score > high_score:
		high_score = score
	score_changed.emit(score)

func on_player_died() -> void:
	last_run_score = score
	reset_score()

func reset_score() -> void:
	score = 0
	score_changed.emit(score)
	
func set_next_spawn(pos: Vector2) -> void:
	custom_spawn_pos = pos
	has_custom_spawn = true

func consume_next_spawn() -> Variant:
	if not has_custom_spawn:
		return null
	has_custom_spawn = false
	return custom_spawn_pos
