extends Node
## G5a 회색 박스 맵 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_world.tscn [-- --write]
## 1. 생성: 장소·영역·문짝·spot 수 · spot 이름 = spot.csv (D6 SP15) · spot·문 앞 spot이 자기 장소 안 (RM10)
## 2. 위치 인식: 방 안 = 방 · 길 위 = 가장 가까운 야외 장소 (W6)
## 3. 내비게이션: place_link 행마다 경로 · 이동 시간 비교 (--write = map/travel_auto.csv + tools/verify/report/travel.md)
## 4. 잠긴 문짝은 막고 열린 문·열린 통로는 지나감
## 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0
var town: Town


func _ok(cond: bool, what: String) -> void:
	if cond:
		_passes += 1
		print("  통과 %s" % what)
	else:
		_fails += 1
		print("  실패 %s" % what)


func _ready() -> void:
	var lay: TownLayout = TownLayout.from_data()
	var t0: int = Time.get_ticks_msec()
	town = Town.new()
	add_child(town)
	town.build(lay)
	print("맵 생성 %d ms · 벽 %d · 문짝 %d" % [Time.get_ticks_msec() - t0, town.wall_count, town.get_node("Doors").get_child_count()])
	_check_build(lay)
	_check_place_at(lay)
	await _check_nav(lay)
	await _check_doors(lay)
	print("맵 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 1. 생성 ──

func _check_build(lay: TownLayout) -> void:
	print("1. 생성")
	_ok(lay.issues.is_empty(), "배치 문제 0 (%s)" % " / ".join(lay.issues))
	_ok(lay.places.size() == Data.sheet("place").size() and town.place_nodes.size() == lay.places.size(),
		"장소 노드 %d = place.csv %d" % [town.place_nodes.size(), Data.sheet("place").size()])
	var area_bad: PackedStringArray = []
	for pid: String in town.place_nodes:
		var area: Area3D = town.place_nodes[pid].get_node("Area")
		var box: BoxShape3D = (area.get_child(0) as CollisionShape3D).shape
		var r: Rect2 = lay.rect(pid)
		if not (box.size.x == r.size.x and box.size.z == r.size.y and Vector2(area.position.x, area.position.z) == r.get_center()):
			area_bad.append(pid)
	_ok(area_bad.is_empty(), "장소 영역 = 배치 사각형 (%s)" % ",".join(area_bad))
	var leaves: int = 0
	var openings: int = 0
	for door: Dictionary in lay.doors:
		if door["ignored"] or door["fence"]:
			continue
		if door["opening"]:
			openings += 1
		else:
			leaves += 1
	_ok(town.get_node("Doors").get_child_count() == leaves, "문짝 %d (문 %d · 열린 통로 %d · 배치 문 %d)" % [leaves, leaves, openings, lay.doors.size()])
	# spot 이름 (D6 SP15): Marker3D 목록 = layout spot, spot.csv의 (장소, 이름)이 모두 있음, i_는 ItemSpots
	var markers: Dictionary[String, bool] = {}
	var wrong_group: PackedStringArray = []
	for pid: String in town.place_nodes:
		var node: Node3D = town.place_nodes[pid]
		for group: String in ["Spots", "ItemSpots"]:
			for m: Node in node.get_node(group).get_children():
				markers["%s/%s" % [pid, m.name]] = true
				if (group == "ItemSpots") != str(m.name).begins_with("i_"):
					wrong_group.append("%s/%s" % [pid, m.name])
	_ok(markers.size() == lay.spots.size(), "spot Marker3D %d = 배치 spot %d" % [markers.size(), lay.spots.size()])
	_ok(wrong_group.is_empty(), "i_ spot은 ItemSpots · 그 밖은 Spots (%s)" % ",".join(wrong_group))
	var missing: PackedStringArray = []
	for row: Dictionary in Data.sheet("spot"):
		var key: String = "%s/%s" % [row["place"], row["name"]]
		if not markers.has(key):
			missing.append(key)
	for pid: String in town.place_nodes:
		for nm: String in ["entry", "i_entry"]:
			if not markers.has("%s/%s" % [pid, nm]):
				missing.append("%s/%s" % [pid, nm])
	_ok(missing.is_empty(), "spot.csv·entry·i_entry가 모두 맵에 있음 (빠짐 %d: %s)" % [missing.size(), ",".join(missing.slice(0, 10))])
	# spot이 자기 장소 안 (RM10 — 가장 작은 장소가 그 장소)
	var outside: PackedStringArray = []
	for s: Dictionary in lay.spots:
		var at: String = lay.place_at(s["pos"])
		if at != s["place"]:
			outside.append("%s/%s→%s" % [s["place"], s["name"], at])
	_ok(outside.is_empty(), "spot %d개가 자기 장소 안 (%s)" % [lay.spots.size(), ",".join(outside)])
	var door_bad: PackedStringArray = []
	var seen: Dictionary[String, String] = {}
	for s: Dictionary in lay.door_spots:
		var key: String = "%s/%s" % [s["place"], s["name"]]
		if seen.has(key) and seen[key] != s["door"]:
			door_bad.append(key + " 겹침")
		seen[key] = s["door"]
		if lay.place_at(s["pos"]) != s["place"]:
			door_bad.append("%s→%s" % [key, lay.place_at(s["pos"])])
		if not is_nan(_layout_spot(lay, s["place"], s["name"]).x):
			door_bad.append(key + " spot 이름과 겹침")
	_ok(door_bad.is_empty() and lay.door_spots.size() > 0, "문 앞 spot %d개 — 자기 장소 안·겹침 없음 (SP17) (%s)" % [lay.door_spots.size(), ",".join(door_bad)])


func _layout_spot(lay: TownLayout, pid: String, nm: String) -> Vector2:
	for s: Dictionary in lay.spots:
		if s["place"] == pid and s["name"] == nm:
			return s["pos"]
	return Vector2(NAN, NAN)


# ── 2. 위치 인식 ──

func _check_place_at(lay: TownLayout) -> void:
	print("2. 위치 인식")
	_ok(lay.place_at(lay.rect("lodg_rm1").get_center()) == "lodg_rm1", "숙소 방 1 가운데 = lodg_rm1")
	# 건물 안 방에 덮이지 않은 곳 = 건물(입구 공간) — 로비 사각형 안의 방 아닌 점 하나
	var lobby: Rect2 = lay.rect("lodg_lobby")
	var free_pt: Vector2 = Vector2(NAN, NAN)
	var y: float = lobby.position.y + 0.25
	while y < lobby.end.y and is_nan(free_pt.x):
		var x: float = lobby.position.x + 0.25
		while x < lobby.end.x:
			if lay.place_at(Vector2(x, y)) == "lodg_lobby":
				free_pt = Vector2(x, y)
				break
			x += 0.5
		y += 0.5
	_ok(not is_nan(free_pt.x), "로비에 방으로 덮이지 않은 곳이 있음 = lodg_lobby (RM10)")
	# 길 위 칸마다 야외 장소 주인이 있음 (W6)
	var no_owner: int = 0
	var cells: int = 0
	var owners: Dictionary[String, bool] = {}
	for r: Rect2 in lay.roads:
		var yy: float = r.position.y + 0.25
		while yy < r.end.y:
			var xx: float = r.position.x + 0.25
			while xx < r.end.x:
				var p: Vector2 = Vector2(xx, yy)
				var at: String = lay.place_at(p)
				cells += 1
				if at == "":
					no_owner += 1
				elif lay.kind(at) == "outdoor":
					owners[at] = true
				xx += 0.5
			yy += 0.5
	_ok(no_owner == 0, "길 위 %d칸 모두 장소가 있음 (없음 %d · 야외 주인 %d곳)" % [cells, no_owner, owners.size()])
	# 울타리 야외 (W3a·W3d): 테두리 바로 바깥 길 칸은 입구 앞이 아니면 그 장소 몫이 아님
	for pid: String in lay.fenced:
		var r: Rect2 = lay.rect(pid)
		var leak: int = 0
		var gate_in: int = 0
		var outside: Array[Vector2] = []
		var xx: float = r.position.x + 0.25
		while xx < r.end.x:
			outside.append(Vector2(xx, r.position.y - 0.25))
			outside.append(Vector2(xx, r.end.y + 0.25))
			xx += 0.5
		var yy: float = r.position.y + 0.25
		while yy < r.end.y:
			outside.append(Vector2(r.position.x - 0.25, yy))
			outside.append(Vector2(r.end.x + 0.25, yy))
			yy += 0.5
		for p: Vector2 in outside:
			if not lay.on_road(p) or lay.place_at(p) != pid:
				continue
			if _near_gate(lay, pid, p):
				gate_in += 1
			elif lay.owner_steps(p) <= 1:
				leak += 1
		_ok(leak == 0 and gate_in > 0, "울타리 %s: 테두리 바로 밖 길 칸은 입구로만 이어짐 (입구 앞 %d · 울타리를 넘은 칸 %d)" % [pid, gate_in, leak])


## p가 그 장소 입구 바로 앞인지 (입구 선분에서 1 m 안)
func _near_gate(lay: TownLayout, pid: String, p: Vector2) -> bool:
	for door: Dictionary in lay.doors:
		if door["place"] != pid or not door["fence"]:
			continue
		var a: Vector2 = door["a"]
		var b: Vector2 = door["b"]
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 1.0:
			return true
	return false


# ── 3. 내비게이션 · 이동 시간 ──

func _check_nav(lay: TownLayout) -> void:
	print("3. 내비게이션")
	var guard: int = 0
	while not town.nav_ready() and guard < 30:
		await get_tree().physics_frame
		guard += 1
	_ok(town.nav_ready(), "내비게이션 지도 준비 (%d 프레임)" % guard)
	var nm: NavigationMesh = town.nav_region.navigation_mesh
	_ok(nm.get_polygon_count() > 0, "내비게이션 메쉬 다각형 %d" % nm.get_polygon_count())
	var rows: Array[Dictionary] = TravelMeasure.measure(town)
	var failed: PackedStringArray = []
	for r: Dictionary in rows:
		if int(r["minutes"]) < 0:
			failed.append("%s↔%s" % [r["from"], r["to"]])
	_ok(failed.is_empty(), "place_link %d행 모두 경로 있음 (%s)" % [rows.size(), ",".join(failed)])
	# 벽을 뚫지 않음: 방 1 ↔ 이웃 방 2는 복도를 돌아감 (직선보다 김)
	var a: Vector2 = lay.ref_point("lodg_rm1")
	var b: Vector2 = lay.ref_point("lodg_rm2")
	var d: float = town.nav_distance(a, b)
	_ok(d > a.distance_to(b) + 0.5, "방 1 → 방 2 경로 %.1f m > 직선 %.1f m (벽을 돌아감)" % [d, a.distance_to(b)])
	var summary: PackedStringArray = TravelMeasure.write_report(rows) if "--write" in OS.get_cmdline_user_args() else _summary_only(rows)
	for line: String in summary:
		print("    " + line)
	if "--write" in OS.get_cmdline_user_args():
		print("    → %s" % TravelMeasure.write_csv(rows))


func _summary_only(rows: Array[Dictionary]) -> PackedStringArray:
	var same: int = 0
	for r: Dictionary in rows:
		if int(r["minutes"]) == int(r["old"]):
			same += 1
	return PackedStringArray(["연결 %d · 같음 %d · 다름 %d (자세히: -- --write)" % [rows.size(), same, rows.size() - same]])


# ── 4. 문 ──

func _ray(a: Vector2, b: Vector2) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Town.to3(a, 1.0), Town.to3(b, 1.0), 1 << (Town.LAYER_WALL - 1))
	return town.get_world_3d().direct_space_state.intersect_ray(q)


