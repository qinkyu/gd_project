class_name Travel
extends RefCounted
## 장소 사이 경로·이동 시간 (system 3.2 TL1~TL3)
## place_link: fixed가 있으면 fixed, 없으면 auto · 최소 1분 · 한 줄 = 양방향, oneway 줄이 그 방향을 덮어씀
## 최단 경로는 Dijkstra — 같은 길이면 먼저 찾은 쪽(행 순서)을 지킴 → 결정적

var _edges: Dictionary[String, Dictionary] = {}  # 출발 → {도착: 분} (삽입 순서 = 행 순서)
var _prev_cache: Dictionary[String, Dictionary] = {}  # 출발 → {장소: 앞 장소}
var _dist_cache: Dictionary[String, Dictionary] = {}  # 출발 → {장소: 분}


func _init() -> void:
	var rows: Array[Dictionary] = Data.sheet("place_link")
	for r: Dictionary in rows:
		if not bool(r.get("oneway", false)):
			_add(str(r["from"]), str(r["to"]), _link_minutes(r))
			_add(str(r["to"]), str(r["from"]), _link_minutes(r))
	for r: Dictionary in rows:
		if bool(r.get("oneway", false)):
			_add(str(r["from"]), str(r["to"]), _link_minutes(r))


func _link_minutes(r: Dictionary) -> int:
	var m: int = int(r.get("fixed", r.get("auto", 1)))
	return maxi(m, 1)


func _add(a: String, b: String, minutes: int) -> void:
	if not _edges.has(a):
		_edges[a] = {}
	_edges[a][b] = minutes


## 바로 붙은 두 장소 사이 분 (붙어 있지 않으면 -1)
## 바로 갈 수 있는 이웃 장소 (일방통행 반영) — 텍스트 플레이 "갈 수 있는 곳"
func neighbors(a: String) -> PackedStringArray:
	return PackedStringArray(_edges.get(a, {}).keys())


func leg_minutes(a: String, b: String) -> int:
	var e: Dictionary = _edges.get(a, {})
	return int(e.get(b, -1))


## a → b 장소 목록 [a, …, b]. 같은 장소면 [a], 길이 없으면 빈 배열
func path(a: String, b: String) -> PackedStringArray:
	if a == b:
		return PackedStringArray([a])
	_solve(a)
	var prev: Dictionary = _prev_cache[a]
	if not prev.has(b):
		return PackedStringArray()
	var out: PackedStringArray = [b]
	var cur: String = b
	while cur != a:
		cur = str(prev[cur])
		out.append(cur)
	out.reverse()
	return out


## a → b 최단 이동 분 (길이 없으면 -1)
func minutes(a: String, b: String) -> int:
	if a == b:
		return 0
	_solve(a)
	var dist: Dictionary = _dist_cache[a]
	return int(dist.get(b, -1))


func _solve(src: String) -> void:
	if _prev_cache.has(src):
		return
	var dist: Dictionary = {src: 0}
	var prev: Dictionary = {}
	var done: Dictionary = {}
	var order: PackedStringArray = [src]  # 처음 찾은 순서 — 같은 거리면 앞쪽
	while true:
		var best: String = ""
		var best_d: int = -1
		for p: String in order:
			if done.has(p):
				continue
			var d: int = int(dist[p])
			if best_d < 0 or d < best_d:
				best = p
				best_d = d
		if best == "":
			break
		done[best] = true
		var edges: Dictionary = _edges.get(best, {})
		for nxt: Variant in edges:
			var to: String = str(nxt)
			var nd: int = best_d + int(edges[nxt])
			if not dist.has(to):
				order.append(to)
			if not dist.has(to) or nd < int(dist[to]):
				dist[to] = nd
				prev[to] = best
	_prev_cache[src] = prev
	_dist_cache[src] = dist
