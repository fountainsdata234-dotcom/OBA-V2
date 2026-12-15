extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player_controller.gd")
const HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")

const MAT_FLOOR := Color(0.055, 0.075, 0.095)
const MAT_DARK := Color(0.075, 0.11, 0.15)
const MAT_ARMOR := Color(0.12, 0.22, 0.28)
const MAT_ACCENT := Color(0.08, 0.72, 0.82)
const MAT_WARM := Color(0.95, 0.38, 0.12)

func _ready() -> void:
	_setup_environment()
	_create_arena()
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	add_child(player)
	player.position = Vector3(0, 0.12, 14)
	var hud := Control.new()
	hud.name = "MobileHUD"
	hud.set_script(HUD_SCRIPT)
	get_tree().root.add_child.call_deferred(hud)
	print("OBA V2 — expanded sci-fi training grounds ready.")

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.012, 0.025, 0.065)
	sky_mat.sky_horizon_color = Color(0.12, 0.22, 0.31)
	sky_mat.ground_bottom_color = Color(0.025, 0.035, 0.05)
	sky_mat.ground_horizon_color = Color(0.10, 0.15, 0.19)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.66, 0.78)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_color = Color(0.72, 0.83, 1.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)

func _create_arena() -> void:
	_add_static_box(Vector3(0, -0.25, 0), Vector3(120, 0.5, 120), MAT_FLOOR)
	_add_box(Vector3(0, 0.015, 0), Vector3(118, 0.025, 118), Color(0.075, 0.105, 0.13), false)

	# Long runway markings and modular floor panels.
	for i in range(-5, 6):
		var offset := float(i) * 10.0
		_add_box(Vector3(offset, 0.025, 0), Vector3(0.045, 0.018, 112), Color(0.11, 0.17, 0.20), false)
		_add_box(Vector3(0, 0.026, offset), Vector3(112, 0.018, 0.045), Color(0.11, 0.17, 0.20), false)
	for z in [-26.0, -18.0, 18.0, 26.0]:
		_add_box(Vector3(0, 0.045, z), Vector3(14, 0.035, 0.16), MAT_ACCENT, false)
		_add_box(Vector3(-7.2, 0.045, z), Vector3(0.16, 0.035, 1.2), MAT_ACCENT, false)
		_add_box(Vector3(7.2, 0.045, z), Vector3(0.16, 0.035, 1.2), MAT_ACCENT, false)

	# Central combat lanes and cover.
	_add_static_box(Vector3(-12, 1.0, -12), Vector3(8, 2, 2), MAT_DARK)
	_add_static_box(Vector3(12, 1.0, -12), Vector3(8, 2, 2), MAT_DARK)
	_add_static_box(Vector3(-12, 0.7, 3), Vector3(5, 1.4, 2), MAT_ARMOR)
	_add_static_box(Vector3(12, 0.7, 3), Vector3(5, 1.4, 2), MAT_ARMOR)
	_add_static_box(Vector3(0, 0.65, -34), Vector3(20, 1.3, 2), MAT_DARK)
	_add_static_box(Vector3(-24, 0.9, -4), Vector3(2, 1.8, 12), MAT_DARK)
	_add_static_box(Vector3(24, 0.9, -4), Vector3(2, 1.8, 12), MAT_DARK)
	_add_static_box(Vector3(-22, 0.55, 22), Vector3(9, 1.1, 2), MAT_ARMOR)
	_add_static_box(Vector3(22, 0.55, 22), Vector3(9, 1.1, 2), MAT_ARMOR)

	# Large hangars at the far end make the space feel like a real military installation.
	_create_hangar(Vector3(-31, 0, -37), Vector3(22, 13, 18))
	_create_hangar(Vector3(31, 0, -37), Vector3(22, 13, 18))

	# Perimeter walls, watch towers and illuminated beacons.
	_add_static_box(Vector3(0, 2.0, -57), Vector3(120, 4, 1.5), MAT_DARK)
	_add_static_box(Vector3(0, 2.0, 57), Vector3(120, 4, 1.5), MAT_DARK)
	_add_static_box(Vector3(-57, 2.0, 0), Vector3(1.5, 4, 120), MAT_DARK)
	_add_static_box(Vector3(57, 2.0, 0), Vector3(1.5, 4, 120), MAT_DARK)
	for x in [-48.0, 48.0]:
		for z in [-48.0, 48.0]:
			_create_watch_tower(Vector3(x, 0, z))
	for x in [-42.0, -14.0, 14.0, 42.0]:
		_add_box(Vector3(x, 5.0, -55.8), Vector3(0.35, 0.35, 0.2), MAT_ACCENT, false)

func _create_hangar(origin: Vector3, dimensions: Vector3) -> void:
	_add_static_box(origin + Vector3(0, dimensions.y * 0.5, 0), dimensions, MAT_DARK)
	_add_box(origin + Vector3(0, 2.0, -dimensions.z * 0.505), Vector3(dimensions.x * 0.72, 4.0, 0.18), Color(0.035, 0.06, 0.085), false)
	_add_box(origin + Vector3(0, 4.2, -dimensions.z * 0.51), Vector3(dimensions.x * 0.76, 0.16, 0.2), MAT_ACCENT, false)
	for side in [-1.0, 1.0]:
		_add_box(origin + Vector3(side * dimensions.x * 0.43, dimensions.y * 0.5, -dimensions.z * 0.53), Vector3(0.35, dimensions.y, 0.3), MAT_ARMOR, false)
		_add_box(origin + Vector3(side * dimensions.x * 0.43, 1.0, -dimensions.z * 0.54), Vector3(0.18, 1.2, 0.22), MAT_WARM, false)

func _create_watch_tower(origin: Vector3) -> void:
	_add_static_box(origin + Vector3(0, 3.5, 0), Vector3(2.2, 7, 2.2), MAT_ARMOR)
	_add_static_box(origin + Vector3(0, 7.4, 0), Vector3(4.2, 1.0, 4.2), MAT_DARK)
	_add_box(origin + Vector3(0, 8.1, -1.9), Vector3(2.2, 0.18, 0.15), MAT_ACCENT, false)
	_add_box(origin + Vector3(0, 8.1, 1.9), Vector3(2.2, 0.18, 0.15), MAT_ACCENT, false)

func _add_static_box(pos: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh.mesh = box
	var material := _material(color, 0.72, 0.12)
	mesh.material_override = material
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _add_box(pos: Vector3, dimensions: Vector3, color: Color, with_collision: bool = false) -> void:
	var holder: Node3D
	if with_collision:
		var body := StaticBody3D.new()
		holder = body
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collision.shape = shape
		body.add_child(collision)
	else:
		holder = Node3D.new()
	holder.position = pos
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh.mesh = box
	mesh.material_override = _material(color, 0.65, 0.18)
	holder.add_child(mesh)
	add_child(holder)

func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
