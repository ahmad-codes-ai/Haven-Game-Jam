extends CharacterBody2D

@export_group("Health & Movement")
@export var max_health: int = 3
@export var invincibility_time: float = 1.0
@export var spike_flash_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var speed: float = 300.0
@export var jump_velocity: float = -400.0
@export_file("*.tscn") var death_menu_path: String

@export_group("Weapon & Magazine")
@export var bullet_scene: PackedScene
@export var max_bullets: int = 10
@export var ammo_pickup_threshold: int = 10
@export var reload_time: float = 1.2
@export var auto_reload: bool = true
@export var shoot_delay: float = 0.2
@export var right_drop_y: float = 4.0
@export var left_shift_x: float = -6.0
@export var muzzle_aim_y_scale: float = 8.0

@export_group("Pause Menu")
@export var pause_menu_scene: PackedScene

@onready var sprite: AnimatedSprite2D = $Sprite2D
@onready var muzzle: Marker2D = $GunMuzzle
@onready var ammo_label: Label = $HUD/AmmoLabel
@onready var score_label: Label = $HUD/ScoreLabel
@onready var health_label: Label = $HUD/HealthLabel
@onready var shoot_sound: AudioStreamPlayer = get_node_or_null("ShootSound")

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int
var current_bullets: int
var shots_fired_since_pickup: int = 0
var needs_ammo_pickup: bool = false
var is_reloading: bool = false
var is_firing_delay: bool = false
var is_dead: bool = false
var is_playing_action: bool = false
var invincible_timer: float = 0.0
var facing_direction: int = 1
var muzzle_offset_x: float
var base_muzzle_y: float
var pause_menu_instance: Node = null
var reload_token: int = 0

func _ready() -> void:
	add_to_group("player")
	health = max_health
	current_bullets = max_bullets
	shots_fired_since_pickup = 0
	needs_ammo_pickup = false
	muzzle_offset_x = absf(muzzle.position.x)
	base_muzzle_y = muzzle.position.y
	update_health_ui()
	update_ammo_ui()

	if pause_menu_scene != null:
		pause_menu_instance = pause_menu_scene.instantiate()
		get_tree().current_scene.call_deferred("add_child", pause_menu_instance)

	ScoreManager.score_changed.connect(_on_score_changed)
	_on_score_changed(ScoreManager.score)

	if sprite.sprite_frames != null:
		for anim_name in ["shoot", "damage", "death"]:
			if sprite.sprite_frames.has_animation(anim_name):
				sprite.sprite_frames.set_animation_loop(anim_name, false)

	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle")

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return

	# Dead: let the body fall to the ground instead of freezing in mid-air
	if is_dead:
		if not is_on_floor():
			velocity.y += gravity * delta
		velocity.x = 0.0
		move_and_slide()
		return

	if invincible_timer > 0.0:
		invincible_timer -= delta
		var is_dim: bool = fmod(invincible_timer, 0.2) > 0.1
		var base_col: Color = spike_flash_color if is_dim else Color.WHITE
		base_col.a = 0.6 if is_dim else 1.0
		sprite.modulate = base_col
		if invincible_timer <= 0.0:
			sprite.modulate = Color.WHITE

	if not is_on_floor():
		velocity.y += gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var direction: float = Input.get_axis("left", "right")

	if direction != 0.0:
		velocity.x = direction * speed
		# While a shot is being fired, keep facing the aim side so the
		# sprite doesn't flip back and forth between aim and run direction
		if not is_firing_delay:
			facing_direction = int(signf(direction))
			sprite.flip_h = (facing_direction < 0)
			muzzle.position.x = muzzle_offset_x * facing_direction
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)

	if InputMap.has_action("reload") and Input.is_action_just_pressed("reload"):
		if not needs_ammo_pickup and not is_reloading and not is_firing_delay and current_bullets < max_bullets:
			start_reload()

	if Input.is_action_just_pressed("shoot"):
		shoot()

	move_and_slide()
	update_movement_animation(direction)

func _update_muzzle_for_aim(aim_dir: Vector2) -> void:
	var aim_side: float = signf(aim_dir.x)
	if aim_side != 0.0:
		facing_direction = int(aim_side)
		sprite.flip_h = (facing_direction < 0)
		muzzle.position.x = muzzle_offset_x * facing_direction
	muzzle.position.y = base_muzzle_y + (aim_dir.y * muzzle_aim_y_scale)

func update_movement_animation(direction: float) -> void:
	if is_dead or is_playing_action:
		return

	if direction != 0.0:
		if sprite.animation != "run":
			sprite.play("run")
	else:
		if sprite.animation != "idle":
			sprite.play("idle")

