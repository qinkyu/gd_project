class_name Town
extends Node3D
## 회색 박스 마을 (G5a) — TownLayout에서 켤 때 바로 만듦 (⭐1)
## 바닥 판(종류별 색) · 벽 3 m · 지붕 없음 · 문 = 구멍 + 얇은 문짝 (열린 통로 = 구멍만) · spot = 기둥 + 이름 ·
## 장소 이름 = 바닥 글자 · 차 = 제자리 상자 · 모두 1층 (⭐2) · 장소 영역 Area3D (⭐3, RM10) · 내비게이션 (⭐4)
## 노드: Town / Places / {id} / (Floor · Area · Spots · ItemSpots · DoorSpots · Name) · Walls · Doors · Nav

const WALL_H: float = 3.0
const FENCE_H: float = 1.2
const CAR_H: float = 1.8
const WALL_T: float = 0.2
const DOOR_H: float = 2.2
const DOOR_T: float = 0.08
const PILLAR_H: float = 1.2
const AREA_H: float = 3.0
const LAYER_WALL: int = 1  # 벽·잠긴 문짝 (충돌)
const LAYER_AREA: int = 2  # 장소 영역
## 내비게이션 굽기 값 — project.godot navigation/3d/default_cell_size·height와 같아야 함
const NAV_CELL: float = 0.1
const NAV_CELL_H: float = 0.1
const AGENT_RADIUS: float = 0.3  # cell_size 배수 (아니면 굽기 경고)
const AGENT_HEIGHT: float = 1.6
const AGENT_CLIMB: float = 0.3

const KIND_COLOR: Dictionary[String, Color] = {
	"outdoor": Color(0.55, 0.68, 0.45),
	"building": Color(0.78, 0.74, 0.66),
	"room": Color(0.86, 0.82, 0.72),
	"vehicle": Color(0.55, 0.62, 0.75),
}
const ROAD_COLOR: Color = Color(0.42, 0.42, 0.44)
const WALL_COLOR: Color = Color(0.82, 0.82, 0.84)
const FENCE_COLOR: Color = Color(0.55, 0.45, 0.32)
const DOOR_COLOR: Color = Color(0.5, 0.33, 0.2)
const PILLAR_COLOR: Color = Color(0.95, 0.75, 0.2)

var layout: TownLayout
## 장소 id → 장소 노드
var place_nodes: Dictionary[String, Node3D] = {}
## 장소 id → 그 장소 문짝 StaticBody3D 목록 (잠금은 장소 단위 — system 3.1)
var door_bodies: Dictionary[String, Array] = {}
var nav_region: NavigationRegion3D
var wall_count: int = 0
var _mats: Dictionary[Color, StandardMaterial3D] = {}


## 배치에서 마을을 만든다. 내비게이션 메쉬도 이때 굽는다
func build(src: TownLayout) -> void:
	layout = src
	name = "Town"
	var places_root: Node3D = _node(self, "Places")
	var walls_root: Node3D = _node(self, "Walls")
	var doors_root: Node3D = _node(self, "Doors")
	for i: int in range(layout.roads.size()):
		_floor(_node(self, "Road%d" % (i + 1)), layout.roads[i], ROAD_COLOR, -0.02)
	for pid: String in layout.place_ids:
		_build_place(places_root, pid)
	for pid: String in layout.place_ids:
		var k: String = layout.kind(pid)
		if layout.INDOOR.has(k):
			_walls_of(walls_root, pid, CAR_H if k == "vehicle" else WALL_H, WALL_COLOR)
		elif layout.fenced.has(pid):
			_walls_of(walls_root, pid, FENCE_H, FENCE_COLOR)
	for door: Dictionary in layout.doors:
		if not door["ignored"] and not door["opening"] and not door["fence"]:
			_door_leaf(doors_root, door)
	for pid: String in door_bodies:
		set_locked(pid, layout.places[pid]["lock"] in ["locked", "sealed"])
	_build_nav()


