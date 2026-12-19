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
var road: String = ""  # 길 위에서 끊겨 멈춤 (TR4-4) — 다시 걸을 때까지 near()는 그 길 위로 봄 ("~a|b" · 위치는 가까운 끝)

var action: String = ""
var sleeping: bool = false
var talking: bool = false
var fighting: String = ""  # 싸우는 상대 (.fighting · CB2 — 필은 NPC id · NPC는 "phil")
var shown: bool = true
var fail: String = ""
var fail_node: String = ""
var fail_time: int = -1
var fail_who: String = ""
var forced_done: Dictionary[int, bool] = {}  # 이미 강제 시작한 ! 행

var snap: Dictionary = {}  # 분 시작 공개 상태 (TR13)

# ── 트리거 (4.12 · G2b) ──
var trigs: Array[Dictionary] = []  # 트리거 시트 행 (행 순서 = 같은 우선순위의 순서 TR7-3)
var trig_prev: Dictionary[String, bool] = {}  # 직전 분 조건 (TR5 — 처음은 거짓)
var trig_used: Dictionary[String, bool] = {}  # once 소모 (루프당)
var trig_cool: Dictionary[String, int] = {}  # 재발동 금지가 풀리는 분 (TR6)
var pending: PackedStringArray = []  # 보류된 jump·call (TR5-2·TR7-4)
var handler: String = ""  # 지금 처리 중인 트리거 id ("" = 트리거 없이 들어온 구간)
var handler_prio: int = -1  # 처리 구간 중이면 0 이상 (TR10 처리 구간 판별)
var handler_force: bool = false
var cut_row: int = -1  # 처리 구간이 끊은 본 루틴 행 (TR11-1 기준 행)
var rp: Dictionary = {}  # 복귀 지점 (call · TR9)
var forced_wait: int = -1  # force 처리 구간 중 시각이 된 ! 행 (TR11-4)
var skip_late: bool = false  # 다음 FRESH 판정에서 FT1(late)을 건너뜀 (강제 시작 · TR11-4)
var skip_pre: bool = false  # 다음 FRESH 판정에서 cond·FT1을 건너뜀 (복귀 continue · TR9)
var cur_int: bool = true  # 지금(마지막으로 시작한) 노드가 끊길 수 있는가 (TR8 · start 대기는 앞 노드를 따름 TR8-6)
var returning: Dictionary = {}  # 자동 복귀 이동 중 (TR9-6)

# ── 공동 행동 (4.10 · G2c) ──
var group_of: String = ""  # 따르고 있는 주관자 (공동 구간 참여자 · 상태값 joined)
var join_wait: String = ""  # join으로 기다리는 주관자 (아직 구간 밖 · GB2)
var join_result: String = ""  # 주관자가 정해 준 결과: released · cancelled (GD1·GD3)
var mirror_of: String = ""  # 위치를 그대로 따르는 사람 (필이 escort로 끌려갈 때 · KY2)

# 대화 (G3b · 7.6)
var woke_until: int = -1  # 깨워져 잠깐 깨어 있는 끝 분 (WT11 woken — 지나면 남은 잠으로 · G6c)
var talk_until: int = -1  # 필과의 대화가 끝나는 분 — 그 전까지 노드·트리거 정지
var talk_wait: bool = false  # 이 노드가 연 대화(interrupt·command·escort의 talk_id)가 끝나기를 기다림
var talk_fail: String = ""  # 대화가 ->fail로 끝남 → 대화가 끝나는 분에 노드 fail (PT5)
var ov: DialogueRunner = null  # NPC끼리 talk 노드의 대화 — 시작할 때 갈래 확정 · 성공으로 끝날 때 commit (DC1·DC2)
var ov_pc: int = -1
var jn_seen: String = ""  # 일지 JN1 — 이 노드("pc|시작 시각") 동안 필과 한 번이라도 같은 공간이었음


func setup_rows(sheet_name: String) -> void:
	use_rows(sheet_name, Data.sheet(sheet_name))


## 행을 직접 줌 (시험용 가짜 루틴도 같은 길)
func use_rows(sheet_name: String, given: Array[Dictionary]) -> void:
	sheet = sheet_name
	rows = given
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


func in_handler() -> bool:
	return handler_prio >= 0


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
		"fail_who": fail_who, "joined": group_of, "join_wait": join_wait, "fighting": fighting, "road": road,
		"active": phase != Phase.DONE,
	}


func take_snapshot() -> void:
	snap = public_state()
