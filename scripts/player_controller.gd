extends CharacterBody3D

@export var walk_speed := 5.0
@export var sprint_speed := 8.0
@export var jump_velocity := 5.2
@export var mouse_sensitivity := 0.003
@export var touch_sensitivity := 0.005

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var look_yaw := 0.0
var look_pitch := -0.12
var mobile_move := Vector2.ZERO
var sprinting := false
var jump_requested := false
var camera_pivot: Node3D
var camera: Camera3D
var visual: Node3D

func _ready() -> void:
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
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)
	visual = Node3D.new()
	visual.name = "SoldierPlaceholder"
	add_child(visual)
	var armor := StandardMaterial3D.new()
	armor.albedo_color = Color(0.12, 0.31, 0.42)
	armor.metallic = 0.65
	armor.roughness = 0.38
	var helmet := StandardMaterial3D.new()
	helmet.albedo_color = Color(0.72, 0.78, 0.82)
	helmet.metallic = 0.75
	_add_capsule(visual, 0.34, 1.45, Vector3(0, 1.0, 0), armor)
	_add_sphere(visual, 0.23, Vector3(0, 1.88, 0), helmet)
	_add_box(visual, Vector3(0.2, 0.7, 0.22), Vector3(-0.43, 1.08, 0), armor)
	_add_box(visual, Vector3(0.2, 0.7, 0.22), Vector3(0.43, 1.08, 0), armor)
	_add_box(visual, Vector3(0.24, 0.7, 0.28), Vector3(-0.17, 0.35, 0), helmet)
	_add_box(visual, Vector3(0.24, 0.7, 0.28), Vector3(0.17, 0.35, 0), helmet)

func _add_capsule(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	parent.add_child(node)

func _add_sphere(parent: Node3D, radius: float, pos: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	parent.add_child(node)

func _add_box(parent: Node3D, box_size: Vector3, pos: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	parent.add_child(node)

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position.y = 1.55
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0.45, 5.2)
	camera.current = true
	camera_pivot.add_child(camera)

func set_mobile_move(value: Vector2) -> void:
	mobile_move = value.limit_length(1.0)

func set_sprinting(value: bool) -> void:
	sprinting = value

func request_jump() -> void:
	jump_requested = true

func add_look_delta(delta: Vector2) -> void:
	look_yaw -= delta.x * touch_sensitivity
	look_pitch = clamp(look_pitch - delta.y * touch_sensitivity, -0.75, 0.25)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_yaw -= event.relative.x * mouse_sensitivity
		look_pitch = clamp(look_pitch - event.relative.y * mouse_sensitivity, -0.75, 0.25)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	var keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var movement := mobile_move if mobile_move.length() > 0.05 else keyboard
	var direction := (global_transform.basis.x * movement.x - global_transform.basis.z * movement.y).normalized()
	var speed := sprint_speed if sprinting or Input.is_action_pressed("sprint") else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if (Input.is_action_just_pressed("jump") or jump_requested) and is_on_floor():
		velocity.y = jump_velocity
	jump_requested = false
	move_and_slide()
	if direction.length() > 0.1:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-direction.x, -direction.z), delta * 10.0)
	camera_pivot.rotation.y = look_yaw
	camera_pivot.rotation.x = look_pitch
