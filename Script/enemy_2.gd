extends CharacterBody2D

@export var max_health: int = 2
@export var damage: int = 1
@export var score_value: int = 150
@export var bullet_scene: PackedScene
@export var bullet_speed: float = 400.0
@export var ray_distance: float = 350.0
@export var lose_sight_distance: float = 500.0
@export var fire_cooldown: float = 1.2
@export_enum("Right:1", "Left:-1") var facing_direction: int = 1
@export var flash_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var flash_duration: float = 0.12
@export var shoot_sound: AudioStream

@export_group("Alert Indicator")
@export var alert_arrow_scene: PackedScene
@export var alert_duration: float = 1.0
@export var alert_offset_y: float = -36.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var raycast: RayCast2D = $RayCast2D
@onready var muzzle: Marker2D = $GunMuzzle

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int
var shoot_timer: float = 0.0
var has_seen_player: bool = false
var target_player: Node2D = null
var _flash_tween: Tween
var _shoot_player: AudioStreamPlayer2D
var _alert_instance: Node2D = null
var _alert_timer: float = 0.0

func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	_apply_facing()
	_shoot_player = AudioStreamPlayer2D.new()
	add_child(_shoot_player)

func _apply_facing() -> void:
	sprite.flip_h = (facing_direction < 0)
	raycast.target_position = Vector2(ray_distance * facing_direction, 0.0)
	muzzle.position.x = absf(muzzle.position.x) * facing_direction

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
	if not is_on_floor():
		velocity.y += gravity * delta
	if shoot_timer > 0.0:
		shoot_timer -= delta

	_update_alert_arrow(delta)

	if raycast.is_colliding():
		var collider: Object = raycast.get_collider()
		if collider is CharacterBody2D and not collider.is_in_group("enemy"):
			var spotted_first_time: bool = (not has_seen_player) or (target_player != collider)
			has_seen_player = true
			target_player = collider as Node2D
			if spotted_first_time:
				_show_alert_arrow()
			if shoot_timer <= 0.0:
				shoot()
				shoot_timer = fire_cooldown

	if has_seen_player:
		if not is_instance_valid(target_player) or global_position.distance_to(target_player.global_position) > lose_sight_distance:
			has_seen_player = false
			target_player = null

	move_and_slide()

func shoot() -> void:
	if bullet_scene == null:
		return

	_apply_facing()
	var shot_dir: Vector2 = Vector2(float(facing_direction), 0.0)

	var bullet: Area2D = bullet_scene.instantiate()
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = muzzle.global_position
	bullet.direction = shot_dir
	bullet.speed = bullet_speed
	bullet.damage = damage
	bullet.is_enemy_bullet = true
	bullet.shooter = self

	if shoot_sound:
		_shoot_player.stream = shoot_sound
		_shoot_player.play()
