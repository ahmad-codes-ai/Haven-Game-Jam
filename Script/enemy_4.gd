extends CharacterBody2D

@export var max_health: int = 2
@export var damage: int = 1
@export var score_value: int = 200
@export var contact_cooldown: float = 0.6

@export_group("Roaming Area")
@export var roam_width: float = 250.0
@export var roam_height: float = 120.0
@export var roam_speed: float = 100.0
@export var roam_retreat_time: float = 3.0

@export_group("Chasing")
@export var fly_speed: float = 220.0
@export var acceleration: float = 8.0
@export var lose_sight_distance: float = 500.0

@export_group("Hit Flash")
@export var flash_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var flash_duration: float = 0.12

@export_group("Alert Indicator")
@export var alert_arrow_scene: PackedScene
@export var alert_duration: float = 1.0
@export var alert_offset_y: float = -36.0
@export var alert_offset_left_x: float = -12.0
@export var alert_offset_right_x: float = 12.0

@onready var sprite: Sprite2D = $Sprite2D

var start_position: Vector2
var roam_target: Vector2
var raycasts: Array[RayCast2D] = []
var is_chasing: bool = false
var target_player: Node2D = null
var facing_dir: int = 1
var health: int
var _flash_tween: Tween
var _contact_timer: float = 0.0
var _roam_timer: float = 0.0
var _alert_instance: Node2D = null
var _alert_timer: float = 0.0

func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	start_position = global_position

	for node in find_children("*", "RayCast2D", true, false):
		if node is RayCast2D:
			raycasts.append(node)

	pick_new_roam_target()

func take_damage(amount: int = 1) -> void:
	health -= amount
	if health <= 0:
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.kill()
		_clear_alert_arrow()
		ScoreManager.add_score(score_value)
		queue_free()
		return

	_flash_grey()

func _flash_grey() -> void:
	if not sprite:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = flash_color
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, flash_duration)

func _forget_target() -> void:
	is_chasing = false
	target_player = null
	pick_new_roam_target()

func _get_alert_offset() -> Vector2:
	var offset_x: float = alert_offset_right_x if facing_dir >= 0 else alert_offset_left_x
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
	if _contact_timer > 0.0:
		_contact_timer = maxf(0.0, _contact_timer - delta)

	_update_alert_arrow(delta)

	if not is_chasing:
		for ray in raycasts:
			if ray.is_colliding():
				var collider: Object = ray.get_collider()
				if collider is CharacterBody2D and not collider.is_in_group("enemy"):
					var spotted_first_time: bool = (not is_chasing) or (target_player != collider)
					is_chasing = true
					target_player = collider as Node2D
					if spotted_first_time:
						_show_alert_arrow()
					break

	if is_chasing:
		if not is_instance_valid(target_player) or global_position.distance_to(target_player.global_position) > lose_sight_distance:
			_forget_target()

	var desired_velocity: Vector2 = Vector2.ZERO
	if is_chasing and is_instance_valid(target_player):
		var dir: Vector2 = (target_player.global_position - global_position).normalized()
		desired_velocity = dir * fly_speed
		update_facing(dir.x)
	else:
		_roam_timer -= delta
		var to_target: Vector2 = roam_target - global_position
		if to_target.length() < 10.0 or _roam_timer <= 0.0:
			pick_new_roam_target()
			to_target = roam_target - global_position

		if to_target.length() >= 1.0:
			var dir: Vector2 = to_target.normalized()
			desired_velocity = dir * roam_speed
			update_facing(dir.x)

	velocity = velocity.lerp(desired_velocity, clampf(acceleration * delta, 0.0, 1.0))
	move_and_slide()

	if not is_chasing and get_slide_collision_count() > 0:
		pick_new_roam_target()

	if _contact_timer <= 0.0:
		for i in get_slide_collision_count():
			var collision: KinematicCollision2D = get_slide_collision(i)
			var collider: Object = collision.get_collider()
			if collider is CharacterBody2D and not collider.is_in_group("enemy"):
				if collider.has_method("take_damage"):
					collider.take_damage(damage)
					_contact_timer = contact_cooldown
				break

func pick_new_roam_target() -> void:
	var half_w: float = roam_width * 0.5
	var half_h: float = roam_height * 0.5
	roam_target = start_position + Vector2(
		randf_range(-half_w, half_w),
		randf_range(-half_h, half_h)
	)
	_roam_timer = roam_retreat_time

func update_facing(dir_x: float) -> void:
	if absf(dir_x) < 0.05:
		return
	var new_dir: int = 1 if dir_x > 0.0 else -1
	if new_dir != facing_dir:
		facing_dir = new_dir
		if sprite:
			sprite.flip_h = (facing_dir < 0)
		for ray in raycasts:
			ray.target_position.x = absf(ray.target_position.x) * facing_dir
			ray.position.x = absf(ray.position.x) * facing_dir
		if is_instance_valid(_alert_instance):
			_alert_instance.position = _get_alert_offset()
