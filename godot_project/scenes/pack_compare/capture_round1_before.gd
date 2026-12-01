extends Node

const OUT_DIR := "C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round2_final"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	_run_capture.call_deferred()


func _snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := OUT_DIR + "/" + filename
		img.save_png(path)
		print("[BEFORE_CAPTURE] Saved ", path, " size=", img.get_size())


func _run_capture() -> void:
	var town_packed := ResourceLoader.load("res://scenes/town/town_scene.tscn") as PackedScene
	var town := town_packed.instantiate() as TownController
	get_tree().root.add_child(town)
	await get_tree().create_timer(0.6).timeout

	town.demo_camera_override = true
	town.player.input_locked = true
	var cam: Camera3D = town.follow_cam

	# 1. Town Overview (Locked Camera: pos=(0,26,40), look=(0,1,-4), FOV=50)
	cam.fov = 50.0
	cam.global_position = Vector3(0.0, 26.0, 40.0)
	cam.look_at(Vector3(0.0, 1.0, -4.0), Vector3.UP)
	await _snap("before_01_town_overview.png")

	# 2. Grass Close-up (Player standing on lawn (-7.5, 0, 17.5), relative cam (0, 2.2, 4.2), FOV=38)
	var grass_pos := Vector3(-7.5, 0.0, 17.5)
	town.player.global_position = grass_pos
	town.player.set_facing_yaw(deg_to_rad(150.0))
	cam.fov = 38.0
	cam.global_position = grass_pos + Vector3(0.0, 2.2, 4.2)
	cam.look_at(grass_pos + Vector3(0.0, 0.55, 0.0), Vector3.UP)
	await _snap("before_02_grass_closeup.png")

	# 3. Character Close-up (Player at plaza south (0, 0, 11.5), relative cam (0, 3.3, 6.2), FOV=40)
	var char_pos := Vector3(0.0, 0.0, 11.5)
	town.player.global_position = char_pos
	town.player.set_facing_yaw(PI)
	cam.fov = 40.0
	cam.global_position = char_pos + Vector3(0.0, 3.3, 6.2)
	cam.look_at(char_pos + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	await _snap("before_03_char_closeup.png")

	town.queue_free()
	await get_tree().create_timer(0.2).timeout

	# 4. Battle Scene (Locked Camera: pos=(0.0, 2.95, 9.6), look=(0, 0.85, 0), FOV=42 — all 6 units visible, ~1/4 height)
	var battle_packed := ResourceLoader.load("res://scenes/battle/battle_scene.tscn") as PackedScene
	var battle := battle_packed.instantiate() as BattleController
	get_tree().root.add_child(battle)
	await get_tree().create_timer(0.55).timeout

	var bcam: Camera3D = battle.battle_cam
	if bcam != null:
		bcam.fov = 42.0
		bcam.global_position = Vector3(0.0, 2.95, 9.6)
		bcam.look_at(Vector3(0.0, 0.85, 0.0), Vector3.UP)
	await _snap("before_04_battle.png")

	get_tree().quit(0)
