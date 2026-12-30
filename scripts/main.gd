extends Node3D

const WORLD_SCRIPT = preload("res://scripts/world_generator.gd")
const CAR_SCRIPT = preload("res://scripts/vehicle_controller.gd")
const CAR_PATHS := [
	"res://assets/models/vehicles/himachal_4x4.glb",
	"res://assets/models/vehicles/rally_pickup.glb",
	"res://assets/models/vehicles/rally_hatch.glb"
]
const CAR_NAMES := ["HIMACHAL 4X4", "RALLY PICKUP", "RALLY HATCH"]

var world: RallyWorld
var player: RallyVehicle
var camera: Camera3D
var overlay: Control
var menu: PanelContainer
var pause_panel: PanelContainer
var hud_speed: Label
var hud_time: Label
var hud_progress: Label
var hud_status: Label
var selected_car := 0
var racing := false
var paused := false
var finished := false
var elapsed := 0.0
var best_progress := 0.0
var rivals: Array[Node3D] = []
var rival_progress := [0.018, 0.032]
var driving_buttons: Array[Button] = []

func _ready() -> void:
	world = WORLD_SCRIPT.new()
	world.name = "MountainPass"
	add_child(world)
	player = CAR_SCRIPT.new()
	player.name = "Player"
	player.configure(world, selected_car)
	player.position = world.center_at(0.008) + Vector3(0.0, 0.08, 11.0)
	add_child(player)
	_create_camera()
	_create_rivals()
	_create_ui()
	_show_menu()

func _create_camera() -> void:
	camera = Camera3D.new()
	camera.name = "RallyChaseCamera"
	camera.fov = 70.0
	camera.near = 0.12
	camera.far = 1000.0
	add_child(camera)
	camera.current = true
	_update_camera(1.0)

func _update_camera(delta: float) -> void:
	if camera == null or player == null:
		return
	var forward := -player.global_transform.basis.z
	var target := player.global_position - forward * 10.5 + Vector3.UP * 4.4
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-delta * 5.0))
	camera.look_at(player.global_position + Vector3.UP * 1.0 + forward * 5.0, Vector3.UP)

func _create_rivals() -> void:
	for i in range(2):
		var rival := Node3D.new()
		rival.name = "Rival_%d" % i
		var model_scene := load(CAR_PATHS[(selected_car + i + 1) % CAR_PATHS.size()]) as PackedScene
		if model_scene:
			rival.add_child(model_scene.instantiate())
		rival.scale = Vector3.ONE * 0.86
		add_child(rival)
		rivals.append(rival)
		_place_rival(i)

func _place_rival(i: int) -> void:
	var t := clampf(rival_progress[i], 0.0, 0.99)
	var pose := world.pose_at(t)
	rivals[i].global_transform = pose
	rivals[i].global_position += pose.basis.x * (1.75 if i == 0 else -1.75) + Vector3.UP * 0.04

func _process(delta: float) -> void:
	_update_camera(delta)
	if not racing or paused:
		return
	elapsed += delta
	for i in range(rivals.size()):
		rival_progress[i] = minf(rival_progress[i] + delta * (0.017 + float(i) * 0.0025), 0.985)
		_place_rival(i)
	var progress := world.progress_for_z(player.global_position.z)
	best_progress = maxf(best_progress, progress)
	_update_hud()
	if progress >= 0.985 and not finished:
		_finish_race()

