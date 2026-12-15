extends CharacterBody3D

@export var walk_speed := 13.5
@export var sprint_speed := 19.5
@export var jump_velocity := 5.2
@export var mouse_sensitivity := 0.0025
@export var touch_sensitivity := 0.004

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var look_yaw := 0.0
var look_pitch := -0.10
var mobile_move := Vector2.ZERO
var sprinting := false
var jump_requested := false
var camera_pivot: Node3D
var camera: Camera3D
var visual: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var walk_cycle := 0.0
var soldier_animation_player: AnimationPlayer
var active_soldier_animation := ""
var jump_animation_phase := ""
var jump_animation_timer := 0.0
var was_grounded := false
var fire_cooldown := 0.0

const ARMOR := Color(0.075, 0.12, 0.16)
const ARMOR_LIGHT := Color(0.15, 0.23, 0.28)
const TEAL := Color(0.04, 0.62, 0.72)
const ORANGE := Color(0.95, 0.32, 0.10)
const VISOR := Color(0.015, 0.10, 0.15)

func _ready() -> void:
	# Keep the controller capsule aligned with the reduced imported soldier.
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_max_angle = deg_to_rad(58.0)
	floor_snap_length = 0.85
	floor_stop_on_slope = true
	floor_constant_speed = true
	safe_margin = 0.015
	max_slides = 8
	collision_layer = 1
	collision_mask = 1
	_add_input_actions()
	_build_character()
	_build_camera()

func _add_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("sprint", KEY_SHIFT)

func _add_key_action(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)

func _build_character() -> void:
	# Gameplay collision remains separate from the rendered soldier model.
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.62
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.81
	add_child(collision)

	visual = Node3D.new()
	visual.name = "PlayerVisual"
	# The imported rig is intentionally scaled down to a more natural player
	# proportion; the gameplay capsule above is sized to match it.
	visual.scale = Vector3.ONE * 0.86
	# The imported rig faces +Z; the default third-person forward direction is -Z.
	visual.rotation.y = PI
	add_child(visual)

	if not _load_rigged_soldier():
		push_warning("Rigged soldier asset could not be loaded; using the temporary fallback model.")
		_build_placeholder_character()


func _load_rigged_soldier() -> bool:
	var asset_file := FileAccess.open("res://assets/characters/oba_soldier.glb.b64", FileAccess.READ)
	if asset_file == null:
		return false
	var encoded_asset := asset_file.get_as_text().strip_edges()
	asset_file.close()
	if encoded_asset.is_empty():
		return false

	var glb_bytes := Marshalls.base64_to_raw(encoded_asset)
	if glb_bytes.is_empty():
		return false

	var gltf_document := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var import_error: Error = gltf_document.append_from_buffer(glb_bytes, "", gltf_state)
	if import_error != OK:
		push_error("Could not import the OBA V2 soldier GLB. Error: %s" % error_string(import_error))
		return false

	var soldier_scene := gltf_document.generate_scene(gltf_state)
	if soldier_scene == null:
		push_error("The soldier GLB imported but did not generate a scene.")
		return false

	soldier_scene.name = "RiggedSciFiSoldier"
	visual.add_child(soldier_scene)

	var animation_nodes := soldier_scene.find_children("*", "AnimationPlayer", true, false)
	if not animation_nodes.is_empty():
		soldier_animation_player = animation_nodes[0] as AnimationPlayer
		_configure_soldier_animations()
		_play_soldier_animation("Idle")
	else:
		push_warning("The imported soldier has no AnimationPlayer node.")
	return true


func _configure_soldier_animations() -> void:
	if soldier_animation_player == null:
		return
	# Locomotion and the airborne pose must loop continuously. The imported
	# clips are short; leaving them one-shot causes the soldier to freeze mid-step.
	for clip_name in ["Idle", "Walk", "Run", "Jump_Idle", "Run_Gun", "Walk_Shoot"]:
		if soldier_animation_player.has_animation(clip_name):
			var clip := soldier_animation_player.get_animation(clip_name)
			clip.loop_mode = Animation.LOOP_LINEAR
	for clip_name in ["Jump", "Jump_Land", "HitReact", "Death"]:
		if soldier_animation_player.has_animation(clip_name):
			soldier_animation_player.get_animation(clip_name).loop_mode = Animation.LOOP_NONE


