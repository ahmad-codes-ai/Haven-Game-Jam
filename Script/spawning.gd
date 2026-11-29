extends Node2D

@onready var portal_spawn: Marker2D = get_node_or_null("PortalSpawn")

func _ready() -> void:
	call_deferred("_apply_portal_spawn")

func _apply_portal_spawn() -> void:
	if not ScoreManager.has_method("consume_next_spawn"):
		return
	var spawn_override = ScoreManager.consume_next_spawn()
	if spawn_override == null:
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return

	if portal_spawn != null:
		player.global_position = portal_spawn.global_position
	else:
		player.global_position = spawn_override

	if "velocity" in player:
		player.velocity = Vector2.ZERO
