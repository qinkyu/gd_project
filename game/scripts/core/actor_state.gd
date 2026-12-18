class_name ActorState
extends RefCounted
## NPC·이벤트·필 한 명의 실행 상태 (system 4.4 · 4.5 상태값 · 4.9 실패 정보)

enum Phase { FRESH, WAITING, RUNNING, DONE }

var id: String = ""
var sheet: String = ""  # 루틴 시트 (필은 빈 값)
var is_event: bool = false
var order: int = 0  # 처리 순서 (이벤트 → NPC, sheet_num 오름차순 · TR13-3)
var rows: Array[Dictionary] = []
var node_of: PackedStringArray = []  # 행마다 .node 값 (위로 가장 가까운 시트 label)
var first_on: int = 0  # 처리 구간 영역 시작 행 (첫 on_ label · TR10)
var home: String = ""
var bed: String = ""

var pc: int = 0
var phase: Phase = Phase.FRESH
var began: int = 0  # 지금 노드를 시작한 분
var busy_until: int = -1  # 시간 노드가 끝나는 분 (-1 = 정해지지 않음)
var wait_start: int = -1  # start 대기 중이면 그 시각

var place: String = ""
var moving: bool = false
var path: PackedStringArray = []  # 이동 경로 [출발, …, 도착]
var path_i: int = 0  # 지금 구간 = path[path_i] → path[path_i + 1]
var leg_start: int = 0
var leg_end: int = 0
var chase: String = ""  # follow·seek 대상
var blocked: String = ""  # 이동 중 들어가려던 곳이 잠겨 멈춤 (FA1 — 들어갈 때 판정)

var action: String = ""
var sleeping: bool = false
var talking: bool = false
var shown: bool = true
var fail: String = ""
var fail_node: String = ""
var fail_time: int = -1
var fail_who: String = ""
var forced_done: Dictionary[int, bool] = {}  # 이미 강제 시작한 ! 행

var snap: Dictionary = {}  # 분 시작 공개 상태 (TR13)


func setup_rows(sheet_name: String) -> void:
	sheet = sheet_name
	rows = Data.sheet(sheet_name)
	node_of.resize(rows.size())
	var current: String = ""
	first_on = rows.size()
	for i: int in rows.size():
		var label: String = str(rows[i].get("label", ""))
		if label != "" and not label.contains("#"):
			current = label
		if label.begins_with("on_") and first_on == rows.size():
			first_on = i
		node_of[i] = current


func node() -> String:
	return node_of[pc] if pc >= 0 and pc < node_of.size() else ""


func leg_from() -> String:
	return path[path_i] if moving else place


func leg_to() -> String:
	return path[path_i + 1] if moving and path_i + 1 < path.size() else place


## 이동 진행도 0~100 (%)
func progress(now: int) -> int:
	if not moving or leg_end <= leg_start:
		return 0
	return clampi((now - leg_start) * 100 / (leg_end - leg_start), 0, 100)


func public_state() -> Dictionary:
	return {
		"place": place, "moving": moving, "from": leg_from(), "to": leg_to(),
		"dest": path[path.size() - 1] if moving else place,
		"node": node(), "action": action, "talking": talking, "sleeping": sleeping,
		"shown": shown, "fail": fail, "fail_node": fail_node, "fail_time": fail_time,
		"fail_who": fail_who, "joined": "", "fighting": "", "active": phase != Phase.DONE,
	}


func take_snapshot() -> void:
	snap = public_state()
