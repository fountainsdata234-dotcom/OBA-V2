extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player_controller.gd")
const HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")

const WORLD_SIZE := 420.0
const TERRAIN_CELLS := 72
const TERRAIN_MATERIAL := Color(0.19, 0.25, 0.20)
const ROAD_MATERIAL := Color(0.12, 0.15, 0.17)
const DARK_METAL := Color(0.055, 0.085, 0.12)
const METAL := Color(0.16, 0.23, 0.27)
const CYAN := Color(0.04, 0.68, 0.78)
const WARM_LIGHT := Color(1.0, 0.43, 0.16)

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 240517
	_setup_environment()
	_create_open_terrain()
	_create_road_network()
	_create_landmarks()
	_create_explorable_building(Vector3(30.0, 0.0, -30.0))
	_scatter_world_details()
	_spawn_player()
	_spawn_hud()
	print("OBA V2 — open-world frontier loaded.")

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.025, 0.075, 0.15)
	sky_material.sky_horizon_color = Color(0.48, 0.59, 0.66)
	sky_material.ground_bottom_color = Color(0.12, 0.16, 0.15)
	sky_material.ground_horizon_color = Color(0.35, 0.43, 0.40)
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.80)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.25
	sun.shadow_enabled = false
	add_child(sun)

func _terrain_height(x: float, z: float) -> float:
	var broad := sin(x * 0.018) * 2.8 + cos(z * 0.021) * 2.3
	var detail := sin((x + z) * 0.047) * 0.65 + cos((x - z) * 0.039) * 0.55
	# Wide, low ridges are part of the terrain heightfield, not floating props.
	var hill_a := 9.0 * exp(-((x - 128.0) * (x - 128.0) + (z - 62.0) * (z - 62.0)) / 1900.0)
	var hill_b := 7.0 * exp(-((x + 118.0) * (x + 118.0) + (z + 34.0) * (z + 34.0)) / 1500.0)
	var hill_c := 11.0 * exp(-((x - 42.0) * (x - 42.0) + (z + 158.0) * (z + 158.0)) / 2300.0)
	var distance_from_spawn := Vector2(x, z).length()
	var flatten: float = clampf(distance_from_spawn / 34.0, 0.0, 1.0)
	return (broad + detail + hill_a + hill_b + hill_c) * flatten

func _create_open_terrain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := WORLD_SIZE * 0.5
	var step := WORLD_SIZE / float(TERRAIN_CELLS)

	for z_index in range(TERRAIN_CELLS):
		for x_index in range(TERRAIN_CELLS):
			var x0 := -half + float(x_index) * step
			var x1 := x0 + step
			var z0 := -half + float(z_index) * step
			var z1 := z0 + step
			var a := Vector3(x0, _terrain_height(x0, z0), z0)
			var b := Vector3(x0, _terrain_height(x0, z1), z1)
			var c := Vector3(x1, _terrain_height(x1, z0), z0)
			var d := Vector3(x1, _terrain_height(x1, z1), z1)
			surface.add_vertex(a)
			surface.add_vertex(b)
			surface.add_vertex(c)
			surface.add_vertex(c)
			surface.add_vertex(b)
			surface.add_vertex(d)

	surface.generate_normals()
	var terrain_mesh := surface.commit()
	var terrain := MeshInstance3D.new()
	terrain.name = "OpenWorldTerrain"
	terrain.mesh = terrain_mesh
	var terrain_material := StandardMaterial3D.new()
	terrain_material.albedo_color = TERRAIN_MATERIAL
	terrain_material.roughness = 1.0
	terrain_material.vertex_color_use_as_albedo = false
	terrain.material_override = terrain_material
	add_child(terrain)

	# Use a heightmap collider for the walkable landscape. A concave trimesh
	# made from thousands of independent triangles was the regression from the
	# earlier working arena floor: it could leave CharacterBody movement trapped
	# against triangle seams on some physics configurations.
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	var heightmap := HeightMapShape3D.new()
	heightmap.map_width = TERRAIN_CELLS + 1
	heightmap.map_depth = TERRAIN_CELLS + 1
	var height_samples := PackedFloat32Array()
	height_samples.resize((TERRAIN_CELLS + 1) * (TERRAIN_CELLS + 1))
	for z_index in range(TERRAIN_CELLS + 1):
		for x_index in range(TERRAIN_CELLS + 1):
			var sample_x := -half + float(x_index) * step
			var sample_z := -half + float(z_index) * step
			height_samples[z_index * (TERRAIN_CELLS + 1) + x_index] = _terrain_height(sample_x, sample_z)
	heightmap.map_data = height_samples
	var terrain_collision := CollisionShape3D.new()
	terrain_collision.shape = heightmap
	terrain_body.scale = Vector3(step, 1.0, step)
	terrain_body.add_child(terrain_collision)
	add_child(terrain_body)


