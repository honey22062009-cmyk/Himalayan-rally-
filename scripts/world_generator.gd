extends Node3D
class_name RallyWorld

const ROAD_WIDTH := 9.2
const TRACK_LENGTH := 3000.0
const SEGMENTS := 240
var road_material: StandardMaterial3D
var shoulder_material: StandardMaterial3D
var ground_material: StandardMaterial3D
var line_material: StandardMaterial3D

func _ready() -> void:
	_make_materials()
	_make_environment()
	_make_ground()
	_make_road()
	_make_markings()
	_make_forest()
	_make_mountains()
	_make_guardrails()

func center_at(t: float) -> Vector3:
	var u := clampf(t,0.0,1.0)
	var x := sin(u*5.15)*25.0 + sin(u*13.4)*5.8 + sin(u*23.0)*1.8
	var y := 0.4 + u*25.0 + sin(u*8.0)*2.0
	return Vector3(x,y,-u*TRACK_LENGTH)

func pose_at(t: float) -> Transform3D:
	var p := center_at(t)
	var forward := (center_at(minf(t+0.002,1.0))-center_at(maxf(t-0.002,0.0))).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward).normalized()
	return Transform3D(Basis(right,up,-forward).orthonormalized(),p)

func progress_for_z(z: float) -> float:
	return clampf(-z/TRACK_LENGTH,0.0,1.0)

func _make_mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _make_materials() -> void:
	road_material = _make_mat(Color(0.12,0.13,0.13),0.05,0.94)
	shoulder_material = _make_mat(Color(0.32,0.30,0.24),0.0,1.0)
	ground_material = _make_mat(Color(0.67,0.72,0.62),0.0,1.0)
	line_material = _make_mat(Color(0.9,0.87,0.75),0.0,0.6)
	var asphalt := load("res://assets/textures/asphalt.png") as Texture2D
	var gravel := load("res://assets/textures/gravel.png") as Texture2D
	var forest := load("res://assets/textures/forest_ground.png") as Texture2D
	if asphalt:
		road_material.albedo_texture = asphalt
	if gravel:
		shoulder_material.albedo_texture = gravel
	if forest:
		ground_material.albedo_texture = forest
	road_material.uv1_scale = Vector3(2.2,1.0,2.2)
	shoulder_material.uv1_scale = Vector3(2.0,1.0,2.0)
	ground_material.uv1_scale = Vector3(32.0,32.0,1.0)

func _make_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10,0.23,0.36)
	sky_mat.sky_horizon_color = Color(0.63,0.72,0.74)
	sky_mat.ground_bottom_color = Color(0.075,0.105,0.085)
	sky_mat.ground_horizon_color = Color(0.34,0.42,0.39)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.52,0.64,0.65)
	env.fog_density = 0.0018
	env.glow_enabled = true
	env.glow_intensity = 0.2
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-28,0)
	sun.light_color = Color(1.0,0.9,0.76)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)

func _make_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1500,1600)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.position = Vector3(0,-5.5,-TRACK_LENGTH*0.47)
	ground.material_override = ground_material
	add_child(ground)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1500,1,1600)
	collision.shape = shape
	body.position = ground.position
	body.add_child(collision)
	add_child(body)

func _make_strip(width: float, height: float, material: Material) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(SEGMENTS+1):
		var t := float(i)/float(SEGMENTS)
		var p := center_at(t)
		var forward := (center_at(minf(t+0.001,1.0))-center_at(maxf(t-0.001,0.0))).normalized()
		var right := forward.cross(Vector3.UP).normalized()
		vertices.append(p-right*width*0.5+Vector3.UP*height)
		vertices.append(p+right*width*0.5+Vector3.UP*height)
		var normal := right.cross(forward).normalized()
		normals.append(normal)
		normals.append(normal)
		uvs.append(Vector2(0,t*18))
		uvs.append(Vector2(1,t*18))
		if i < SEGMENTS:
			var a := i*2
			indices.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance

func _make_road() -> void:
	add_child(_make_strip(ROAD_WIDTH+4.0,0.02,shoulder_material))
	var road := _make_strip(ROAD_WIDTH,0.085,road_material)
	add_child(road)
	var road_body := StaticBody3D.new()
	var road_collision := CollisionShape3D.new()
	road_collision.shape = road.mesh.create_trimesh_shape()
	road_body.add_child(road_collision)
	add_child(road_body)
	for side in [-1.0,1.0]:
		for i in range(0,SEGMENTS,2):
			var t := float(i)/float(SEGMENTS)
			var p := center_at(t)
			var tangent := (center_at(minf(t+0.002,1.0))-center_at(t)).normalized()
			var right := tangent.cross(Vector3.UP).normalized()
			var edge := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.13,0.035,1.9)
			edge.mesh = box
			edge.position = p+right*side*(ROAD_WIDTH*0.5-0.22)+Vector3.UP*0.12
			edge.rotation.y = atan2(-tangent.x,-tangent.z)
			edge.material_override = line_material
			add_child(edge)

