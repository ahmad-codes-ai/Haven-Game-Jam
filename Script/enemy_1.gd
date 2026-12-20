extends CharacterBody2D

@export_enum("Right:1", "Left:-1") var facing_direction: int = 1
@export var max_health: int = 2
@export var damage: int = 1
@export var score_value: int = 100
@export var chase_speed: float = 200.0
@export var ray_distance: float = 300.0
@export var lose_sight_distance: float = 450.0
@export var max_chase_y_diff: float = 64.0
@export var deadzone_x: float = 12.0
@export var contact_cooldown: float = 0.6
@export var flash_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var flash_duration: float = 0.12

@export_group("Alert Indicator")
@export var alert_arrow_scene: PackedScene
@export var alert_duration: float = 1.0
@export var alert_offset_y: float = -36.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var raycast: RayCast2D = $RayCast2D
@onready var hitbox: Area2D = $Hitbox

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int
var is_chasing: bool = false
var target_player: Node2D = null
var _flash_tween: Tween
var _contact_timer: float = 0.0
var _alert_instance: Node2D = null
var _alert_timer: float = 0.0

func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	sprite.flip_h = (facing_direction < 0)
	raycast.target_position = Vector2(ray_distance * facing_direction, 0.0)
	hitbox.body_entered.connect(_on_hitbox_body_entered)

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

func _show_alert_arrow() -> void:
	if alert_arrow_scene == null:
		return

	_alert_timer = alert_duration
	if is_instance_valid(_alert_instance):
		_alert_instance.visible = true
		return

	var arrow := alert_arrow_scene.instantiate() as Node2D
	if arrow == null:
		return

	add_child(arrow)
	arrow.position = Vector2(0.0, alert_offset_y)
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
		_alert_instance.position = Vector2(0.0, alert_offset_y)
	if _alert_timer <= 0.0:
		_clear_alert_arrow()

func _physics_process(delta: float) -> void:
	if _contact_timer > 0.0:
		_contact_timer = maxf(0.0, _contact_timer - delta)

	_update_alert_arrow(delta)

	if not is_on_floor():
		velocity.y += gravity * delta

	var spotted_this_frame: bool = false
	if raycast.is_colliding():
		var collider: Object = raycast.get_collider()
		if collider is CharacterBody2D and not collider.is_in_group("enemy"):
			var player_node := collider as Node2D
			if absf(player_node.global_position.y - global_position.y) <= max_chase_y_diff:
				if not is_chasing or target_player != collider:
					spotted_this_frame = true
				is_chasing = true
				target_player = player_node

	if spotted_this_frame:
		_show_alert_arrow()

	if is_chasing:
		if not is_instance_valid(target_player):
			_forget_target()
		else:
			var dist: float = global_position.distance_to(target_player.global_position)
			var y_diff: float = absf(target_player.global_position.y - global_position.y)
			if dist > lose_sight_distance or y_diff > max_chase_y_diff:
				_forget_target()

	if is_chasing and is_instance_valid(target_player):
		var dx: float = target_player.global_position.x - global_position.x
		if absf(dx) > deadzone_x:
			var direction: float = signf(dx)
			velocity.x = direction * chase_speed
			sprite.flip_h = (direction < 0.0)
			raycast.target_position.x = ray_distance * direction
		else:
			velocity.x = move_toward(velocity.x, 0.0, chase_speed)
	else:
		velocity.x = move_toward(velocity.x, 0.0, chase_speed)

	move_and_slide()

	if _contact_timer <= 0.0:
		for body in hitbox.get_overlapping_bodies():
			if body is CharacterBody2D and not body.is_in_group("enemy"):
				if body.has_method("take_damage"):
					body.take_damage(damage)
					_contact_timer = contact_cooldown
					break

func _on_hitbox_body_entered(body: Node2D) -> void:
	if _contact_timer > 0.0:
		return
	if body is CharacterBody2D and not body.is_in_group("enemy"):
		if body.has_method("take_damage"):
			body.take_damage(damage)
			_contact_timer = contact_cooldown