func _create_road_network() -> void:
	_add_road(Vector3(0, 0, -65), Vector3(15, 0.12, 310))
	_add_road(Vector3(-72, 0, -18), Vector3(150, 0.12, 12))
	_add_road(Vector3(72, 0, 68), Vector3(130, 0.12, 10))
	_add_road(Vector3(0, 0, 75), Vector3(11, 0.12, 110))

func _add_road(center: Vector3, dimensions: Vector3) -> void:
	var road := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	road.mesh = mesh
	road.position = center + Vector3(0, 0.04, 0)
	road.material_override = _material(ROAD_MATERIAL, 0.92, 0.05)
	add_child(road)

	# Broken shoulder markings keep the road readable without a boxed-in arena feel.
	if dimensions.x < dimensions.z:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(center.x + side * dimensions.x * 0.5, 0.11, center.z), Vector3(0.12, 0.025, dimensions.z), CYAN, false)
	else:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(center.x, 0.11, center.z + side * dimensions.z * 0.5), Vector3(dimensions.x, 0.025, 0.12), CYAN, false)

func _create_landmarks() -> void:
	_create_outpost(Vector3(-48, 0, -72))
	_create_outpost(Vector3(58, 0, 54))
	_create_pyramid(Vector3(112, 0, -132), 36.0, 32.0)
	_create_city_silhouette(Vector3(-145, 0, -142))


func _create_explorable_building(origin: Vector3) -> void:
	# First fully walkable structure: a compact frontier command post.
	var ground_y := _terrain_height(origin.x, origin.z)
	var center := Vector3(origin.x, ground_y, origin.z)
	var width := 18.0
	var depth := 14.0
	var wall_height := 8.0
	var wall_y := ground_y + wall_height * 0.5

	# Foundation and a continuous interior floor.
	_add_box(center + Vector3(0, 0.16, 0), Vector3(width + 1.2, 0.32, depth + 1.2), DARK_METAL, true)
	_add_box(center + Vector3(0, 0.36, 0), Vector3(width, 0.24, depth), METAL, true)

	# Front wall is split around a wide, unobstructed doorway.
	_add_box(center + Vector3(-5.4, wall_y, -depth * 0.5), Vector3(7.2, wall_height, 0.5), DARK_METAL, true)
	_add_box(center + Vector3(5.4, wall_y, -depth * 0.5), Vector3(7.2, wall_height, 0.5), DARK_METAL, true)
	_add_box(center + Vector3(0, ground_y + 7.0, -depth * 0.5), Vector3(3.6, 2.0, 0.5), DARK_METAL, true)

	# Rear and side walls enclose the interior while retaining a clear entrance.
	_add_box(center + Vector3(0, wall_y, depth * 0.5), Vector3(width, wall_height, 0.5), DARK_METAL, true)
	_add_box(center + Vector3(-width * 0.5, wall_y, 0), Vector3(0.5, wall_height, depth), DARK_METAL, true)
	_add_box(center + Vector3(width * 0.5, wall_y, 0), Vector3(0.5, wall_height, depth), DARK_METAL, true)

	# Roof keeps the building visually complete; its underside is lit.
	_add_box(center + Vector3(0, wall_height + 0.25, 0), Vector3(width + 0.4, 0.5, depth + 0.4), DARK_METAL, true)

	# Reinforced doorway frame and a shallow approach step.
	_add_box(center + Vector3(-1.95, 2.15, -depth * 0.5 - 0.12), Vector3(0.34, 4.3, 0.55), METAL, true)
	_add_box(center + Vector3(1.95, 2.15, -depth * 0.5 - 0.12), Vector3(0.34, 4.3, 0.55), METAL, true)
	_add_box(center + Vector3(0, 4.35, -depth * 0.5 - 0.12), Vector3(4.2, 0.34, 0.55), METAL, true)
	_add_box(center + Vector3(0, 0.28, -depth * 0.5 - 1.1), Vector3(4.2, 0.36, 2.2), METAL, true)

	# Glowing front windows and side-facing light strips.
	for window_x in [-6.4, 6.4]:
		_add_emissive_panel(center + Vector3(window_x, 4.9, -depth * 0.5 - 0.27), Vector3(1.8, 2.0, 0.08), Color(0.08, 0.48, 0.66), Color(0.02, 0.32, 0.58))
	for side in [-1.0, 1.0]:
		for window_z in [-3.7, 2.2]:
			_add_emissive_panel(center + Vector3(side * (width * 0.5 + 0.27), 4.8, window_z), Vector3(0.08, 1.9, 2.1), Color(0.08, 0.48, 0.66), Color(0.02, 0.32, 0.58))

	# Interior console, ceiling strips and low-cost baked-looking point lights.
	_add_box(center + Vector3(0, 1.15, 4.3), Vector3(5.4, 1.5, 1.0), METAL, true)
	_add_emissive_panel(center + Vector3(0, 2.05, 3.75), Vector3(3.8, 0.72, 0.08), CYAN, Color(0.02, 0.38, 0.58))
	for light_x in [-5.5, 5.5]:
		var ceiling_light := OmniLight3D.new()
		ceiling_light.position = center + Vector3(light_x, 6.7, 0.0)
		ceiling_light.light_color = Color(0.18, 0.68, 1.0)
		ceiling_light.light_energy = 1.1
		ceiling_light.omni_range = 13.0
		ceiling_light.shadow_enabled = false
		add_child(ceiling_light)

	_add_emissive_panel(center + Vector3(0, 7.0, -depth * 0.5 - 0.31), Vector3(5.0, 0.18, 0.08), WARM_LIGHT, Color(0.55, 0.12, 0.025))