func _make_markings() -> void:
	for i in range(48):
		var t := (float(i)+0.4)/50.0
		var p := center_at(t)+Vector3.UP*0.13
		var tangent := (center_at(t+0.008)-center_at(t-0.002)).normalized()
		var dash := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.13,0.025,3.4)
		dash.mesh = box
		dash.position = p
		dash.rotation.y = atan2(-tangent.x,-tangent.z)
		dash.material_override = line_material
		add_child(dash)

func _make_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90817
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.23
	trunk.height = 3.2
	trunk.radial_segments = 6
	var cone := ConeMesh.new()
	cone.bottom_radius = 1.65
	cone.height = 3.8
	cone.radial_segments = 7
	var trunk_mm := _new_multimesh(trunk,360)
	var leaves_low := _new_multimesh(cone,360)
	var leaves_mid := _new_multimesh(cone,360)
	var leaves_high := _new_multimesh(cone,360)
	for i in range(360):
		var t := rng.randf_range(0.015,0.985)
		var p := center_at(t)
		var forward := (center_at(minf(t+0.002,1.0))-center_at(maxf(t-0.002,0.0))).normalized()
		var right := forward.cross(Vector3.UP).normalized()
		var side := -1.0 if i%2==0 else 1.0
		var distance := rng.randf_range(14.0,105.0)
		var pos := p+right*side*distance+Vector3(rng.randf_range(-5,5),-1,rng.randf_range(-8,8))
		var h := rng.randf_range(8.0,17.0)
		trunk_mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(1,h/3.2,1)),pos+Vector3.UP*h*0.5))
		var base := pos+Vector3.UP*h*0.43
		leaves_low.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(h/13.0,h/14.0,h/13.0)),base+Vector3.UP*h*0.13))
		leaves_mid.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(h/17.0,h/16.0,h/17.0)),base+Vector3.UP*h*0.33))
		leaves_high.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(h/24.0,h/19.0,h/24.0)),base+Vector3.UP*h*0.52))
	_add_multimesh(trunk_mm,_make_mat(Color(0.20,0.12,0.075),0,1))
	_add_multimesh(leaves_low,_make_mat(Color(0.045,0.19,0.105),0,1))
	_add_multimesh(leaves_mid,_make_mat(Color(0.055,0.235,0.13),0,1))
	_add_multimesh(leaves_high,_make_mat(Color(0.085,0.28,0.15),0,1))

func _new_multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	return mm

func _add_multimesh(mm: MultiMesh, material: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	add_child(node)

func _make_mountains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7123
	for i in range(54):
		var node := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radial_segments = 12
		sphere.rings = 8
		node.mesh = sphere
		var side := -1.0 if i%2==0 else 1.0
		node.position = Vector3(side*rng.randf_range(105,270),rng.randf_range(25,88),-rng.randf_range(0,TRACK_LENGTH))
		node.scale = Vector3(rng.randf_range(14,46),rng.randf_range(35,100),rng.randf_range(18,52))
		node.material_override = _make_mat(Color(rng.randf_range(0.21,0.34),rng.randf_range(0.29,0.42),rng.randf_range(0.33,0.46)),0,1)
		add_child(node)

func _make_guardrails() -> void:
	var metal := _make_mat(Color(0.58,0.62,0.63),0.72,0.38)
	for i in range(0,176,2):
		var t := float(i)/220.0
		if i%14 < 4:
			continue
		var p := center_at(t)
		var forward := (center_at(t+0.003)-center_at(t)).normalized()
		var right := forward.cross(Vector3.UP).normalized()
		var side := 1.0 if i%4==0 else -1.0
		var pos := p+right*side*(ROAD_WIDTH*0.5+2.0)
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.055
		post_mesh.bottom_radius = 0.07
		post_mesh.height = 1.1
		post_mesh.radial_segments = 6
		post.mesh = post_mesh
		post.position = pos+Vector3.UP*0.55
		post.material_override = metal
		add_child(post)
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.12,0.16,3.4)
		rail.mesh = rail_mesh
		rail.position = pos+Vector3.UP*0.88
		rail.rotation.y = atan2(-forward.x,-forward.z)
		rail.material_override = metal
		add_child(rail)