func _node(parent: Node, node_name: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n


func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = c
		_mats[c] = m
	return _mats[c]


static func to3(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## 장소 깊이 (parent를 몇 번 거쳐 야외에 닿나) — 겹친 바닥이 깜빡이지 않게 높이를 조금씩 올림
func _depth(pid: String) -> int:
	var d: int = 0
	var p: String = pid
	while d < 8:
		var par: String = str(layout.places.get(p, {}).get("parent", ""))
		if par == "" or not layout.places.has(par):
			break
		d += 1
		p = par
	return d


func _build_place(root: Node3D, pid: String) -> void:
	var info: Dictionary = layout.places[pid]
	var r: Rect2 = info["rect"]
	var node: Node3D = _node(root, pid)
	place_nodes[pid] = node
	node.set_meta("place", pid)
	_floor(node, r, KIND_COLOR.get(info["kind"], Color.GRAY), 0.005 + _depth(pid) * 0.01)
	# 장소 영역 (RM10) — 필 = 가장 작은 영역 (위치 계산은 TownLayout.place_at)
	var area: Area3D = Area3D.new()
	area.name = "Area"
	area.collision_layer = 1 << (LAYER_AREA - 1)
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("place", pid)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(r.size.x, AREA_H, r.size.y)
	shape.shape = box
	area.add_child(shape)
	area.position = to3(r.get_center(), AREA_H * 0.5)
	node.add_child(area)
	# 장소 이름 — 바닥 글자
	var label: Label3D = _label(node, "Name", "%s\n%s" % [info["name"], pid], 96)
	label.position = to3(r.get_center(), 0.06 + _depth(pid) * 0.01)
	label.rotation_degrees = Vector3(-90, 0, 0)
	label.pixel_size = clampf(minf(r.size.x, r.size.y) / 900.0, 0.002, 0.012)
	label.modulate = Color(0.15, 0.15, 0.15, 0.75)
	# spot (SP15: i_ = ItemSpots, 그 밖 = Spots) · 문 앞 spot (SP17)
	var spots_root: Node3D = _node(node, "Spots")
	var items_root: Node3D = _node(node, "ItemSpots")
	var doors_root: Node3D = _node(node, "DoorSpots")
	for s: Dictionary in layout.spots:
		if s["place"] != pid:
			continue
		var nm: String = s["name"]
		var m: Marker3D = Marker3D.new()
		m.name = nm
		m.position = to3(s["pos"])
		# spot은 장소 가운데를 바라봄 (G5 기본값)
		var to_center: Vector2 = r.get_center() - (s["pos"] as Vector2)
		if to_center.length() > 0.01:
			m.rotation.y = atan2(-to_center.x, -to_center.y)
		(items_root if nm.begins_with("i_") else spots_root).add_child(m)
		_pillar(m, nm)
	for s: Dictionary in layout.door_spots:
		if s["place"] != pid:
			continue
		var m: Marker3D = Marker3D.new()
		m.name = s["name"]
		m.position = to3(s["pos"])
		doors_root.add_child(m)


func _floor(parent: Node3D, r: Rect2, c: Color, y: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Floor"
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = r.size
	mi.mesh = pm
	mi.material_override = _mat(c)
	mi.position = to3(r.get_center(), y)
	parent.add_child(mi)


func _label(parent: Node3D, node_name: String, text: String, size: int) -> Label3D:
	var l: Label3D = Label3D.new()
	l.name = node_name
	l.text = text
	l.font_size = size
	l.outline_size = 0
	l.double_sided = true
	parent.add_child(l)
	return l


func _pillar(m: Marker3D, nm: String) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.08
	cm.height = PILLAR_H
	mi.mesh = cm
	mi.material_override = _mat(PILLAR_COLOR)
	mi.position.y = PILLAR_H * 0.5
	m.add_child(mi)
	var l: Label3D = _label(m, "Label", nm, 48)
	l.position.y = PILLAR_H + 0.25
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(0.1, 0.1, 0.1)
	l.outline_size = 8
	l.outline_modulate = Color(1, 1, 1, 0.8)


# ── 벽 ──

## 장소 사각형 네 변의 벽 — 같은 선 위에 있는 모든 문 구간을 뺌 (문은 자식 장소 면에 그려지므로 parent 쪽 벽도 함께 뚫림)
func _walls_of(root: Node3D, pid: String, h: float, c: Color) -> void:
	var r: Rect2 = layout.rect(pid)
	var edges: Array[Array] = [
		[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)],
		[Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)],
	]
	for e: Array in edges:
		for seg: Vector2 in _cut_doors(e[0], e[1]):
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var dir: Vector2 = (b - a).normalized()
			_wall_box(root, a + dir * seg.x, a + dir * seg.y, h, c, pid)


## 선분 a→b(축에 나란함)에서 문 구간을 뺀 나머지 [시작, 끝] 거리 목록
func _cut_doors(a: Vector2, b: Vector2) -> Array[Vector2]:
	var horizontal: bool = absf(a.y - b.y) < 0.001
	var length: float = a.distance_to(b)
	var cuts: Array[Vector2] = []
	for door: Dictionary in layout.doors:
		if door["ignored"]:
			continue
		var da: Vector2 = door["a"]
		var db: Vector2 = door["b"]
		var dh: bool = absf(da.y - db.y) < 0.001
		if dh != horizontal:
			continue
		if horizontal and absf(da.y - a.y) > 0.01:
			continue
		if not horizontal and absf(da.x - a.x) > 0.01:
			continue
		var t0: float = (da.x - a.x) if horizontal else (da.y - a.y)
		var t1: float = (db.x - a.x) if horizontal else (db.y - a.y)
		if t1 < t0:
			var tmp: float = t0
			t0 = t1
			t1 = tmp
		if t1 <= 0.0 or t0 >= length:
			continue
		cuts.append(Vector2(maxf(t0, 0.0), minf(t1, length)))
	cuts.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x)
	var out: Array[Vector2] = []
	var at: float = 0.0
	for c: Vector2 in cuts:
		if c.x > at + 0.05:
			out.append(Vector2(at, c.x))
		at = maxf(at, c.y)
	if length > at + 0.05:
		out.append(Vector2(at, length))
	return out