func _add_emissive_panel(pos: Vector3, dimensions: Vector3, color: Color, glow: Color) -> void:
	var holder := _add_box(pos, dimensions, color, false)
	var panel_mesh := holder.get_child(0) as MeshInstance3D
	var panel_material := _material(color, 0.3, 0.25)
	panel_material.emission_enabled = true
	panel_material.emission = glow
	panel_mesh.material_override = panel_material

func _create_outpost(origin: Vector3) -> void:
	var base_y := _terrain_height(origin.x, origin.z)
	_add_box(Vector3(origin.x, base_y + 0.25, origin.z), Vector3(34, 0.5, 26), DARK_METAL, true)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(origin.x + side * 14.0, base_y + 4.0, origin.z - 7.0), Vector3(2.0, 8.0, 2.0), METAL, true)
		_add_box(Vector3(origin.x + side * 14.0, base_y + 8.2, origin.z - 7.0), Vector3(3.0, 0.25, 3.0), CYAN, false)
	_add_box(Vector3(origin.x, base_y + 3.0, origin.z - 9.0), Vector3(18, 6, 1.0), DARK_METAL, true)
	_add_box(Vector3(origin.x, base_y + 6.2, origin.z - 9.0), Vector3(12, 0.18, 0.2), WARM_LIGHT, false)
	_add_box(Vector3(origin.x, base_y + 1.5, origin.z + 8.0), Vector3(10, 3, 5), METAL, true)

func _create_pyramid(origin: Vector3, width: float, height: float) -> void:
	var pyramid := MeshInstance3D.new()
	var pyramid_mesh := CylinderMesh.new()
	pyramid_mesh.top_radius = 0.12
	pyramid_mesh.bottom_radius = width * 0.68
	pyramid_mesh.height = height
	pyramid_mesh.radial_segments = 4
	pyramid.mesh = pyramid_mesh
	pyramid.position = origin + Vector3(0, height * 0.5 + _terrain_height(origin.x, origin.z), 0)
	pyramid.rotation.y = deg_to_rad(45.0)
	pyramid.material_override = _material(Color(0.38, 0.34, 0.25), 0.88, 0.16)
	add_child(pyramid)
	_add_box(origin + Vector3(0, 0.25, 0), Vector3(width + 5.0, 0.5, width + 5.0), DARK_METAL, true)
	_add_box(origin + Vector3(0, 2.0, -width * 0.5), Vector3(7.0, 4.0, 0.35), CYAN, false)