func _create_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.name = "HUD"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var top := PanelContainer.new()
	top.position = Vector2(22, 18)
	top.custom_minimum_size = Vector2(300, 88)
	top.add_theme_stylebox_override("panel", _panel_style(Color(0.015,0.025,0.03,0.78), 14))
	root.add_child(top)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 1)
	top.add_child(top_box)
	hud_time = _label("00:00.0", 24, Color(1,1,1))
	hud_progress = _label("STAGE PROGRESS   0%", 12, Color(0.63,0.79,0.78))
	hud_status = _label("READY FOR THE PASS", 11, Color(0.96,0.62,0.28))
	top_box.add_child(hud_time)
	top_box.add_child(hud_progress)
	top_box.add_child(hud_status)

	var speed_panel := PanelContainer.new()
	speed_panel.anchor_left = 1.0
	speed_panel.anchor_right = 1.0
	speed_panel.offset_left = -160
	speed_panel.offset_right = -20
	speed_panel.offset_top = 18
	speed_panel.offset_bottom = 106
	speed_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.015,0.025,0.03,0.78), 14))
	root.add_child(speed_panel)
	var speed_box := VBoxContainer.new()
	speed_box.alignment = BoxContainer.ALIGNMENT_CENTER
	speed_panel.add_child(speed_box)
	hud_speed = _label("0", 35, Color.WHITE)
	hud_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_box.add_child(hud_speed)
	var kmh := _label("KM/H", 11, Color(0.63,0.79,0.78))
	kmh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_box.add_child(kmh)

	_make_drive_button(root, "◀", Vector2(24,-142), Vector2(88,88), "steer_left", false)
	_make_drive_button(root, "▶", Vector2(122,-142), Vector2(88,88), "steer_right", false)
	_make_drive_button(root, "ACCEL", Vector2(-124,-162), Vector2(104,104), "accelerate", true)
	_make_drive_button(root, "BRAKE", Vector2(-246,-126), Vector2(88,88), "brake", false)
	_make_drive_button(root, "DRIFT", Vector2(-350,-112), Vector2(78,78), "handbrake", false)

	var pause_button := Button.new()
	pause_button.text = "Ⅱ"
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -70
	pause_button.offset_right = -20
	pause_button.offset_top = 122
	pause_button.offset_bottom = 172
	_style_button(pause_button, false)
	root.add_child(pause_button)
	pause_button.pressed.connect(_toggle_pause)
	driving_buttons.append(pause_button)

	var reset := Button.new()
	reset.text = "RESET"
	reset.anchor_left = 1.0
	reset.anchor_right = 1.0
	reset.offset_left = -148
	reset.offset_right = -80
	reset.offset_top = 122
	reset.offset_bottom = 172
	_style_button(reset, false)
	root.add_child(reset)
	reset.pressed.connect(_recover_vehicle)
	driving_buttons.append(reset)

	_build_menu(root)
	_build_pause(root)

func _make_drive_button(parent: Control, caption: String, offset: Vector2, dimensions: Vector2, action: String, accent: bool) -> void:
	var b := Button.new()
	b.text = caption
	b.size = dimensions
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	if action in ["accelerate", "brake", "handbrake"]:
		b.anchor_left = 1.0
		b.anchor_right = 1.0
	else:
		b.anchor_left = 0.0
		b.anchor_right = 0.0
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + dimensions.x
	b.offset_bottom = offset.y + dimensions.y
	b.add_theme_font_size_override("font_size", 17)
	_style_button(b, accent)
	parent.add_child(b)
	b.button_down.connect(func(): Input.action_press(action))
	b.button_up.connect(func(): Input.action_release(action))
	driving_buttons.append(b)

func _build_menu(root: Control) -> void:
	overlay = Control.new()
	overlay.name = "MenuOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(overlay)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01,0.018,0.024,0.84)
	overlay.add_child(shade)
	menu = PanelContainer.new()
	menu.anchor_left = 0.5
	menu.anchor_right = 0.5
	menu.anchor_top = 0.5
	menu.anchor_bottom = 0.5
	menu.offset_left = -270
	menu.offset_right = 270
	menu.offset_top = -225
	menu.offset_bottom = 225
	menu.add_theme_stylebox_override("panel", _panel_style(Color(0.025,0.045,0.052,0.98), 24))
	overlay.add_child(menu)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	menu.add_child(box)
	var kicker := _label("HIMACHAL PRADESH  /  HIGH ALTITUDE SERIES", 11, Color(0.71,0.78,0.75))
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)
	var title := _label("HIMALAYAN\nRALLY", 46, Color(0.97,0.96,0.89))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var subtitle := _label("DUST. GRIP. ALTITUDE.", 14, Color(0.95,0.56,0.24))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	box.add_child(HSeparator.new())
	var vehicle_row := HBoxContainer.new()
	vehicle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(vehicle_row)
	var prev := Button.new()
	prev.text = "‹"
	prev.custom_minimum_size = Vector2(54,48)
	_style_button(prev, false)
	vehicle_row.add_child(prev)
	prev.pressed.connect(_cycle_car.bind(-1))
	var car_name := _label(CAR_NAMES[selected_car], 16, Color.WHITE)
	car_name.name = "SelectedCar"
	car_name.custom_minimum_size = Vector2(230,48)
	car_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	car_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vehicle_row.add_child(car_name)
	var next := Button.new()
	next.text = "›"
	next.custom_minimum_size = Vector2(54,48)
	_style_button(next, false)
	vehicle_row.add_child(next)
	next.pressed.connect(_cycle_car.bind(1))
	var start := Button.new()
	start.text = "START RALLY"
	start.custom_minimum_size = Vector2(300,60)
	_style_button(start, true)
	box.add_child(start)
	start.pressed.connect(_start_race)
	var note := _label("3D OFF-ROAD  •  MOUNTAIN PASS  •  SOLO + RIVALS", 10, Color(0.56,0.68,0.67))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	_set_driving_visible(false)

