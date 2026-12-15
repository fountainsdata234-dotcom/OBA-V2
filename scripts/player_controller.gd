extends CharacterBody3D

@export var walk_speed := 5.2
@export var sprint_speed := 8.0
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

const ARMOR := Color(0.075, 0.12, 0.16)
const ARMOR_LIGHT := Color(0.15, 0.23, 0.28)
const TEAL := Color(0.04, 0.62, 0.72)
const ORANGE := Color(0.95, 0.32, 0.10)
const VISOR := Color(0.015, 0.10, 0.15)

func _ready() -> void:
	_add_input_actions()
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.035
	up_direction = Vector3.UP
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
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.82
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.91
	add_child(collision)

	visual = Node3D.new()
	visual.name = "TacticalSoldier"
	add_child(visual)

	# Compact torso and armored chest rig.
	_add_capsule(visual, 0.245, 0.72, Vector3(0, 1.18, 0), ARMOR_LIGHT)
	_add_box(visual, Vector3(0.43, 0.48, 0.16), Vector3(0, 1.24, -0.205), ARMOR)
	_add_box(visual, Vector3(0.34, 0.13, 0.18), Vector3(0, 1.49, -0.22), TEAL)
	_add_box(visual, Vector3(0.12, 0.26, 0.08), Vector3(0, 1.17, -0.30), ORANGE)
	_add_box(visual, Vector3(0.48, 0.12, 0.23), Vector3(0, 0.78, 0), ARMOR)

	# Neck, head, helmet and dark face shield.
	_add_cylinder(visual, 0.105, 0.16, Vector3(0, 1.60, 0), ARMOR)
	_add_sphere(visual, Vector3(0.145, 0.18, 0.14), Vector3(0, 1.78, 0), ARMOR_LIGHT)
	_add_sphere(visual, Vector3(0.17, 0.12, 0.17), Vector3(0, 1.88, 0.015), ARMOR)
	_add_box(visual, Vector3(0.22, 0.075, 0.045), Vector3(0, 1.79, -0.137), VISOR)
	_add_box(visual, Vector3(0.28, 0.055, 0.08), Vector3(0, 1.70, -0.10), TEAL)

	# Compact backpack and side equipment.
	_add_box(visual, Vector3(0.34, 0.48, 0.20), Vector3(0, 1.22, 0.20), ARMOR)
	_add_box(visual, Vector3(0.38, 0.10, 0.23), Vector3(0, 1.43, 0.20), ARMOR_LIGHT)
	_add_box(visual, Vector3(0.10, 0.28, 0.12), Vector3(-0.25, 1.16, 0), ORANGE)
	_add_box(visual, Vector3(0.10, 0.28, 0.12), Vector3(0.25, 1.16, 0), TEAL)

	# Articulated shoulder, arm and leg pivots for a basic locomotion cycle.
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
	look_yaw -= delta.x * touch_sensitivity
	look_pitch = clamp(look_pitch - delta.y * touch_sensitivity, -0.62, 0.22)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_yaw -= event.relative.x * mouse_sensitivity
		look_pitch = clamp(look_pitch - event.relative.y * mouse_sensitivity, -0.62, 0.22)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera.position.z = min(camera.position.z + 0.35, 7.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera.position.z = max(camera.position.z - 0.35, 3.0)
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
	# Apply camera rotation before calculating movement so input always follows the view.
	camera_pivot.rotation.y = look_yaw
	camera_pivot.rotation.x = look_pitch

	# Read physical keys directly for reliable WASD in the desktop editor.
	# Keep InputMap as a fallback for remapped keys and controller-style actions.
	var physical_keyboard := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)
	var mapped_keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var keyboard := physical_keyboard if physical_keyboard.length_squared() > 0.0 else mapped_keyboard
	var movement := mobile_move if mobile_move.length() > 0.05 else keyboard
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var view_basis := camera_pivot.global_transform.basis
	var forward := -view_basis.z
	var right := view_basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	var direction := right * movement.x + forward * -movement.y
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	var speed := sprint_speed if sprinting or Input.is_action_pressed("sprint") else walk_speed
	if direction.length_squared() > 0.0025:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		# Decelerate smoothly instead of leaving residual sliding velocity.
		velocity.x = move_toward(velocity.x, 0.0, walk_speed * 9.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed * 9.0 * delta)

	if (Input.is_action_just_pressed("jump") or jump_requested) and is_on_floor():
		velocity.y = jump_velocity
	jump_requested = false
	move_and_slide()

	if direction.length_squared() > 0.0025:
		var target_angle := atan2(-direction.x, -direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_angle, delta * 11.0)
		walk_cycle += delta * (12.0 if speed > walk_speed else 8.0)
	else:
		walk_cycle = lerp(walk_cycle, 0.0, delta * 8.0)

	var swing := sin(walk_cycle) * 0.48 if direction.length_squared() > 0.0025 else 0.0
	left_arm_pivot.rotation.x = swing
	right_arm_pivot.rotation.x = -swing
	left_leg_pivot.rotation.x = -swing
	right_leg_pivot.rotation.x = swing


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
