class_name TownLayout
extends RefCounted
## 마을 배치 (G5a) — `Data.layout`(map/layout.json 복사본) + `place.csv`
## 2D 배치 좌표 (x, y) [m] → 3D는 (x, 0, y). 북쪽(N) = y 작은 쪽
## 동선 규칙 W1~W7 = map/README.md · 위치 인식 RM10 · 울타리 RM11 · 문 앞 spot SP17

const RES: float = 0.5  # 길 위 장소 나누기 격자 (W6 — build_map.py와 같음)
const DOOR_SPOT_GAP: float = 0.6  # 문 앞 spot이 문에서 떨어진 거리
const INDOOR: PackedStringArray = ["building", "room", "vehicle"]

## 장소 id → {id, kind, parent, lock, name, rect: Rect2}
var places: Dictionary[String, Dictionary] = {}
## 그린 순서 그대로의 장소 id
var place_ids: PackedStringArray = []
var roads: Array[Rect2] = []
## 문 {id, place, side, a, b, mid: Vector2, normal: 바깥쪽 Vector2, width, opening, name, beyond, ignored, fence}
var doors: Array[Dictionary] = []
## spot {place, name, pos: Vector2} — layout에 찍은 것
var spots: Array[Dictionary] = []
## 문 앞 spot {place, name, pos, door} (SP17 — 문에서 생김)
var door_spots: Array[Dictionary] = []
## 울타리 야외 (W3a) — 입구를 그린 야외 장소 ((건물)앞 제외)
var fenced: Dictionary[String, bool] = {}
## 읽다가 생긴 문제 (비어 있어야 정상)
var issues: PackedStringArray = []
var bounds: Rect2 = Rect2()

# 길 위 장소 나누기 격자 (W6)
var _gx0: float = 0.0
var _gy0: float = 0.0
var _gnx: int = 0
var _gny: int = 0
var _owner: PackedStringArray = []
var _owner_steps: PackedInt32Array = []  # 야외 장소에서 몇 칸 걸어 닿았나 (시험용)


static func from_data() -> TownLayout:
	var t: TownLayout = TownLayout.new()
	t.parse(Data.layout)
	return t


func parse(layout: Dictionary) -> void:
	places.clear()
	place_ids.clear()
	roads.clear()
	doors.clear()
	spots.clear()
	door_spots.clear()
	fenced.clear()
	issues.clear()
	if layout.is_empty():
		issues.append("배치가 비어 있음 (game/data/_layout.json)")
		return
	for p: Variant in layout.get("places", []):
		var d: Dictionary = p
		var pid: String = str(d["id"])
		var row: Dictionary = Data.row("place", pid)
		if row.is_empty():
			issues.append("%s: place.csv에 없는 장소" % pid)
			continue
		places[pid] = {
			"id": pid, "kind": str(row.get("kind", "")), "parent": str(row.get("parent", "")),
			"lock": str(row.get("lock_init", "open")), "name": str(row.get("name", pid)),
			"rect": Rect2(float(d["x"]), float(d["y"]), float(d["w"]), float(d["h"])),
		}
		place_ids.append(pid)
	for row: Dictionary in Data.sheet("place"):
		if not places.has(str(row["id"])):
			issues.append("%s: 배치에 그리지 않음 (SC3)" % row["id"])
	for r: Variant in layout.get("roads", []):
		var d: Dictionary = r
		roads.append(Rect2(float(d["x"]), float(d["y"]), float(d["w"]), float(d["h"])))
	for s: Variant in layout.get("spots", []):
		var d: Dictionary = s
		spots.append({"place": str(d["place"]), "name": str(d["name"]), "pos": Vector2(float(d["x"]), float(d["y"]))})
	_calc_bounds()
	for d: Variant in layout.get("doors", []):
		var dd: Dictionary = d
		var pid: String = str(dd["place"])
		if places.has(pid) and places[pid]["kind"] == "outdoor" and not pid.ends_with("_front"):
			fenced[pid] = true
	for d: Variant in layout.get("doors", []):
		_add_door(d)
	_build_owner()
	for door: Dictionary in doors:
		_add_door_spots(door)


func _calc_bounds() -> void:
	var first: bool = true
	for pid: String in place_ids:
		var r: Rect2 = places[pid]["rect"]
		bounds = r if first else bounds.merge(r)
		first = false
	for r: Rect2 in roads:
		bounds = r if first else bounds.merge(r)
		first = false