func _play_soldier_animation(requested_name: String) -> void:
	if soldier_animation_player == null:
		return
	var matched_name := ""
	for animation_name in soldier_animation_player.get_animation_list():
		if String(animation_name).to_lower() == requested_name.to_lower():
			matched_name = String(animation_name)
			break
	if matched_name.is_empty() or matched_name == active_soldier_animation:
		return
	active_soldier_animation = matched_name
	soldier_animation_player.play(matched_name, 0.16)
	soldier_animation_player.speed_scale = 1.0


func _build_placeholder_character() -> void:
	_add_capsule(visual, 0.245, 0.72, Vector3(0, 1.18, 0), ARMOR_LIGHT)
	_add_box(visual, Vector3(0.43, 0.48, 0.16), Vector3(0, 1.24, -0.205), ARMOR)
	_add_box(visual, Vector3(0.34, 0.13, 0.18), Vector3(0, 1.49, -0.22), TEAL)
	_add_box(visual, Vector3(0.12, 0.26, 0.08), Vector3(0, 1.17, -0.30), ORANGE)
	_add_box(visual, Vector3(0.48, 0.12, 0.23), Vector3(0, 0.78, 0), ARMOR)
	_add_cylinder(visual, 0.105, 0.16, Vector3(0, 1.60, 0), ARMOR)
	_add_sphere(visual, Vector3(0.145, 0.18, 0.14), Vector3(0, 1.78, 0), ARMOR_LIGHT)
	_add_sphere(visual, Vector3(0.17, 0.12, 0.17), Vector3(0, 1.88, 0.015), ARMOR)
	_add_box(visual, Vector3(0.22, 0.075, 0.045), Vector3(0, 1.79, -0.137), VISOR)
	_add_box(visual, Vector3(0.28, 0.055, 0.08), Vector3(0, 1.70, -0.10), TEAL)
	_add_box(visual, Vector3(0.34, 0.48, 0.20), Vector3(0, 1.22, 0.20), ARMOR)
	_add_box(visual, Vector3(0.38, 0.10, 0.23), Vector3(0, 1.43, 0.20), ARMOR_LIGHT)
	_add_box(visual, Vector3(0.10, 0.28, 0.12), Vector3(-0.25, 1.16, 0), ORANGE)
	_add_box(visual, Vector3(0.10, 0.28, 0.12), Vector3(0.25, 1.16, 0), TEAL)

	left_arm_pivot = _make_pivot(visual, Vector3(-0.31, 1.48, 0))
	right_arm_pivot = _make_pivot(visual, Vector3(0.31, 1.48, 0))
	_add_sphere(left_arm_pivot, Vector3(0.16, 0.16, 0.16), Vector3.ZERO, ARMOR_LIGHT)
	_add_sphere(right_arm_pivot, Vector3(0.16, 0.16, 0.16), Vector3.ZERO, ARMOR_LIGHT)
	_add_capsule(left_arm_pivot, 0.105, 0.48, Vector3(0, -0.29, 0), ARMOR_LIGHT)
	_add_capsule(right_arm_pivot, 0.105, 0.48, Vector3(0, -0.29, 0), ARMOR_LIGHT)
	_add_box(left_arm_pivot, Vector3(0.20, 0.12, 0.20), Vector3(0, -0.53, -0.015), ARMOR)
	_add_box(right_arm_pivot, Vector3(0.20, 0.12, 0.20), Vector3(0, -0.53, -0.015), ARMOR)

	left_leg_pivot = _make_pivot(visual, Vector3(-0.14, 0.77, 0))
	right_leg_pivot = _make_pivot(visual, Vector3(0.14, 0.77, 0))
	for pivot in [left_leg_pivot, right_leg_pivot]:
		_add_capsule(pivot, 0.125, 0.55, Vector3(0, -0.31, 0), ARMOR_LIGHT)
		_add_box(pivot, Vector3(0.23, 0.15, 0.34), Vector3(0, -0.62, -0.055), ARMOR)
		_add_box(pivot, Vector3(0.20, 0.09, 0.20), Vector3(0, -0.15, -0.015), TEAL)


func _make_pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	return pivot

