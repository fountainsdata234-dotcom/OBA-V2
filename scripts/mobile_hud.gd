extends Control

var player: CharacterBody3D
var joystick_touch := -1
var look_touch := -1
var sprint_touch := -1
var joystick_value := Vector2.ZERO
var jump_button := Rect2()
var fire_button := Rect2()
var sprint_button := Rect2()
var joystick_radius := 68.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
	queue_redraw()

func _process(_delta: float) -> void:
	if player:
		player.set_mobile_move(joystick_value)

func _draw() -> void:
	var center := Vector2(joystick_radius + 40, size.y - joystick_radius - 42)
	draw_circle(center, joystick_radius, Color(0.65, 0.78, 0.9, 0.17))
	draw_circle(center, 24, Color(0.8, 0.9, 1.0, 0.45))
	draw_circle(center + joystick_value * 42.0, 25, Color(0.45, 0.75, 0.95, 0.75))

	jump_button = Rect2(size.x - 112, size.y - 138, 82, 82)
	fire_button = Rect2(size.x - 122, size.y - 250, 88, 82)
	sprint_button = Rect2(size.x - 218, size.y - 105, 78, 58)
	draw_circle(jump_button.get_center(), 40, Color(0.2, 0.65, 0.9, 0.72))
	draw_circle(fire_button.get_center(), 42, Color(0.02, 0.72, 0.88, 0.82))
	draw_string(ThemeDB.fallback_font, fire_button.get_center() + Vector2(-20, 6), "FIRE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	draw_string(ThemeDB.fallback_font, jump_button.get_center() + Vector2(-20, 6), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	draw_rect(sprint_button, Color(0.2, 0.35, 0.48, 0.8), true)
	draw_string(ThemeDB.fallback_font, sprint_button.position + Vector2(12, 36), "RUN", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(24, 34), "OBA V2  •  TRAINING", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.8, 0.91, 1.0, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(size.x - 224, 34), "DRAG RIGHT SIDE TO LOOK", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.72, 0.88, 1.0, 0.68))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if fire_button.has_point(event.position) and player:
				player.request_fire()
			elif jump_button.has_point(event.position) and player:
				player.request_jump()
			elif sprint_button.has_point(event.position) and player:
				sprint_touch = event.index
				player.set_sprinting(true)
			elif event.position.x < size.x * 0.45 and joystick_touch == -1:
				joystick_touch = event.index
				_update_joystick(event.position)
			elif event.position.x > size.x * 0.45 and look_touch == -1:
				look_touch = event.index
		else:
			if event.index == joystick_touch:
				joystick_touch = -1
				joystick_value = Vector2.ZERO
			if event.index == look_touch:
				look_touch = -1
			if event.index == sprint_touch:
				sprint_touch = -1
				if player:
					player.set_sprinting(false)
			queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == joystick_touch:
			_update_joystick(event.position)
		elif event.index == look_touch and player:
			player.add_look_delta(event.relative)
	elif event is InputEventMouseButton and event.pressed and player:
		if fire_button.has_point(event.position):
			player.request_fire()
		elif jump_button.has_point(event.position):
			player.request_jump()
		elif sprint_button.has_point(event.position):
			player.set_sprinting(true)
	elif event is InputEventMouseButton and not event.pressed and player:
		player.set_sprinting(false)

func _update_joystick(position: Vector2) -> void:
	var center := Vector2(joystick_radius + 40, size.y - joystick_radius - 42)
	joystick_value = ((position - center) / 55.0).limit_length(1.0)
	queue_redraw()
