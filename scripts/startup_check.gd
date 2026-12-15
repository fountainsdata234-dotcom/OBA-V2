extends Node3D

func _ready() -> void:
	print("OBA V2 startup scene loaded.")
	print("Godot version: ", Engine.get_version_info().string)
	print("Renderer: ", RenderingServer.get_current_rendering_method())
