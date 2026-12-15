extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player_controller.gd")
const HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")

func _ready() -> void:
	_setup_environment()
	_create_arena()
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	add_child(player)
	player.position = Vector3(0, 1.1, 5)
	var hud := Control.new()
	hud.name = "MobileHUD"
	hud.set_script(HUD_SCRIPT)
	get_tree().root.add_child.call_deferred(hud)
	print("OBA V2 Phase 2 training arena ready.")

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025, 0.07, 0.15)
	sky_mat.sky_horizon_color = Color(0.22, 0.34, 0.48)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.8)
	env.ambient_light_energy = 0.7
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _create_arena() -> void:
	var floor := StaticBody3D.new()
	floor.name = "TrainingGround"
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(48, 48)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.18, 0.23)
	mat.roughness = 0.9
	mesh.material_override = mat
	floor.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(48, 0.2, 48)
	collision.shape = shape
	collision.position.y = -0.1
	floor.add_child(collision)
	add_child(floor)
	_add_box(Vector3(0, 0.5, -8), Vector3(8, 1, 1), Color(0.12, 0.38, 0.52))
	_add_box(Vector3(-7, 0.75, -3), Vector3(2, 1.5, 2), Color(0.18, 0.28, 0.38))
	_add_box(Vector3(7, 0.75, -5), Vector3(2, 1.5, 2), Color(0.18, 0.28, 0.38))
	_add_box(Vector3(-4, 0.4, 5), Vector3(2, 0.8, 2), Color(0.65, 0.34, 0.12))
	_add_box(Vector3(4, 0.4, 1), Vector3(2, 0.8, 2), Color(0.65, 0.34, 0.12))
	_add_box(Vector3(0, 1.5, -15), Vector3(20, 3, 0.5), Color(0.08, 0.22, 0.32))

func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.25
	material.roughness = 0.65
	mesh.material_override = material
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