func _add_door(d: Dictionary) -> void:
	var pid: String = str(d["place"])
	if not places.has(pid):
		issues.append("문 %s: 없는 장소 %s" % [d["id"], pid])
		return
	var r: Rect2 = places[pid]["rect"]
	var side: String = str(d["side"])
	var off: float = float(d["offset"])
	var w: float = float(d["width"])
	var a: Vector2
	var b: Vector2
	var n: Vector2
	match side:
		"N":
			a = Vector2(r.position.x + off, r.position.y)
			b = a + Vector2(w, 0)
			n = Vector2(0, -1)
		"S":
			a = Vector2(r.position.x + off, r.end.y)
			b = a + Vector2(w, 0)
			n = Vector2(0, 1)
		"W":
			a = Vector2(r.position.x, r.position.y + off)
			b = a + Vector2(0, w)
			n = Vector2(-1, 0)
		_:
			a = Vector2(r.end.x, r.position.y + off)
			b = a + Vector2(0, w)
			n = Vector2(1, 0)
	var kind: String = places[pid]["kind"]
	var mid: Vector2 = (a + b) * 0.5
	var door: Dictionary = {
		"id": str(d["id"]), "place": pid, "side": side, "a": a, "b": b, "mid": mid, "normal": n,
		"width": w, "opening": bool(d.get("opening", false)), "name": str(d.get("name", "")),
		"beyond": "", "fence": fenced.has(pid),
		# (건물)앞·울타리 없는 야외의 문은 무시 (W3f)
		"ignored": kind == "outdoor" and not fenced.has(pid),
	}
	doors.append(door)


## 문 앞 spot (SP17): 자기 장소 안 = door_{이름 또는 너머 id}, 너머 장소 안 = door_{자기 id}
func _add_door_spots(door: Dictionary) -> void:
	if door["ignored"]:
		return
	var mid: Vector2 = door["mid"]
	var n: Vector2 = door["normal"]
	var own: String = door["place"]
	var beyond: String = _place_at_raw(mid + n * RES * 0.5, true)
	door["beyond"] = beyond
	var nm: String = door["name"]
	if nm == "":
		if beyond == "":
			issues.append("%s/%s: 문 너머가 장소가 아님(길) — 문에 이름을 적어야 함 (SP17-2)" % [own, door["id"]])
			return
		nm = beyond
	door_spots.append({"place": own, "name": "door_" + nm, "pos": mid - n * DOOR_SPOT_GAP, "door": door["id"]})
	if beyond != "" and beyond != own:
		door_spots.append({"place": beyond, "name": "door_" + own, "pos": mid + n * DOOR_SPOT_GAP, "door": door["id"]})


# ── 위치 인식 (RM10) ──

## 2D 점이 들어 있는 장소 — 실내(건물·방·차)는 가장 작은 것 → 야외 장소 중 가장 작은 것 → 길이면 가장 가까운 야외 장소(W6) → 없으면 ""
func place_at(p: Vector2) -> String:
	return _place_at_raw(p, false)


func place_at_3d(v: Vector3) -> String:
	return place_at(Vector2(v.x, v.z))


func _place_at_raw(p: Vector2, no_road: bool) -> String:
	var best: String = ""
	var best_area: float = INF
	for outdoor: bool in [false, true]:
		for pid: String in place_ids:
			var info: Dictionary = places[pid]
			if (info["kind"] == "outdoor") != outdoor:
				continue
			var r: Rect2 = info["rect"]
			if p.x >= r.position.x and p.x < r.end.x and p.y >= r.position.y and p.y < r.end.y and r.get_area() < best_area:
				best = pid
				best_area = r.get_area()
		if best != "":
			return best
	if no_road or _owner.is_empty():
		return ""
	var c: int = _cell(p)
	return _owner[c] if c >= 0 else ""


## 길 칸이 가장 가까운 야외 장소에서 몇 칸(0.5 m) 걸어 닿았나 — 장소 안이면 0, 격자 밖이면 -1
func owner_steps(p: Vector2) -> int:
	var c: int = _cell(p)
	return _owner_steps[c] if c >= 0 else -1


func on_road(p: Vector2) -> bool:
	for r: Rect2 in roads:
		if r.has_point(p):
			return true
	return false


# ── 길 위 장소 나누기 (W6 — build_map.py outdoor_owner와 같은 방식) ──

func _cell(p: Vector2) -> int:
	var i: int = int(floor((p.x - _gx0) / RES))
	var j: int = int(floor((p.y - _gy0) / RES))
	if i < 0 or j < 0 or i >= _gnx or j >= _gny:
		return -1
	return j * _gnx + i


