extends Node
## G2c 공동 행동 시험 — 가짜 루틴 여러 명으로 4.10 규칙별 확인 (실제 데이터의 하루 위에 더함):
##   Godot --headless --path game res://tests/test_group.tscn
## 주관자 lead · 참여자 p1(필수)·p2(선택). 틀리면 종료 코드 1

const LOBBY: String = "lodg_lobby"
const DINING: String = "lodg_dining"

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_basic()
	_required_absent()
	_busy_not_pulled()
	_move_together()
	_leader_jump_cancels()
	_leader_call_pauses()
	_member_leaves()
	_late_join()
	_talk_auto_group()
	_event_actor()
	_phil_escort_command()
	print("공동 행동 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 시나리오 ──

## 모이기(TR13-4 다음 분) → 선택 참여자만 먼저 해산 → 모두 해산 → 참여자는 join 다음 행 (GB2·GD1)
func _basic() -> void:
	var log: PackedStringArray = _run({
		"lead": [_row("gather", {"target": "p1|p2?", "end": _t("06:20")}), _row("stay", {"duration": 10}),
			_row("release", {"target": "p2"}), _row("stay", {"duration": 5}), _row("release"), _row("end")],
		"p1": [_row("join", {"target": "lead", "end": _t("07:00")}), _row("bark", {"param": "p1_after"}), _row("end")],
		"p2": [_row("join", {"target": "lead", "end": _t("07:00")}), _row("bark", {"param": "p2_after"}), _row("end")],
	}, {}, "07:00")
	_expect(log, ["06:01 lead gather → 공동 구간 [p1, p2]", "06:11 lead release p2", "06:11 p2 bark p2_after",
		"06:16 lead release — 공동 구간 끝", "06:16 p1 bark p1_after"], "모이기·부분 해산·전체 해산 (GB2·GD1)")


## 필수 참여자가 없으면 end에 absent (fail_who) · 기다리던 선택 참여자는 바로 cancelled (GB3·GD3)
func _required_absent() -> void:
	var log: PackedStringArray = _run({
		"lead": [_row("gather", {"target": "p1|p2?", "end": _t("06:10")}), _row("end")],
		"p1": [_row("stay", {"end": _t("08:00")}), _row("end")],
		"p2": [_row("join", {"target": "lead", "end": _t("07:00")}), _row("end")],
	}, {"p1": DINING}, "07:00")
	_expect(log, ["06:10 p2 lead 기다림 끝 — 모이기 실패", "06:10 lead 실패 absent (gather) — p1", "06:10 p2 실패 cancelled (join)"],
		"필수 없음 → 주관자 absent · 기다리던 참여자 cancelled (GB3·GD3)")


## 같은 장소에서 다른 행동 중이면 끌어오지 않음 → busy (GB3)
func _busy_not_pulled() -> void:
	var log: PackedStringArray = _run({
		"lead": [_row("gather", {"target": "p1"}), _row("end")],
		"p1": [_row("stay", {"end": _t("08:00")}), _row("end")],
	}, {}, "06:30")
	_expect(log, ["06:00 lead 실패 busy (gather) — p1"], "같은 장소·다른 행동 = busy, end 없으면 바로 판정")


## 구간 안 move — 참여자도 같은 길로 함께 (GC6)
func _move_together() -> void:
	var sim: Sim = _sim({
		"lead": [_row("gather", {"target": "p1", "end": _t("06:10")}), _row("move", {"target": DINING}),
			_row("stay", {"duration": 5}), _row("release"), _row("end")],
		"p1": [_row("join", {"target": "lead", "end": _t("07:00")}), _row("end")],
	}, {})
	_drive(sim, {}, "07:00")
	var lead_at: int = _arrival(sim, "lead", DINING)
	var p1_at: int = _arrival(sim, "p1", DINING)
	_check(lead_at > 0 and lead_at == p1_at, "참여자가 주관자와 같은 분에 도착 (lead %s · p1 %s)" % [Sim.clock(lead_at), Sim.clock(p1_at)])
	sim.close()


## 주관자 jump → 공동 구간 취소 → 참여자 cancelled (GC2)
func _leader_jump_cancels() -> void:
	var log: PackedStringArray = _run({
		"lead": [_row("gather", {"target": "p1", "end": _t("06:10")}), _row("stay", {"duration": 60}), _row("release"),
			_row("end"), _row("stay", {"label": "on_j", "duration": 5}), _row("end")],
		"p1": [_row("join", {"target": "lead", "end": _t("08:00")}), _row("end")],
	}, {}, "07:30", {"lead": [_trig("j", "jump", 4, 40)]}, {"06:20": {"t_j": true}})
	_expect(log, ["06:20 lead 공동 구간 취소 (주관자 jump j", "06:20 lead 트리거 j → jump", "p1 실패 cancelled (join)"],
		"주관자 jump = 구간 취소 (GC2)")


## 주관자 call → 일시 정지(참여자 그 자리) → return 뒤 이어감 (TR12-1·TR12-2)
func _leader_call_pauses() -> void:
	var sim: Sim = _sim({
		"lead": [_row("gather", {"target": "p1", "end": _t("06:10")}), _row("stay", {"duration": 60}), _row("release"),
			_row("end"), _row("move", {"label": "on_c", "target": DINING}), _row("stay", {"duration": 5}), _row("return")],
		"p1": [_row("join", {"target": "lead", "end": _t("08:00")}), _row("bark", {"param": "p1_after"}), _row("end")],
	}, {}, {"lead": [_trig("c", "call", 4, 20)]})
	var log: PackedStringArray = _drive(sim, {"06:20": {"t_c": true}}, "08:00")
	_check(not _arrived(sim, "p1", DINING), "주관자 call 중 참여자는 따라가지 않음 (TR12-1)")
	_check(not _has(log, "p1 실패") and _has(log, "lead return →") and _has(log, "p1 bark p1_after"),
		"return 뒤 구간이 이어져 정상 해산 (TR12-2)\n      " + "\n      ".join(log))
	sim.close()


## 필수 참여자가 트리거로 빠짐 → 주관자 absent (GC1·GC3)
func _member_leaves() -> void:
	var log: PackedStringArray = _run({
		"lead": [_row("gather", {"target": "p1", "end": _t("06:10")}), _row("stay", {"duration": 60}), _row("release"), _row("end")],
		"p1": [_row("join", {"target": "lead", "end": _t("08:00")}), _row("end"), _row("stay", {"label": "on_x", "duration": 5}), _row("end")],
	}, {}, "07:30", {"p1": [_trig("x", "jump", 2, 40)]}, {"06:20": {"t_x": true}})
	_expect(log, ["06:20 p1 lead 공동 구간에서 빠짐", "06:20 lead 실패 absent (stay) — p1"], "필수 참여자가 빠지면 주관자 absent (GC1)")


## 열린 구간에 선택 참여자가 늦게 와서 합류 (GB4)
func _late_join() -> void:
	var log: PackedStringArray = _run({
		"lead": [_row("gather", {"target": "p1|p2?", "end": _t("06:10")}), _row("stay", {"duration": 60}), _row("release"), _row("end")],
		"p1": [_row("join", {"target": "lead", "end": _t("08:00")}), _row("end")],
		"p2": [_row("move", {"target": LOBBY}), _row("join", {"target": "lead", "end": _t("08:00")}), _row("end")],
	}, {"p2": DINING}, "07:30")
	_expect(log, ["06:01 lead gather → 공동 구간 [p1]", "p2 lead 공동 구간에 들어감 (선택)"], "선택 참여자 늦은 합류 (GB4)")


## NPC끼리 talk = 자동 모이기 → 대화 → 자동 해산 (GT3) · 상대가 없으면 absent
func _talk_auto_group() -> void:
	var log: PackedStringArray = _run({
		"lead": [_row("stay", {"duration": 2}), _row("talk", {"target": "p1", "duration": 3}), _row("bark", {"param": "lead_after"}),
			_row("talk", {"target": "p2", "duration": 3}), _row("end")],
		"p1": [_row("join", {"target": "lead", "end": _t("07:00")}), _row("bark", {"param": "p1_after"}), _row("end")],
		"p2": [_row("stay", {"end": _t("08:00")}), _row("end")],
	}, {"p2": DINING}, "07:00")
	_expect(log, ["06:02 p1 lead 공동 구간에 들어감", "06:05 lead bark lead_after", "06:05 lead 실패 absent (talk) — p2"],
		"talk 자동 모이기·해산 · 상대 없음 absent (GT3)")
	_check(_has(log, "p1 bark p1_after"), "대화 뒤 상대는 join 다음 행")


## 이벤트 수행자가 참여자로 같은 장소에 없으면 absent (ET4-4)
func _event_actor() -> void:
	var sim: Sim = _sim({
		"lead": [_row("stay", {"duration": 2}), _row("gather", {"target": "p1?|p2?"}), _row("bark", {"actor": "p1", "param": "ok"}),
			_row("bark", {"actor": "p2", "param": "no"}), _row("release"), _row("end")],
		"p1": [_row("join", {"target": "lead", "end": _t("07:00")}), _row("end")],
		"p2": [_row("stay", {"end": _t("08:00")}), _row("end")],
	}, {"p2": DINING})
	sim.actor("lead").is_event = true
	var log: PackedStringArray = _drive(sim, {}, "07:00")
	_expect(log, ["lead bark ok (p1)", "lead 실패 absent (bark) — p2"], "이벤트 actor 확인 (ET4-4)")
	sim.close()


## 필이 대상인 escort·command — 따르는 필은 따라감 / 가만히 있는 필은 refused (FA4) · 곁에 없으면 absent (FA2)
func _phil_escort_command() -> void:
	var routines: Dictionary = {
		"lead": [_row("escort", {"target": "phil", "param": DINING, "end": _t("06:30")}), _row("bark", {"param": "esc_done"}),
			_row("stay", {"duration": 1}),
			_row("command", {"target": "phil", "param": "lodg_rm1", "end": _t("07:00")}), _row("bark", {"param": "cmd_done"}), _row("end")],
	}
	for mode: String in ["follow", "idle"]:
		var sim: Sim = Sim.new()
		sim.setup(1, {}, LOBBY, mode)
		_add(sim, routines, {})
		var log: PackedStringArray = _drive(sim, {}, "07:30")
		if mode == "follow":
			var lead_at: int = _arrival(sim, "lead", DINING)
			_check(lead_at > 0 and lead_at == _arrival(sim, "phil", DINING), "escort — 필이 같은 분에 식당 도착")
			_expect(log, ["lead escort → 필을", "lead bark esc_done", "lead command → 필이 lodg_rm1로 감", "lead bark cmd_done"],
				"따르는 필: escort·command 성공")
			var cmd_at: int = -1
			for line: String in log:
				if line.ends_with("lead bark cmd_done"):
					cmd_at = _t(line.substr(0, 5))
			var rm_at: int = _arrival(sim, "phil", "lodg_rm1")
			_check(cmd_at > 0 and rm_at > cmd_at, "command — 필이 출발하면 성공 (도착 %d분 전)" % (rm_at - cmd_at))
		else:
			_expect(log, ["06:30 lead 실패 refused (escort)", "07:00 lead 실패 refused (command)"],
				"가만히 있는 필: escort·command 모두 refused (FA4)")
			_check(sim.phil.place == LOBBY, "가만히 있는 필은 그 자리")
		sim.close()


# ── 도우미 ──

func _sim(routines: Dictionary, places: Dictionary, trigs: Dictionary = {}) -> Sim:
	var sim: Sim = Sim.new()
	sim.setup()
	_add(sim, routines, places, trigs)
	return sim


func _add(sim: Sim, routines: Dictionary, places: Dictionary, trigs: Dictionary = {}) -> void:
	for id: Variant in routines:
		var a: ActorState = ActorState.new()
		a.id = str(id)
		a.place = str(places.get(id, LOBBY))
		a.home = a.place
		var rows: Array[Dictionary] = []
		var given: Array = routines[id]
		for i: int in given.size():
			var r: Dictionary = given[i]
			r["_line"] = i + 4
			for k: String in ["next", "else", "fail"]:
				if not r.has(k):
					r[k] = i + 1 if i + 1 < given.size() else -1
			rows.append(r)
		a.use_rows("test_" + a.id, rows)
		var tl: Array[Dictionary] = []
		for t: Variant in trigs.get(id, []):
			tl.append(t)
		sim.triggers.use_trigs(a, tl)
		sim.add_actor(a)


func _run(routines: Dictionary, places: Dictionary, until: String, trigs: Dictionary = {}, plan: Dictionary = {}) -> PackedStringArray:
	var sim: Sim = _sim(routines, places, trigs)
	var log: PackedStringArray = _drive(sim, plan, until)
	sim.close()
	return log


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
		var who: String = line.substr(6).get_slice(" ", 0)
		if who in ["lead", "p1", "p2"]:
			mine.append(line)
	return mine


func _row(action: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"action": action}
	r.merge(extra)
	return r


func _trig(id: String, mode: String, row: int, prio: int) -> Dictionary:
	return {"id": id, "mode": mode, "row": row, "label": "on_" + id, "priority": prio, "force": false,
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
	for line: String in log:
		if line.contains(part):
			return true
	return false


func _arrival(sim: Sim, id: String, place: String) -> int:
	for line: String in sim.arrivals:
		var parts: PackedStringArray = line.split(" ")
		if parts.size() >= 3 and parts[1] == id and parts[2] == place:
			return _t(parts[0])
	return -1


func _arrived(sim: Sim, id: String, place: String) -> bool:
	return _arrival(sim, id, place) >= 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("  실패: %s" % label)
