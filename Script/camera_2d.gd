extends Camera2D

@export var player_path: NodePath
@export var follow_speed: float = 12.0
@export var instant_follow: bool = false
@export var y_offset: float = 0.0

var player: Node2D = null

func _ready() -> void:
	_find_player()
	if player != null and is_instance_valid(player):
		global_position = _get_desired_position()
		reset_smoothing()

func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		_find_player()
		if player == null:
			return

	var desired_pos: Vector2 = _get_desired_position()
	if instant_follow:
		global_position = desired_pos
	else:
		var weight: float = clampf(follow_speed * delta, 0.0, 1.0)
		global_position = global_position.lerp(desired_pos, weight)

func _get_desired_position() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.y + y_offset)

func _find_player() -> void:
	if not player_path.is_empty():
		player = get_node_or_null(player_path) as Node2D
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node2D