func _create_city_silhouette(origin: Vector3) -> void:
	for i in range(11):
		var x_offset := float(i - 5) * 13.0
		var height := rng.randf_range(18.0, 48.0)
		var width := rng.randf_range(7.0, 11.0)
		var building := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, height, width * 0.8)
		building.mesh = mesh
		var building_x := origin.x + x_offset
		var building_z := origin.z + rng.randf_range(-9.0, 9.0)
		var ground_y := _terrain_height(building_x, building_z)
		building.position = Vector3(building_x, ground_y + height * 0.5, building_z)
		building.material_override = _material(Color(0.10, 0.17, 0.22), 0.82, 0.25)
		add_child(building)
		_add_building_windows(building.position, width, height)
		_add_box(building.position + Vector3(0, height * 0.18, -width * 0.41), Vector3(width * 0.72, 0.18, 0.12), CYAN, false)

func _add_building_windows(center: Vector3, width: float, height: float) -> void:
	var floors := int(height / 4.2)
	var columns := 2
	for floor_index in range(1, floors + 1):
		for column in range(columns):
			var x_offset := (float(column) - 0.5) * width * 0.42
			var y_offset := -height * 0.5 + float(floor_index) * 3.6
			var pane := _add_box(center + Vector3(x_offset, y_offset, -width * 0.405), Vector3(width * 0.25, 1.45, 0.10), Color(0.10, 0.72, 0.86), false)
			# Emissive window panels remain visible on low-end mobile hardware.
			var pane_mesh := pane.get_child(0) as MeshInstance3D
			var pane_material := _material(Color(0.12, 0.66, 0.82), 0.28, 0.35)
			pane_material.emission_enabled = true
			pane_material.emission = Color(0.04, 0.35, 0.55)
			pane_mesh.material_override = pane_material
	for side in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = center + Vector3(side * width * 0.36, height * 0.42, -width * 0.5)
		lamp.light_color = Color(0.10, 0.62, 1.0)
		lamp.light_energy = 0.7
		lamp.omni_range = 12.0
		lamp.shadow_enabled = false
		add_child(lamp)

func _scatter_world_details() -> void:
	for i in range(115):
		var x := rng.randf_range(-185.0, 185.0)
		var z := rng.randf_range(-185.0, 185.0)
		if Vector2(x, z).length() < 27.0:
			continue
		if abs(x) < 10.0 and abs(z + 65.0) < 18.0:
			continue
		var height := rng.randf_range(1.0, 4.2)
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 1.6
		rock.mesh = mesh
		rock.scale = Vector3(height * 1.55, height * 0.82, height * 1.25)
		# Seat the lower hemisphere into the sampled ground so rocks look embedded.
		rock.position = Vector3(x, _terrain_height(x, z) + rock.scale.y * 0.78, z)
		rock.material_override = _material(Color(0.25, 0.27, 0.24), 1.0, 0.0)
		add_child(rock)

	for i in range(34):
		var x := rng.randf_range(-175.0, 175.0)
		var z := rng.randf_range(-175.0, 175.0)
		if Vector2(x, z).length() < 35.0:
			continue
		_create_sci_fi_beacon(Vector3(x, _terrain_height(x, z), z))

func _create_sci_fi_beacon(origin: Vector3) -> void:
	var stem := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.12
	cylinder.bottom_radius = 0.2
	cylinder.height = 2.6
	stem.mesh = cylinder
	stem.position = origin + Vector3(0, 1.3, 0)
	stem.material_override = _material(DARK_METAL, 0.55, 0.5)
	add_child(stem)
	_add_box(origin + Vector3(0, 2.5, 0), Vector3(0.55, 0.16, 0.55), CYAN, false)

func _spawn_player() -> void:
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	add_child(player)
	player.position = Vector3(0, _terrain_height(0.0, 12.0) + 1.2, 12)

func _spawn_hud() -> void:
	# The touch overlay belongs only on Android. On desktop it would cover the
	# viewport and intercept mouse input used for camera capture/testing.
	if OS.get_name() != "Android":
		return
	var hud := Control.new()
	hud.name = "MobileHUD"
	hud.set_script(HUD_SCRIPT)
	get_tree().root.add_child.call_deferred(hud)

func _add_box(pos: Vector3, dimensions: Vector3, color: Color, with_collision: bool = false) -> Node3D:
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
	mesh.material_override = _material(color, 0.68, 0.18)
	holder.add_child(mesh)
	add_child(holder)
	return holder

func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