func _on_animation_finished() -> void:
	if sprite.animation == "death":
		go_to_death_menu()
	elif sprite.animation in ["shoot", "damage"]:
		is_playing_action = false

func take_damage(amount: int = 1) -> void:
	if invincible_timer > 0.0 or is_dead:
		return

	health = maxi(health - amount, 0)
	invincible_timer = invincibility_time
	update_health_ui()

	if health <= 0:
		is_dead = true
		is_playing_action = true
		is_reloading = false
		reload_token += 1 # cancel any reload in progress
		velocity.x = 0.0
		sprite.modulate = Color.WHITE
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("death"):
			sprite.play("death")
		else:
			go_to_death_menu()
	else:
		is_playing_action = true
		sprite.play("damage")

func flash_grey(duration: float = 0.25) -> void:
	if is_dead:
		return
	invincible_timer = maxf(invincible_timer, duration)

func refill_ammo() -> void:
	reload_token += 1 # cancel any reload in progress so it can't finish late
	shots_fired_since_pickup = 0
	needs_ammo_pickup = false
	is_reloading = false
	current_bullets = max_bullets
	update_ammo_ui()

func go_to_death_menu() -> void:
	if death_menu_path.is_empty():
		push_warning("Player has no death_menu_path assigned! Reloading current scene instead.")
		ScoreManager.reset_score()
		get_tree().call_deferred("reload_current_scene")
		return
	get_tree().call_deferred("change_scene_to_file", death_menu_path)

func shoot() -> void:
	if get_tree().paused or bullet_scene == null or is_reloading or is_firing_delay or is_dead:
		return

	if needs_ammo_pickup:
		update_ammo_ui()
		return

	if current_bullets <= 0:
		if shots_fired_since_pickup >= ammo_pickup_threshold:
			needs_ammo_pickup = true
			update_ammo_ui()
		elif auto_reload:
			start_reload()
		return

	is_firing_delay = true

	var aim_vec: Vector2 = get_global_mouse_position() - muzzle.global_position
	var aim_direction: Vector2 = aim_vec.normalized() if aim_vec != Vector2.ZERO else Vector2(float(facing_direction), 0.0)
	_update_muzzle_for_aim(aim_direction)

	is_playing_action = true
	sprite.frame = 0
	sprite.play("shoot")

	# Kept on purpose: the delay syncs the bullet with the shoot animation.
	# process_always = false so it pauses with the game.
	if shoot_delay > 0.0:
		await get_tree().create_timer(shoot_delay, false).timeout

	if is_dead:
		is_firing_delay = false
		return

	current_bullets -= 1
	shots_fired_since_pickup += 1
	update_ammo_ui()

	if shoot_sound != null:
		shoot_sound.play()

	aim_vec = get_global_mouse_position() - muzzle.global_position
	if aim_vec != Vector2.ZERO:
		aim_direction = aim_vec.normalized()
	_update_muzzle_for_aim(aim_direction)

	var spawn_pos: Vector2 = muzzle.global_position
	if facing_direction > 0:
		spawn_pos.y += right_drop_y
	else:
		spawn_pos.x += left_shift_x

	var bullet := bullet_scene.instantiate() as Bullet
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = spawn_pos
	bullet.direction = aim_direction
	bullet.shooter = self

	is_firing_delay = false

	if current_bullets <= 0:
		if shots_fired_since_pickup >= ammo_pickup_threshold:
			needs_ammo_pickup = true
			update_ammo_ui()
		elif auto_reload:
			start_reload()

func start_reload() -> void:
	if is_reloading or needs_ammo_pickup or is_dead:
		return
	is_reloading = true
	update_ammo_ui()
	var token: int = reload_token
	await get_tree().create_timer(reload_time, false).timeout
	# Reload was cancelled (ammo pickup or death happened meanwhile)
	if token != reload_token or is_dead:
		return
	if needs_ammo_pickup:
		is_reloading = false
		update_ammo_ui()
		return
	current_bullets = max_bullets
	is_reloading = false
	update_ammo_ui()

func update_health_ui() -> void:
	if health_label != null:
		health_label.text = "Health: %d" % health

func update_ammo_ui() -> void:
	if ammo_label == null:
		return
	if needs_ammo_pickup:
		ammo_label.text = "Ammo: 0 / %d (Pick up ammo!)" % max_bullets
	elif is_reloading:
		ammo_label.text = "Reloading..."
	else:
		ammo_label.text = "Ammo: %d / %d" % [current_bullets, max_bullets]

func _on_score_changed(new_score: int) -> void:
	if score_label != null:
		score_label.text = "Score: %d" % new_score