func _wall_box(root: Node3D, a: Vector2, b: Vector2, h: float, c: Color, pid: String) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Wall%d" % wall_count
	wall_count += 1
	body.collision_layer = 1 << (LAYER_WALL - 1)
	body.collision_mask = 0
	body.set_meta("place", pid)
	var length: float = a.distance_to(b)
	var size: Vector3 = Vector3(length + WALL_T, h, WALL_T) if absf(a.y - b.y) < 0.001 else Vector3(WALL_T, h, length + WALL_T)
	body.position = to3((a + b) * 0.5, h * 0.5)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	body.add_child(mi)
	root.add_child(body)


# ── 문 ──

func _door_leaf(root: Node3D, door: Dictionary) -> void:
	var a: Vector2 = door["a"]
	var b: Vector2 = door["b"]
	var horizontal: bool = absf(a.y - b.y) < 0.001
	var w: float = float(door["width"])
	var size: Vector3 = Vector3(w, DOOR_H, DOOR_T) if horizontal else Vector3(DOOR_T, DOOR_H, w)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = str(door["id"])
	body.collision_layer = 1 << (LAYER_WALL - 1)
	body.collision_mask = 0
	body.position = to3(door["mid"], DOOR_H * 0.5)
	body.set_meta("place", door["place"])
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Mesh"
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(DOOR_COLOR)
	body.add_child(mi)
	root.add_child(body)
	var pid: String = door["place"]
	if not door_bodies.has(pid):
		door_bodies[pid] = []
	door_bodies[pid].append(body)


## 장소 잠금 → 그 장소 문짝 충돌 켜기/끄기 (열린 문짝은 반투명 · 지나갈 수 있음)
func set_locked(pid: String, locked: bool) -> void:
	for body: Variant in door_bodies.get(pid, []):
		var sb: StaticBody3D = body
		(sb.get_node("Shape") as CollisionShape3D).disabled = not locked
		var mi: MeshInstance3D = sb.get_node("Mesh")
		mi.transparency = 0.0 if locked else 0.7


func is_locked(pid: String) -> bool:
	for body: Variant in door_bodies.get(pid, []):
		var sb: StaticBody3D = body
		return not (sb.get_node("Shape") as CollisionShape3D).disabled
	return false


# ── 내비게이션 (⭐4) ──