func _door_of(lay: TownLayout, pid: String, opening: bool) -> Dictionary:
	for door: Dictionary in lay.doors:
		if door["place"] == pid and bool(door["opening"]) == opening and not door["ignored"]:
			return door
	return {}


func _check_doors(lay: TownLayout) -> void:
	print("4. 문")
	await get_tree().physics_frame
	var door: Dictionary = _door_of(lay, "lodg_rm1", false)
	var mid: Vector2 = door["mid"]
	var n: Vector2 = door["normal"]
	_ok(town.is_locked("lodg_rm1"), "lodg_rm1 처음 잠김 (lock_init)")
	var hit: Dictionary = _ray(mid - n, mid + n)
	_ok(not hit.is_empty() and str((hit["collider"] as Node).name) == str(door["id"]), "잠긴 문짝이 막음 (%s)" % (str((hit["collider"] as Node).name) if not hit.is_empty() else "안 막힘"))
	town.set_locked("lodg_rm1", false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(_ray(mid - n, mid + n).is_empty(), "연 문은 지나감")
	town.set_locked("lodg_rm1", true)
	# 문 옆 벽은 막음
	var along: Vector2 = ((door["b"] as Vector2) - (door["a"] as Vector2)).normalized()
	var beside: Vector2 = (door["b"] as Vector2) + along * 0.5
	_ok(not _ray(beside - n, beside + n).is_empty(), "문 옆 벽은 막음")
	var op: Dictionary = {}
	for d: Dictionary in lay.doors:
		if d["opening"] and not d["ignored"] and not d["fence"]:
			op = d
			break
	if op.is_empty():
		_ok(true, "열린 통로 없음 — 건너뜀")
	else:
		var om: Vector2 = op["mid"]
		var on: Vector2 = op["normal"]
		_ok(_ray(om - on, om + on).is_empty(), "열린 통로 %s/%s는 문짝 없이 지나감" % [op["place"], op["id"]])
	# 울타리 (RM11): 입구는 지나가고 그 밖 테두리는 막음
	for pid: String in lay.fenced:
		var gate: Dictionary = _door_of(lay, pid, true)
		var gmid: Vector2 = gate["mid"]
		var gnr: Vector2 = gate["normal"]
		var ga: Vector2 = gate["a"]
		var gb: Vector2 = gate["b"]
		var gal: Vector2 = (gb - ga).normalized()
		var fence_pt: Vector2 = ga - gal * 1.0
		_ok(_ray(gmid - gnr, gmid + gnr).is_empty() and not _ray(fence_pt - gnr, fence_pt + gnr).is_empty(),
			"울타리 %s: 입구 %s는 지나가고 옆 울타리는 막음" % [pid, gate["id"]])
	# 열리지 않은 집 문: 바깥에서 들어가는 직선도 막힘
	var gus: Dictionary = _door_of(lay, "house_gus", false)
	if not gus.is_empty():
		var gm: Vector2 = gus["mid"]
		var gn: Vector2 = gus["normal"]
		_ok(not _ray(gm + gn, gm - gn).is_empty(), "잠긴 집(house_gus) 문은 바깥에서도 막힘")
