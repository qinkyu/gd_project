extends Node3D
## 회색 박스 맵 보기 (G5a) — 배치(layout.json)에서 만든 마을을 둘러봄
##   Godot --path game res://scenes/debug_map.tscn [-- --look x,z,거리,각도 · --nav]
## 조작: WASD·화살표 = 이동 · 휠 = 확대 · Q/E = 돌리기 · N = 내비게이션 메쉬 보기 · 마우스 아래 장소 이름 표시

const PAN_SPEED: float = 40.0

var town: Town
var cam: Camera3D
var target: Vector3 = Vector3(78, 0, 52)
var dist: float = 140.0
var yaw: float = 0.0
var pitch: float = 55.0
var nav_view: MeshInstance3D
var info: Label


func _ready() -> void:
	town = Town.new()
	add_child(town)
	town.build(TownLayout.from_data())
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.shadow_enabled = false
	add_child(sun)
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.18, 0.2, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.7)
	env.environment = e
	add_child(env)
	cam = Camera3D.new()
	cam.far = 1000.0
	add_child(cam)
	var ui: CanvasLayer = CanvasLayer.new()
	add_child(ui)
	info = Label.new()
	info.position = Vector2(12, 8)
	info.add_theme_color_override("font_color", Color.WHITE)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.add_theme_constant_override("outline_size", 6)
	ui.add_child(info)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--look" and i + 1 < args.size():
			var v: PackedFloat64Array = args[i + 1].split_floats(",")
			if v.size() >= 3:
				target = Vector3(v[0], 0, v[1])
				dist = v[2]
			if v.size() >= 4:
				pitch = v[3]
	if "--nav" in args:
		_toggle_nav()
	_place_cam()
	if DisplayServer.get_name() == "headless":
		print("맵 보기: 장소 %d · 벽 %d · 문짝 %d" % [town.place_nodes.size(), town.wall_count, town.get_node("Doors").get_child_count()])
		get_tree().quit()


func _place_cam() -> void:
	var dir: Vector3 = Vector3(0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch))).rotated(Vector3.UP, deg_to_rad(yaw))
	cam.position = target + dir * dist
	cam.look_at(target, Vector3.UP)


func _process(delta: float) -> void:
	var move: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A):
		move.x -= 1
	if Input.is_physical_key_pressed(KEY_D):
		move.x += 1
	if Input.is_physical_key_pressed(KEY_W):
		move.y -= 1
	if Input.is_physical_key_pressed(KEY_S):
		move.y += 1
	if Input.is_physical_key_pressed(KEY_Q):
		yaw -= 60.0 * delta
	if Input.is_physical_key_pressed(KEY_E):
		yaw += 60.0 * delta
	if move != Vector2.ZERO:
		var v: Vector3 = Vector3(move.x, 0, move.y).rotated(Vector3.UP, deg_to_rad(yaw))
		target += v * PAN_SPEED * delta * (dist / 100.0)
	_place_cam()
	var mp: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(mp)
	var dir: Vector3 = cam.project_ray_normal(mp)
	var at: String = ""
	if absf(dir.y) > 0.001:
		var hit: Vector3 = from + dir * (-from.y / dir.y)
		at = town.layout.place_at_3d(hit)
		info.text = "%s  (%.1f, %.1f)   WASD 이동 · 휠 확대 · Q/E 돌리기 · N 내비 메쉬" % [
			("%s %s" % [at, town.layout.places[at]["name"]]) if at != "" else "—", hit.x, hit.z]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(5.0, dist * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(400.0, dist * 1.1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_N:
			_toggle_nav()


## 내비게이션 메쉬를 반투명 파란 판으로
func _toggle_nav() -> void:
	if nav_view != null:
		nav_view.visible = not nav_view.visible
		return
	var nm: NavigationMesh = town.nav_region.navigation_mesh
	var verts: PackedVector3Array = nm.get_vertices()
	var tris: PackedVector3Array = PackedVector3Array()
	for i: int in range(nm.get_polygon_count()):
		var poly: PackedInt32Array = nm.get_polygon(i)
		for k: int in range(1, poly.size() - 1):
			for idx: int in [poly[0], poly[k], poly[k + 1]]:
				tris.append(verts[idx] + Vector3(0, 0.05, 0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = tris
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.5, 1.0, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	nav_view = MeshInstance3D.new()
	nav_view.mesh = mesh
	nav_view.material_override = mat
	add_child(nav_view)