## 걸을 수 있는 바닥(길·모든 장소)을 y = 0 판으로, 벽은 상자로 넣어 굽는다. 문짝은 넣지 않음 (모두 열린 것으로 — 잠금은 충돌이 막음)
func _build_nav() -> void:
	var src: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	var rects: Array[Rect2] = []
	rects.append_array(layout.roads)
	for pid: String in layout.place_ids:
		rects.append(layout.rect(pid))
	for r: Rect2 in rects:
		src.add_faces(_quad_faces(r), Transform3D.IDENTITY)
	for child: Node in get_node("Walls").get_children():
		var body: StaticBody3D = child
		var box: BoxShape3D = (body.get_child(0) as CollisionShape3D).shape
		src.add_faces(_box_faces(body.position, box.size), Transform3D.IDENTITY)
	var nm: NavigationMesh = NavigationMesh.new()
	nm.cell_size = NAV_CELL
	nm.cell_height = NAV_CELL_H
	nm.agent_radius = AGENT_RADIUS
	nm.agent_height = AGENT_HEIGHT
	nm.agent_max_climb = AGENT_CLIMB
	nm.region_min_size = 1.0
	nm.edge_max_error = 1.0
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Nav"
	nav_region.navigation_mesh = nm
	add_child(nav_region)


## 위를 보는 사각형 (시계 방향 = 앞면)
static func _quad_faces(r: Rect2) -> PackedVector3Array:
	var a: Vector3 = Vector3(r.position.x, 0, r.position.y)
	var b: Vector3 = Vector3(r.end.x, 0, r.position.y)
	var c: Vector3 = Vector3(r.end.x, 0, r.end.y)
	var d: Vector3 = Vector3(r.position.x, 0, r.end.y)
	return PackedVector3Array([a, b, c, a, c, d])


static func _box_faces(center: Vector3, size: Vector3) -> PackedVector3Array:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var faces: PackedVector3Array = bm.get_faces()
	for i: int in range(faces.size()):
		faces[i] += center
	return faces


func nav_map() -> RID:
	return get_world_3d().navigation_map


## 내비게이션이 준비됐는지 — 지도에 메쉬가 반영되어 첫 장소 기준점 가까이에 길이 잡힘
func nav_ready() -> bool:
	if NavigationServer3D.map_get_iteration_id(nav_map()) == 0 or layout.place_ids.is_empty():
		return false
	var probe: Vector3 = to3(layout.ref_point(layout.place_ids[0]))
	var near: Vector3 = NavigationServer3D.map_get_closest_point(nav_map(), probe)
	return Vector2(near.x, near.z).distance_to(Vector2(probe.x, probe.z)) < 1.0


## 2D 점 a → b 내비게이션 경로 (3D 점 목록). 끝점이 b에서 1 m 넘게 떨어지면 빈 배열 (닿지 못함)
func nav_path(a: Vector2, b: Vector2) -> PackedVector3Array:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map(), to3(a), to3(b), true)
	if path.is_empty():
		return path
	var last: Vector3 = path[path.size() - 1]
	if Vector2(last.x, last.z).distance_to(b) > 1.0 or Vector2(path[0].x, path[0].z).distance_to(a) > 1.0:
		return PackedVector3Array()
	return path


## 경로 길이 [m] — 기준점에서 경로 끝까지 붙은 거리 포함. 닿지 못하면 -1
func nav_distance(a: Vector2, b: Vector2) -> float:
	var path: PackedVector3Array = nav_path(a, b)
	if path.is_empty():
		return -1.0
	var d: float = a.distance_to(Vector2(path[0].x, path[0].z))
	for i: int in range(1, path.size()):
		d += Vector2(path[i - 1].x, path[i - 1].z).distance_to(Vector2(path[i].x, path[i].z))
	var last: Vector3 = path[path.size() - 1]
	d += Vector2(last.x, last.z).distance_to(b)
	return d


## spot의 3D 위치 (없으면 장소 entry → 가운데)
func spot_3d(pid: String, spot: String) -> Vector3:
	var p: Vector2 = layout.spot_pos(pid, spot)
	if is_nan(p.x):
		p = layout.ref_point(pid)
	return to3(p)
