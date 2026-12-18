extends Node
## G2b 트리거 시험 — 가짜 루틴 한 명으로 규칙별 확인 (실제 데이터의 하루 위에 더함):
##   Godot --headless --path game res://tests/test_trigger.tscn
## 변수 t_a·t_b…를 정해진 분에 켜고 끄며 기록을 봄. 틀리면 종료 코드 1

const LOBBY: String = "lodg_lobby"
const DINING: String = "lodg_dining"

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_priority_and_requeue()
	_hold_and_force()
	_bark_cooldown()
	_forced_start_drops_handler()
	_forced_start_waits_for_force()
	_return_move_remain()
	_jump_ends_on_main_row()
	_move_continue()
	print("트리거 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 시나리오 ──

## TR7·TR10-3·TR10-5 — 높은 call이 낮은 처리 구간을 버리면, 낮은 것은 보류로 돌아가 복귀 뒤 다시 발동
func _priority_and_requeue() -> void:
	var rows: Array[Dictionary] = [
		_row("stay", {"end": _t("08:00")}),
		_row("end"),
		_row("stay", {"label": "on_a", "duration": 30}),
		_row("return"),
		_row("stay", {"label": "on_b", "duration": 10}),
		_row("return"),
	]
	var trigs: Array[Dictionary] = [_trig("a", "call", 2, 20), _trig("b", "call", 4, 50)]
	var log: PackedStringArray = _run(rows, trigs, {"06:10": {"t_a": true}, "06:15": {"t_b": true}}, "08:30")
	_expect(log, ["06:10 tst 트리거 a → call", "06:15 tst 트리거 b → call", "06:25 tst return → 4줄 stay",
		"06:26 tst 트리거 a → call", "06:56 tst return → 4줄 stay"], "우선순위·끼어든 call 뒤 낮은 트리거 다시 발동 (TR10-5)")


## TR8 — 끊길 수 없는 노드는 보류, force는 끊음 · 복귀하면 끊김 막기도 되돌아옴
func _hold_and_force() -> void:
	var rows: Array[Dictionary] = [
		_row("stay", {"end": _t("07:00"), "interruptible": false}),
		_row("stay", {"end": _t("08:00")}),
		_row("end"),
		_row("stay", {"label": "on_a", "duration": 5}),
		_row("return"),
		_row("stay", {"label": "on_f", "duration": 5}),
		_row("return"),
	]
	var trigs: Array[Dictionary] = [_trig("a", "call", 3, 20), _trig("f", "call", 5, 60, true)]
	var log: PackedStringArray = _run(rows, trigs, {"06:10": {"t_a": true}, "06:30": {"t_f": true}}, "08:30")
	_expect(log, ["06:30 tst 트리거 f → call", "06:35 tst return → 4줄 stay", "07:01 tst 트리거 a → call"],
		"끊김 막기 = 보류 · force는 끊음 · 복귀 뒤에도 막힘 (TR8)")
	_check(not _has(log, "06:36 tst 트리거 a"), "force 처리 복귀 직후 보류 트리거가 끊김 막기를 넘지 않음")


## TR6·TR7-6 — bark always + cooldown: 재발동 대기 중 참이 되면 버림
func _bark_cooldown() -> void:
	var rows: Array[Dictionary] = [_row("stay", {"end": _t("09:00")}), _row("end")]
	var t: Dictionary = _trig("k", "bark", -1, 5)
	t["param"] = "bk_test"
	t["repeat"] = "always"
	t["cooldown"] = 30
	var log: PackedStringArray = _run(rows, [t], {
		"06:10": {"t_k": true}, "06:12": {"t_k": false}, "06:20": {"t_k": true},
		"06:25": {"t_k": false}, "06:45": {"t_k": true}}, "07:00")
	_expect(log, ["06:10 tst 트리거 k → bark bk_test", "06:45 tst 트리거 k → bark bk_test"], "bark always·cooldown")
	_check(not _has(log, "06:20 tst 트리거 k"), "재발동 대기 중에는 버림 (TR6)")


## TR11-3 — 일반 처리 구간 중 ! 시각 → 처리 구간 버리고 강제 시작, 그 트리거는 소모
func _forced_start_drops_handler() -> void:
	var rows: Array[Dictionary] = [
		_row("stay", {"end": _t("10:00")}),
		_row("stay", {"start": _t("07:00"), "start_force": true, "end": _t("09:00")}),
		_row("end"),
		_row("stay", {"label": "on_a", "duration": 120}),
		_row("return"),
	]
	var log: PackedStringArray = _run(rows, [_trig("a", "call", 3, 20)], {"06:50": {"t_a": true}}, "09:30")
	_expect(log, ["06:50 tst 트리거 a → call", "07:00 tst 처리 구간 a 버림", "07:00 tst 강제 시작 → 5줄"],
		"일반 처리 구간은 강제 시작에 버려짐 (TR11-3)")
	_check(_count(log, "트리거 a → call") == 1, "버려진 트리거는 소모 — 다시 발동 안 함")


## TR11-4 — force 처리 구간 중 ! 시각 → 끝나는 순간 시작, late 아님
func _forced_start_waits_for_force() -> void:
	var rows: Array[Dictionary] = [
		_row("stay", {"end": _t("10:00")}),
		_row("stay", {"start": _t("07:00"), "start_force": true, "end": _t("09:00")}),
		_row("end"),
		_row("stay", {"label": "on_f", "duration": 30}),
		_row("return"),
	]
	var log: PackedStringArray = _run(rows, [_trig("f", "call", 3, 60, true)], {"06:50": {"t_f": true}}, "09:30")
	_expect(log, ["07:00 tst 강제 시작 5줄 대기", "07:20 tst 강제 시작 → 5줄 (force 처리 구간 return 뒤 바로"],
		"force 처리 구간 뒤 바로 강제 시작 (TR11-4)")
	_check(not _has(log, "tst 실패 late"), "늦게 시작해도 late 아님")


## TR9-6 — 다른 곳에서 return → 끊긴 곳으로 걸어감 · 남은 시간에 이동 시간 포함
func _return_move_remain() -> void:
	var rows: Array[Dictionary] = [
		_row("stay", {"duration": 60}),
		_row("end"),
		_row("move", {"label": "on_a", "target": DINING}),
		_row("stay", {"duration": 5}),
		_row("return"),
	]
	var sim: Sim = _sim(rows, [_trig("a", "call", 2, 20)])
	var log: PackedStringArray = _drive(sim, {"06:20": {"t_a": true}}, "08:00")
	var a: ActorState = sim.actor("tst")
	var leg: int = sim.travel.minutes(LOBBY, DINING)
	var back: int = _minute_of(log, "tst return → 4줄 stay (remain)")
	_check(back == _t("06:20") + leg + 5, "return 시각 = 06:20 + 이동 %d분 + 5분 (실제 %s)" % [leg, Sim.clock(back)])
	_check(_arrived(sim, "tst", DINING) and a.place == LOBBY, "식당에 갔다가 로비로 돌아옴 (지금 %s)" % a.place)
	_check(_has(log, "tst return") and a.phase == ActorState.Phase.DONE, "남은 시간 뒤 다음 행(end)으로")
	sim.close()


## TR4·TR7 — jump 구간이 goto로 본 루틴 행에 닿으면 처리 구간 끝
func _jump_ends_on_main_row() -> void:
	var rows: Array[Dictionary] = [
		_row("stay", {"end": _t("07:00")}),
		_row("stay", {"label": "after", "end": _t("09:00")}),
		_row("end"),
		_row("stay", {"label": "on_j", "duration": 10}),
		_row("goto", {"next": 1}),
	]
	var log: PackedStringArray = _run(rows, [_trig("j", "jump", 3, 40)], {"06:30": {"t_j": true}}, "09:30")
	_expect(log, ["06:30 tst 트리거 j → jump", "06:40 tst 처리 구간 끝 (본 루틴 5줄 도착)"], "jump → goto 본 루틴에서 처리 구간 끝")


## TR4-4·TR9 continue — 이동 중 끊겨도 return 뒤 같은 목적지로
func _move_continue() -> void:
	var rows: Array[Dictionary] = [
		_row("move", {"target": "town_square"}),
		_row("end"),
		_row("stay", {"label": "on_a", "duration": 5}),
		_row("return"),
	]
	var sim: Sim = _sim(rows, [_trig("a", "call", 2, 20)])
	var log: PackedStringArray = _drive(sim, {"06:03": {"t_a": true}}, "08:00")
	var a: ActorState = sim.actor("tst")
	_check(_has(log, "tst return → 4줄 move (continue)") and a.place == "town_square",
		"이동 중 call → return 뒤 목적지 town_square 도착 (지금 %s)" % a.place)
	sim.close()


# ── 도우미 ──

func _sim(rows: Array[Dictionary], trigs: Array[Dictionary]) -> Sim:
	var sim: Sim = Sim.new()
	sim.setup()
	var a: ActorState = ActorState.new()
	a.id = "tst"
	a.place = LOBBY
	a.home = LOBBY
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		r["_line"] = i + 4
		for k: String in ["next", "else", "fail"]:
			if not r.has(k):
				r[k] = i + 1 if i + 1 < rows.size() else -1
	a.use_rows("test", rows)
	sim.triggers.use_trigs(a, trigs)
	sim.add_actor(a)
	return sim


func _run(rows: Array[Dictionary], trigs: Array[Dictionary], plan: Dictionary, until: String) -> PackedStringArray:
	var sim: Sim = _sim(rows, trigs)
	var log: PackedStringArray = _drive(sim, plan, until)
	sim.close()
	return log


## plan = {"HH:MM": {변수: 값}} — 그 분이 시작하기 전에 세계 변수를 바꿈
func _drive(sim: Sim, plan: Dictionary, until: String) -> PackedStringArray:
	var stop: int = _t(until)
	while sim.now < stop:
		var key: String = Sim.clock(sim.now)
		if plan.has(key):
			var sets: Dictionary = plan[key]
			for k: Variant in sets:
				sim.world.vars[str(k)] = sets[k]
		sim.step()
	var errs: PackedStringArray = sim.errors + sim.eval.errors
	if not errs.is_empty():
		_check(false, "실행 오류 %s" % str(errs.slice(0, 3)))
	var mine: PackedStringArray = []
	for line: String in sim.log_lines:
		if line.contains(" tst "):
			mine.append(line)
	return mine


func _row(action: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"action": action}
	r.merge(extra)
	return r


func _trig(id: String, mode: String, row: int, prio: int, force: bool = false) -> Dictionary:
	return {"id": id, "mode": mode, "row": row, "label": "on_" + id, "priority": prio, "force": force,
		"repeat": "once", "cond_x": 'day("t_%s") == true' % id, "_line": 0}


func _t(hhmm: String) -> int:
	var p: PackedStringArray = hhmm.split(":")
	return int(p[0]) * 60 + int(p[1])


func _expect(log: PackedStringArray, parts: Array[String], label: String) -> void:
	var at: int = 0
	var missing: String = ""
	for part: String in parts:
		var found: int = -1
		for i: int in range(at, log.size()):
			if log[i].contains(part):
				found = i
				break
		if found < 0:
			missing = part
			break
		at = found + 1
	_check(missing == "", "%s%s" % [label, "" if missing == "" else " — 없음: %s\n      기록: %s" % [missing, "\n      ".join(log.slice(0, 30))]])


func _has(log: PackedStringArray, part: String) -> bool:
	return _count(log, part) > 0


func _count(log: PackedStringArray, part: String) -> int:
	var n: int = 0
	for line: String in log:
		if line.contains(part):
			n += 1
	return n


func _minute_of(log: PackedStringArray, part: String) -> int:
	for line: String in log:
		if line.contains(part):
			return _t(line.substr(0, 5))
	return -1


func _arrived(sim: Sim, id: String, place: String) -> bool:
	for line: String in sim.arrivals:
		var parts: PackedStringArray = line.split(" ")
		if parts.size() >= 3 and parts[1] == id and parts[2] == place:
			return true
	return false


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("  실패: %s" % label)