func _build_owner() -> void:
	_gx0 = floor((bounds.position.x - 2.0) / RES) * RES
	_gy0 = floor((bounds.position.y - 2.0) / RES) * RES
	_gnx = int(ceil((bounds.end.x + 2.0 - _gx0) / RES))
	_gny = int(ceil((bounds.end.y + 2.0 - _gy0) / RES))
	var n: int = _gnx * _gny
	var inner: PackedByteArray = PackedByteArray()
	inner.resize(n)
	var walk: PackedByteArray = PackedByteArray()
	walk.resize(n)
	var outer: PackedStringArray = PackedStringArray()
	outer.resize(n)
	_owner = PackedStringArray()
	_owner.resize(n)
	_owner_steps = PackedInt32Array()
	_owner_steps.resize(n)
	for r: Rect2 in roads:
		for c: int in _rect_cells(r):
			walk[c] = 1
	# 큰 것부터 칠해서 작은 것이 위에 남게
	var order: Array[String] = []
	for pid: String in place_ids:
		order.append(pid)
	order.sort_custom(func(x: String, y: String) -> bool:
		return (places[x]["rect"] as Rect2).get_area() > (places[y]["rect"] as Rect2).get_area())
	for pid: String in order:
		var outdoor: bool = places[pid]["kind"] == "outdoor"
		for c: int in _rect_cells(places[pid]["rect"]):
			if outdoor:
				outer[c] = pid
				walk[c] = 1
			else:
				inner[c] = 1
	# 울타리 입구 칸 짝 (안 칸 ↔ 밖 칸)
	var gate: Dictionary[int, PackedInt32Array] = {}
	for door: Dictionary in doors:
		if not door["fence"]:
			continue
		var a: Vector2 = door["a"]
		var b: Vector2 = door["b"]
		var nrm: Vector2 = door["normal"]
		var along: Vector2 = (b - a).normalized()
		var t: float = RES * 0.5
		while t < float(door["width"]):
			var on: Vector2 = a + along * t
			var ci: int = _cell(on - nrm * RES * 0.5)
			var co: int = _cell(on + nrm * RES * 0.5)
			if ci >= 0 and co >= 0:
				if not gate.has(ci):
					gate[ci] = PackedInt32Array()
				if not gate.has(co):
					gate[co] = PackedInt32Array()
				gate[ci].append(co)
				gate[co].append(ci)
			t += RES
	var queue: PackedInt32Array = PackedInt32Array()
	for c: int in range(n):
		if outer[c] != "" and inner[c] == 0:
			_owner[c] = outer[c]
			queue.append(c)
	var head: int = 0
	while head < queue.size():
		var c: int = queue[head]
		head += 1
		var i: int = c % _gnx
		var j: int = c / _gnx
		for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = i + dd.x
			var nj: int = j + dd.y
			if ni < 0 or nj < 0 or ni >= _gnx or nj >= _gny:
				continue
			var m: int = nj * _gnx + ni
			if _owner[m] != "" or walk[m] == 0 or inner[m] == 1:
				continue
			# 울타리 경계는 입구로만 (W3d)
			var fa: String = outer[c] if fenced.has(outer[c]) else ""
			var fb: String = outer[m] if fenced.has(outer[m]) else ""
			if fa != fb and not (gate.has(c) and gate[c].has(m)):
				continue
			_owner[m] = _owner[c]
			_owner_steps[m] = _owner_steps[c] + 1
			queue.append(m)


func _rect_cells(r: Rect2) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var i0: int = int(round((r.position.x - _gx0) / RES))
	var j0: int = int(round((r.position.y - _gy0) / RES))
	var i1: int = int(round((r.end.x - _gx0) / RES))
	var j1: int = int(round((r.end.y - _gy0) / RES))
	for j: int in range(maxi(j0, 0), mini(j1, _gny)):
		for i: int in range(maxi(i0, 0), mini(i1, _gnx)):
			out.append(j * _gnx + i)
	return out


# ── 조회 ──

func kind(pid: String) -> String:
	return str(places.get(pid, {}).get("kind", ""))


func rect(pid: String) -> Rect2:
	return places.get(pid, {}).get("rect", Rect2())


func is_indoor(pid: String) -> bool:
	return INDOOR.has(kind(pid))


## spot 위치 (찍은 spot → 문 앞 spot). 없으면 Vector2(NAN, NAN)
func spot_pos(pid: String, name: String) -> Vector2:
	for s: Dictionary in spots:
		if s["place"] == pid and s["name"] == name:
			return s["pos"]
	for s: Dictionary in door_spots:
		if s["place"] == pid and s["name"] == name:
			return s["pos"]
	return Vector2(NAN, NAN)


## 거리 기준점 (W7): entry spot → 그 장소 문 안쪽 → 가운데
func ref_point(pid: String) -> Vector2:
	var e: Vector2 = spot_pos(pid, "entry")
	if not is_nan(e.x):
		return e
	for door: Dictionary in doors:
		if door["place"] == pid and not door["ignored"]:
			return (door["mid"] as Vector2) - (door["normal"] as Vector2) * RES * 0.5
	return rect(pid).get_center()


## 자식 장소의 문 중 문짝 없는 것이 있으면 parent 연결 = 열린 통로 (RM8 · TL7)
func link_opening(a: String, b: String) -> bool:
	for pair: Array in [[a, b], [b, a]]:
		var child: String = pair[0]
		if str(places.get(child, {}).get("parent", "")) != pair[1]:
			continue
		for door: Dictionary in doors:
			if door["place"] == child and door["opening"]:
				return true
	return false