func _add_capsule(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	node.mesh = mesh
	node.position = pos
	node.material_override = _material(color, 0.48, 0.38)
	parent.add_child(node)

func _add_sphere(parent: Node3D, dimensions: Vector3, pos: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	node.mesh = mesh
	node.scale = dimensions
	node.position = pos
	node.material_override = _material(color, 0.38, 0.42)
	parent.add_child(node)

func _add_box(parent: Node3D, dimensions: Vector3, pos: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.position = pos
	node.material_override = _material(color, 0.45, 0.42)
	parent.add_child(node)

func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	node.mesh = mesh
	node.position = pos
	node.material_override = _material(color, 0.5, 0.35)
	parent.add_child(node)

func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func set_mobile_move(value: Vector2) -> void:
	mobile_move = value.limit_length(1.0)

func set_sprinting(value: bool) -> void:
	sprinting = value

func request_jump() -> void:
	jump_requested = true

func add_look_delta(delta: Vector2) -> void:
	_apply_look_delta(delta, touch_sensitivity)

func _apply_look_delta(delta: Vector2, sensitivity: float) -> void:
	look_yaw = wrapf(look_yaw - delta.x * sensitivity, -TAU, TAU)
	look_pitch = clampf(look_pitch - delta.y * sensitivity, -0.72, 0.32)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look_delta(event.relative, mouse_sensitivity)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		request_fire()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		# Toggle mouse capture so the player can freely look around without
		# needing to hold the right mouse button continuously.
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.position.z = maxf(camera.position.z - 0.35, 3.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.position.z = minf(camera.position.z + 0.35, 7.0)
	elif event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func request_fire() -> void:
	if fire_cooldown > 0.0 or camera == null:
		return
	fire_cooldown = 0.16
	var viewport_center := get_viewport().get_visible_rect().size * 0.5
	var ray_origin := camera.project_ray_origin(viewport_center)
	var ray_direction := camera.project_ray_normal(viewport_center)
	var ray_end := ray_origin + ray_direction * 180.0
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var target := ray_end
	var impact_normal := Vector3.UP
	if not hit.is_empty():
		target = hit.position
		impact_normal = hit.normal
	var muzzle := visual.global_position + Vector3.UP * 1.38 + (-visual.global_transform.basis.z) * 0.62 + visual.global_transform.basis.x * 0.12
	_spawn_energy_bolt(muzzle, target)
	if not hit.is_empty():
		_spawn_impact_spark(target, impact_normal)


func _spawn_energy_bolt(start: Vector3, finish: Vector3) -> void:
	var bolt := MeshInstance3D.new()
	bolt.name = "PlayerEnergyBolt"
	var sphere := SphereMesh.new()
	sphere.radius = 0.075
	sphere.height = 0.15
	sphere.radial_segments = 8
	sphere.rings = 4
	bolt.mesh = sphere
	# Stretch the glowing core along its flight direction so it reads as a
	# high-energy projectile, not a tiny floating bead.
	bolt.scale = Vector3(0.78, 0.78, 5.2)
	bolt.look_at(finish, Vector3.UP)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.82, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(0.04, 0.72, 1.0)
	material.emission_energy_multiplier = 5.0
	bolt.material_override = material
	get_tree().current_scene.add_child(bolt)
	bolt.global_position = start
	var flash := MeshInstance3D.new()
	flash.name = "MuzzleFlash"
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.12
	flash_mesh.height = 0.24
	flash.mesh = flash_mesh
	flash.material_override = material.duplicate()
	get_tree().current_scene.add_child(flash)
	flash.global_position = start
	var flash_tween := get_tree().create_tween()
	flash_tween.tween_property(flash, "scale", Vector3.ZERO, 0.075)
	flash_tween.tween_callback(Callable(flash, "queue_free"))
	var travel_time := clampf(start.distance_to(finish) / 190.0, 0.035, 0.42)
	var tween := get_tree().create_tween()
	tween.tween_property(bolt, "global_position", finish, travel_time)
	tween.tween_callback(Callable(bolt, "queue_free"))


func _spawn_impact_spark(position: Vector3, normal: Vector3) -> void:
	var spark := MeshInstance3D.new()
	spark.name = "EnergyImpactSpark"
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	sphere.radial_segments = 8
	sphere.rings = 4
	spark.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.15, 0.78, 1.0, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(0.04, 0.55, 1.0)
	material.emission_energy_multiplier = 3.5
	spark.material_override = material
	get_tree().current_scene.add_child(spark)
	spark.global_position = position + normal * 0.06
	var tween := get_tree().create_tween()
	tween.tween_property(spark, "scale", Vector3(1.8, 1.8, 1.8), 0.10)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.12)
	tween.tween_callback(Callable(spark, "queue_free"))


func _physics_process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	var physical_keyboard := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)
	var mapped_keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var keyboard := physical_keyboard if physical_keyboard.length_squared() > 0.0 else mapped_keyboard
	var movement := mobile_move if mobile_move.length() > 0.05 else keyboard

	var grounded_before := is_on_floor()
	if not grounded_before:
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var camera_basis := camera_pivot.global_transform.basis
	var forward := -camera_basis.z
	var right := camera_basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	# W / joystick-up both produce a negative Y input. This maps that input
	# directly onto the camera's forward vector instead of reversing it.
	var direction := (right * movement.x + forward * -movement.y).normalized()
	var speed := sprint_speed if sprinting or Input.is_action_pressed("sprint") else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	var did_jump := (Input.is_action_just_pressed("jump") or jump_requested) and grounded_before
	if did_jump:
		velocity.y = jump_velocity
		jump_animation_phase = "takeoff"
		jump_animation_timer = 0.30
		_play_soldier_animation("Jump")
	jump_requested = false
	move_and_slide()

	var grounded_after := is_on_floor()
	if not grounded_after and jump_animation_phase == "takeoff":
		jump_animation_timer = maxf(0.0, jump_animation_timer - delta)
		if jump_animation_timer <= 0.0:
			jump_animation_phase = "airborne"
			_play_soldier_animation("Jump_Idle")
	elif not grounded_after and jump_animation_phase != "takeoff":
		jump_animation_phase = "airborne"
		_play_soldier_animation("Jump_Idle")
	elif grounded_after and not grounded_before:
		jump_animation_phase = "landing"
		jump_animation_timer = 0.44
		_play_soldier_animation("Jump_Land")
	elif grounded_after and jump_animation_phase == "landing":
		jump_animation_timer = maxf(0.0, jump_animation_timer - delta)
		if jump_animation_timer <= 0.0:
			jump_animation_phase = ""

	camera_pivot.rotation.y = look_yaw
	camera_pivot.rotation.x = look_pitch

	if direction.length() > 0.1:
		# The imported Quaternius rig faces +Z; add PI so its chest and weapon
		# point along the actual travel direction (Godot forward is -Z).
		var target_angle := atan2(-direction.x, -direction.z) + PI
		visual.rotation.y = lerp_angle(visual.rotation.y, target_angle, delta * 11.0)
		walk_cycle += delta * (12.0 if speed > walk_speed else 8.0)
	else:
		walk_cycle = lerp(walk_cycle, 0.0, delta * 8.0)

	if soldier_animation_player != null:
		if jump_animation_phase == "takeoff" or jump_animation_phase == "airborne" or jump_animation_phase == "landing":
			if jump_animation_phase == "landing":
				jump_animation_timer = maxf(0.0, jump_animation_timer - delta)
				if jump_animation_timer <= 0.0:
					jump_animation_phase = ""
		elif direction.length() > 0.1:
			if speed > walk_speed:
				_play_soldier_animation("Run")
				soldier_animation_player.speed_scale = 1.42
			else:
				_play_soldier_animation("Walk")
				soldier_animation_player.speed_scale = 1.24
		else:
			_play_soldier_animation("Idle")
			soldier_animation_player.speed_scale = 1.0
	else:
		var swing := sin(walk_cycle) * 0.48 if direction.length() > 0.1 else 0.0
		left_arm_pivot.rotation.x = swing
		right_arm_pivot.rotation.x = -swing
		left_leg_pivot.rotation.x = -swing
		right_leg_pivot.rotation.x = swing

	was_grounded = grounded_after

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	camera_pivot.position = Vector3(0, 1.48, 0)
	add_child(camera_pivot)

	camera = Camera3D.new()
	camera.name = "ThirdPersonCamera"
	camera.position = Vector3(0, 0.35, 5.4)
	camera.fov = 75.0
	camera.near = 0.08
	camera.current = true
	camera_pivot.add_child(camera)
