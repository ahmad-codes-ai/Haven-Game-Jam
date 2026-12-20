extends CharacterBody2D

@export_enum("Right:1", "Left:-1") var facing_direction: int = 1
@export var max_health: int = 2
@export var damage: int = 1
@export var score_value: int = 150
@export var move_speed: float = 160.0
@export var jump_trigger_distance: float = 140.0
@export var min_jump_distance: float = 28.0
@export var jump_horizontal_speed: float = 340.0
@export var jump_vertical_velocity: float = -350.0
@export var jump_cooldown: float = 1.2
@export var ray_distance: float = 300.0
@export var lose_sight_distance: float = 450.0
@export var deadzone_x: float = 12.0
@export var flash_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var flash_duration: float = 0.12

@export_group("Alert Indicator")
@export var alert_arrow_scene: PackedScene
@export var alert_duration: float = 1.0
@export var alert_offset_y: float = -36.0
@export var alert_offset_left_x: float = -12.0
@export var alert_offset_right_x: float = 12.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var raycast: RayCast2D = $RayCast2D

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int
var is_chasing: bool = false
var target_player: Node2D = null
var jump_timer: float = 0.0
var _flash_tween: Tween
var _alert_instance: Node2D = null
var _alert_timer: float = 0.0

func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	sprite.flip_v = false
	sprite.flip_h = (facing_direction < 0)
	raycast.target_position = Vector2(ray_distance * facing_direction, 0.0)

func take_damage(amount: int = 1) -> void:
	health -= amount
	_flash_grey()
	if health <= 0:
		ScoreManager.add_score(score_value)
		_clear_alert_arrow()
		queue_free()

func _flash_grey() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = flash_color
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, flash_duration)

func _forget_target() -> void:
	is_chasing = false
	target_player = null

func _get_alert_offset() -> Vector2:
	var offset_x: float = alert_offset_right_x if facing_direction >= 0 else alert_offset_left_x
	return Vector2(offset_x, alert_offset_y)

func _show_alert_arrow() -> void:
	if alert_arrow_scene == null:
		return

	_alert_timer = alert_duration
	if is_instance_valid(_alert_instance):
		_alert_instance.visible = true
		_alert_instance.position = _get_alert_offset()
		return

	var arrow := alert_arrow_scene.instantiate() as Node2D
	if arrow == null:
		return

	add_child(arrow)
	arrow.position = _get_alert_offset()
	_alert_instance = arrow

func _clear_alert_arrow() -> void:
	_alert_timer = 0.0
	if is_instance_valid(_alert_instance):
		_alert_instance.queue_free()
	_alert_instance = null

func _update_alert_arrow(delta: float) -> void:
	if _alert_timer <= 0.0:
		return

	_alert_timer = maxf(0.0, _alert_timer - delta)
	if is_instance_valid(_alert_instance):
		_alert_instance.position = _get_alert_offset()
	if _alert_timer <= 0.0:
		_clear_alert_arrow()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	if jump_timer > 0.0:
		jump_timer -= delta

	_update_alert_arrow(delta)

	if raycast.is_colliding():
		var collider: Object = raycast.get_collider()
		if collider is CharacterBody2D and not collider.is_in_group("enemy"):
			var spotted_first_time: bool = (not is_chasing) or (target_player != collider)
			is_chasing = true
			target_player = collider as Node2D
			if spotted_first_time:
				_show_alert_arrow()

	if is_chasing:
		if not is_instance_valid(target_player) or global_position.distance_to(target_player.global_position) > lose_sight_distance:
			_forget_target()

	if is_chasing and is_instance_valid(target_player):
		var diff_x: float = target_player.global_position.x - global_position.x
		var abs_dx: float = absf(diff_x)
		var dir: float = signf(diff_x)

		if is_on_floor():
			if abs_dx > deadzone_x and dir != 0.0:
				facing_direction = int(dir)
				sprite.flip_h = (dir < 0.0)
				raycast.target_position.x = ray_distance * dir
				if is_instance_valid(_alert_instance):
					_alert_instance.position = _get_alert_offset()

			if abs_dx <= jump_trigger_distance and abs_dx >= min_jump_distance and jump_timer <= 0.0 and dir != 0.0:
				velocity.y = jump_vertical_velocity
				velocity.x = dir * jump_horizontal_speed
				jump_timer = jump_cooldown
			elif abs_dx > deadzone_x:
				velocity.x = dir * move_speed
			else:
				velocity.x = move_toward(velocity.x, 0.0, move_speed)
	elif is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, move_speed)

	move_and_slide()

	for i in get_slide_collision_count():
		var collision: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = collision.get_collider()
		if collider is CharacterBody2D and not collider.is_in_group("enemy"):
			if collider.has_method("take_damage"):
				collider.take_damage(damage)
			break