func _build_pause(root: Control) -> void:
	pause_panel = PanelContainer.new()
	pause_panel.anchor_left = 0.5
	pause_panel.anchor_right = 0.5
	pause_panel.anchor_top = 0.5
	pause_panel.anchor_bottom = 0.5
	pause_panel.offset_left = -180
	pause_panel.offset_right = 180
	pause_panel.offset_top = -125
	pause_panel.offset_bottom = 125
	pause_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.02,0.035,0.04,0.98), 20))
	root.add_child(pause_panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_panel.add_child(box)
	var title := _label("RACE PAUSED", 23, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume := Button.new()
	resume.text = "RESUME"
	resume.custom_minimum_size = Vector2(250,54)
	_style_button(resume, true)
	box.add_child(resume)
	resume.pressed.connect(_toggle_pause)
	var back := Button.new()
	back.text = "MAIN MENU"
	back.custom_minimum_size = Vector2(250,48)
	_style_button(back, false)
	box.add_child(back)
	back.pressed.connect(_back_to_menu)
	pause_panel.visible = false

func _set_driving_visible(value: bool) -> void:
	for b in driving_buttons:
		b.visible = value

func _show_menu() -> void:
	overlay.visible = true
	menu.visible = true
	pause_panel.visible = false
	racing = false
	paused = false
	player.set_racing(false)
	_set_driving_visible(false)

func _start_race() -> void:
	overlay.visible = false
	pause_panel.visible = false
	racing = true
	paused = false
	finished = false
	elapsed = 0.0
	best_progress = 0.0
	rival_progress = [0.018, 0.032]
	for i in range(rivals.size()):
		_place_rival(i)
	player.set_racing(true)
	hud_status.text = "STAGE 01  /  RUNNING"
	_set_driving_visible(true)

func _toggle_pause() -> void:
	if not racing:
		return
	paused = not paused
	pause_panel.visible = paused
	player.set_physics_process(not paused)
	hud_status.text = "RACE PAUSED" if paused else "STAGE 01  /  RUNNING"

func _back_to_menu() -> void:
	for action in ["accelerate", "brake", "steer_left", "steer_right", "handbrake"]:
		Input.action_release(action)
	player.global_position = world.center_at(0.008) + Vector3(0.0,0.08,11.0)
	player.rotation = Vector3.ZERO
	_show_menu()

func _recover_vehicle() -> void:
	var t := clampf(world.progress_for_z(player.global_position.z), 0.02, 0.97)
	player.global_transform = world.pose_at(t)
	player.global_position += Vector3.UP * 0.12
	player.speed = 0.0
	player.velocity = Vector3.ZERO

func _cycle_car(direction: int) -> void:
	selected_car = posmod(selected_car + direction, CAR_NAMES.size())
	menu.get_node("VBoxContainer/HBoxContainer/SelectedCar").text = CAR_NAMES[selected_car]
	player.configure(world, selected_car)
	player.position = world.center_at(0.008) + Vector3(0,0.08,11)

func _update_hud() -> void:
	hud_speed.text = str(player.speed_kmh())
	hud_progress.text = "STAGE PROGRESS   %d%%" % int(best_progress * 100.0)
	hud_time.text = "%02d:%04.1f" % [int(elapsed / 60.0), fmod(elapsed, 60.0)]

func _finish_race() -> void:
	finished = true
	racing = false
	player.set_racing(false)
	hud_status.text = "STAGE COMPLETE"
	overlay.visible = true
	menu.visible = true
	_set_driving_visible(false)

func _label(value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0,0,0,0.42))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func _panel_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.75,0.85,0.82,0.22)
	style.shadow_color = Color(0,0,0,0.42)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0,6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style

func _style_button(button: Button, accent: bool) -> void:
	var normal := _panel_style(Color(0.78,0.32,0.11,0.96) if accent else Color(0.08,0.13,0.15,0.94), 13)
	var hover := _panel_style(Color(0.91,0.40,0.14,0.98) if accent else Color(0.13,0.21,0.22,0.98), 13)
	var pressed := _panel_style(Color(0.55,0.22,0.08,1.0) if accent else Color(0.045,0.075,0.085,1.0), 13)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 15)
	button.focus_mode = Control.FOCUS_NONE
