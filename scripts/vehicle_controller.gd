extends CharacterBody3D
class_name RallyVehicle

const MODEL_PATHS := [
	"res://assets/models/vehicles/himachal_4x4.glb",
	"res://assets/models/vehicles/rally_pickup.glb",
	"res://assets/models/vehicles/rally_hatch.glb"
]

@export var max_speed := 58.0
@export var acceleration := 23.0
@export var braking := 36.0
var world: RallyWorld
var vehicle_index := 0
var speed := 0.0
var steering := 0.0
var is_racing := false
var visual_root: Node3D

func configure(track: RallyWorld, selected: int = 0) -> void:
	world = track
	vehicle_index = clampi(selected, 0, MODEL_PATHS.size() - 1)
	_build_model()

func _ready() -> void:
	floor_snap_length = 0.38
	floor_max_angle = deg_to_rad(58.0)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.72,0.88,3.72)
	collider.shape = shape
	collider.position.y = 0.48
	add_child(collider)

func _build_model() -> void:
	if visual_root:
		visual_root.queue_free()
	visual_root = Node3D.new()
	visual_root.name = "VehicleModel"
	add_child(visual_root)
	var packed := load(MODEL_PATHS[vehicle_index]) as PackedScene
	if packed:
		visual_root.add_child(packed.instantiate())
	else:
		var fallback := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.9,1.35,3.9)
		fallback.mesh = mesh
		visual_root.add_child(fallback)

func set_racing(value: bool) -> void:
	is_racing = value
	if not value:
		speed = 0.0
		velocity = Vector3.ZERO
		set_physics_process(true)

func _physics_process(delta: float) -> void:
	if not is_racing:
		velocity.x = move_toward(velocity.x,0.0,delta*8.0)
		velocity.z = move_toward(velocity.z,0.0,delta*8.0)
		move_and_slide()
		return
	var throttle := Input.get_action_strength("accelerate")
	var brake := Input.get_action_strength("brake")
	steering = Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
	var t := world.progress_for_z(global_position.z)
	var road_center := world.center_at(t)
	var on_road := absf(global_position.x - road_center.x) <= RallyWorld.ROAD_WIDTH * 0.5 + 1.0
	var grip_scale := 1.0 if on_road else 0.52
	if throttle > 0.01:
		speed = move_toward(speed,max_speed*grip_scale,acceleration*grip_scale*throttle*delta)
	elif brake > 0.01:
		if speed > 1.0:
			speed = move_toward(speed,0.0,braking*brake*delta)
		else:
			speed = move_toward(speed,-9.0,acceleration*0.42*brake*delta)
	else:
		speed = move_toward(speed,0.0,delta*(1.8 if on_road else 5.5))
	var handbrake := Input.is_action_pressed("handbrake")
	if handbrake:
		speed = move_toward(speed,0.0,braking*0.48*delta)
	var steering_factor := clampf(absf(speed)/24.0,0.2,1.4)
	var yaw_rate := steering * steering_factor * (1.0 if handbrake else 0.72)
	rotate_y(-yaw_rate*delta)
	var forward := -global_transform.basis.z.normalized()
	var target := forward*speed
	var lateral_grip := (3.0 if on_road else 1.35) * (0.42 if handbrake else 1.0)
	velocity.x = move_toward(velocity.x,target.x,lateral_grip*delta*maxf(absf(speed),4.0))
	velocity.z = move_toward(velocity.z,target.z,lateral_grip*delta*maxf(absf(speed),4.0))
	if is_on_floor():
		velocity.y = -0.4
	else:
		velocity.y -= 20.0*delta
	move_and_slide()
	if visual_root:
		visual_root.position.y = sin(Time.get_ticks_msec()*0.012)*minf(absf(speed)*0.0006,0.035)

func speed_kmh() -> int:
	return int(round(absf(speed)*3.6))
