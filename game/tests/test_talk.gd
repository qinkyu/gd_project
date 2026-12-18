extends Node
## G3b 대화 연결 시험 — 가짜 루틴 + 실제·가짜 대화로 7.6 규칙별 확인:
##   Godot --headless --path game res://tests/test_talk.tscn
## 필(phil)은 로비에서 시작 · NPC n1·n2 · 대화 시간 = 줄 수 ÷ 2 올림. 틀리면 종료 코드 1

const LOBBY: String = "lodg_lobby"
const DINING: String = "lodg_dining"

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_add_test_dialogues()
	_interrupt_talk()
	_interrupt_fail()
	_absorb()
	_absorb_overrun()
	_pause_move()
	_refused()
	_group_leader()
	_two_interrupts()
	_manual_mode()
	_ov_effects()
	_ov_cut()
	print("대화 연결 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


## 가짜 대화 (변환기가 풀어 둔 모양): t4 = 4줄 → 2분 · tfail = 2줄 뒤 ->fail · ov_fx = NPC끼리, 끝날 때 효과
func _add_test_dialogues() -> void:
	var t4: Array[Dictionary] = []
	for i: int in 4:
		t4.append({"_line": i + 4, "line": true, "who": "nancy", "text": "줄 %d" % i, "go": i + 1 if i < 3 else -1})
	Data.add_test_dialogue("tk015_t4", t4)
	var t10: Array[Dictionary] = []
	for i: int in 20:
		t10.append({"_line": i + 4, "line": true, "who": "nancy", "text": "긴 줄 %d" % i, "go": i + 1 if i < 19 else -1})
	Data.add_test_dialogue("tk015_t10", t10)
	var tf: Array[Dictionary] = [
		{"_line": 4, "line": true, "who": "nancy", "text": "싫어요.", "go": 1},
		{"_line": 5, "line": true, "who": "phil", "text": "……", "go": 2},
		{"_line": 6, "ctl": "->fail:dlg_rejected", "jump": -1, "fail": "dlg_rejected"},
	]
	Data.add_test_dialogue("tk015_tfail", tf)
	var ov: Array[Dictionary] = [
		{"_line": 4, "line": true, "who": "nancy", "text": "그거 들었어?", "go": 1,
			"effect_x": [{"k": "var", "name": "t_gossip", "op": "=", "x": "true"}]},
	]
	Data.add_test_dialogue("ov015_tfx", ov)


# ── 시나리오 ──

## interrupt + talk_id: 그 분 끝에 대화 → 2분 묶임 → 노드 성공 (block · 노드 시간 = 대화 시간) · talked 참
func _interrupt_talk() -> void:
	var sim: Sim = _sim({"n1": [_row("interrupt", {"target": "phil", "talk_id": "tk015_t4"}), _row("bark", {"param": "after"}), _row("end")]})
	var log: PackedStringArray = _drive(sim, "06:10")
	_expect(log, ["06:00 phil 대화 tk015_t4 (n1)", "06:02 n1 bark after"], "interrupt 대화 2분 → 06:02 다음 노드")
	_check(sim.talks.size() == 2 and sim.talks[1].contains("end") and sim.talks[1].contains("2분"), "대화 기록 %s" % str(sim.talks))
	_check(sim.eval.talked("tk015_t4"), "끝나면 talked() 참")
	sim.close()


## 대화가 ->fail → 노드 fail (PT5 · 코드 = 대화 실패 코드) — 대화가 끝나는 분에
func _interrupt_fail() -> void:
	var sim: Sim = _sim({"n1": [_row("interrupt", {"target": "phil", "talk_id": "tk015_tfail", "fail": 2}), _row("bark", {"param": "ok"}), _row("bark", {"param": "failed"}), _row("end")]})
	var log: PackedStringArray = _drive(sim, "06:10")
	_expect(log, ["06:01 n1 실패 dlg_rejected (interrupt)", "06:01 n1 bark failed"], "대화 ->fail → 노드 fail dlg_rejected (PT5)")
	_check(not _has(log, "bark ok"), "성공 갈래로 가지 않음")
	sim.close()


## absorb: stay 10분 중 4분 대화 → stay는 원래 시각에 끝남
func _absorb() -> void:
	var sim: Sim = _sim({"n1": [_row("stay", {"duration": 10, "talk_id": "tk015_t4"}), _row("bark", {"param": "done"}), _row("end")]})
	sim.step()  # 06:00
	sim.step()  # 06:01
	_check(sim.player_talk("n1") == "", "말 걸기 → 대화 열림")
	var log: PackedStringArray = _drive(sim, "06:20")
	_expect(log, ["06:02 phil 대화 tk015_t4 (n1)", "06:10 n1 bark done"], "absorb — 대화 2분이 stay 10분에 포함 (06:10 그대로)")
	_check(not sim.phil.talking and sim.phil.talk_until == _t("06:04"), "필은 06:02~06:04 대화")
	sim.close()


## absorb인데 대화가 노드 끝을 넘김 → 대화가 끝나는 순간 노드 종료 (7.6)
func _absorb_overrun() -> void:
	var sim: Sim = _sim({"n1": [_row("stay", {"duration": 3, "talk_id": "tk015_t10"}), _row("bark", {"param": "done"}), _row("end")]})
	sim.step()
	_check(sim.player_talk("n1") == "", "말 걸기 (20줄 = 10분)")
	var log: PackedStringArray = _drive(sim, "06:30")
	_expect(log, ["06:11 n1 bark done"], "absorb 넘침 — 대화가 끝나는 06:11에 노드 끝 (원래 06:03)")
	sim.close()


## pause: 걷는 중 붙잡으면 그만큼 늦게 도착 (나비효과의 핵심 도구)
func _pause_move() -> void:
	var plain: Sim = _sim({"n1": [_row("move", {"target": DINING, "talk_id": "tk015_t4"}), _row("end")]})
	_drive(plain, "06:30")
	var base: int = _arrival(plain, "n1", DINING)
	plain.close()
	var sim: Sim = _sim({"n1": [_row("move", {"target": DINING, "talk_id": "tk015_t4"}), _row("end")]})
	sim.step()
	_check(sim.player_talk("n1") == "", "걷기 시작한 n1에게 말 걸기")
	_drive(sim, "06:30")
	var late: int = _arrival(sim, "n1", DINING)
	_check(base > 0 and late == base + 2, "pause — 도착 %s → %s (대화 2분만큼 늦음)" % [Sim.clock(base), Sim.clock(late)])
	sim.close()


## block·talk_id 없음 → 거절 bark (PT1) · 대화 없음
func _refused() -> void:
	var sim: Sim = _sim({"n1": [_row("stay", {"duration": 30}), _row("end")],
		"n2": [_row("interrupt", {"target": "lucy", "start": _t("06:20")}), _row("end")]})
	sim.step()
	var said: String = sim.player_talk("n1")
	_check(said != "" and sim.talks.is_empty(), "talk_id 없는 노드 → 거절 bark \"%s\"" % said)
	sim.actor("n2").place = DINING
	sim.actor("n2").take_snapshot()
	var far: String = sim.player_talk("n2")
	_check(far == "곁에 없음", "곁에 없는 인물 → 말 걸기 안 됨 (%s)" % far)
	sim.close()


## 공동 구간 참여자에게 말 걸기 → 주관자 노드의 talk_id · 주관자·참여자 모두 묶임 (PT2)
func _group_leader() -> void:
	var sim: Sim = _sim({
		"n1": [_row("gather", {"target": "n2", "end": _t("06:10")}), _row("stay", {"duration": 10, "talk_id": "tk015_t4"}), _row("release"), _row("end")],
		"n2": [_row("join", {"target": "n1", "end": _t("07:00")}), _row("bark", {"param": "n2_after"}), _row("end")],
	})
	for i: int in 3:
		sim.step()
	_check(sim.actor("n2").group_of == "n1", "n2가 공동 구간에")
	_check(sim.player_talk("n2") == "", "참여자 n2에게 말 걸기")
	_check(sim.talks[0].contains("tk015_t4 (n1"), "주관자 n1 노드의 대화 (PT2) %s" % str(sim.talks))
	_check(sim.actor("n1").talk_until == sim.actor("n2").talk_until and sim.actor("n2").talk_until > sim.now, "주관자·참여자 함께 묶임")
	sim.close()


## 같은 분 두 NPC가 interrupt → 순서가 앞인 쪽 먼저 · 뒤쪽은 대화가 끝난 뒤 (RL12-6)
func _two_interrupts() -> void:
	var sim: Sim = _sim({
		"n1": [_row("interrupt", {"target": "phil", "talk_id": "tk015_t4"}), _row("end")],
		"n2": [_row("interrupt", {"target": "phil", "talk_id": "tk015_tfail"}), _row("end")],
	})
	_drive(sim, "06:10")
	var again: Sim = _sim({
		"n1": [_row("interrupt", {"target": "phil", "talk_id": "tk015_t4"}), _row("end")],
		"n2": [_row("interrupt", {"target": "phil", "talk_id": "tk015_tfail", "cond_x": '!talked("tk015_t4")'}), _row("bark", {"param": "skipped"}), _row("end")],
	})
	var log: PackedStringArray = _drive(again, "06:10")
	_check(again.talks.size() == 2 and _has(log, "n2 bark skipped"), "뒤쪽 노드는 앞 대화가 끝난 뒤 cond를 다시 판정 → 거짓이면 else (RL12-6)")
	again.close()
	_check(sim.talks.size() == 4 and sim.talks[0].contains("06:00 대화 시작 tk015_t4") and sim.talks[2].contains("06:02 대화 시작 tk015_tfail"),
		"n1 06:00 → n2는 필이 풀린 06:02 %s" % str(sim.talks))
	sim.close()


## 화면 모드: 대화가 열리면 step()이 시간을 멈춤 → 고르고 finish_talk() 뒤 이어감 (PT4)
func _manual_mode() -> void:
	var sim: Sim = _sim({"n1": [_row("interrupt", {"target": "phil", "talk_id": "tk015_t4"}), _row("end")]})
	sim.talk_auto = false
	sim.step()
	_check(sim.talk != null, "06:00 대화 열림")
	var t: int = sim.now
	sim.step()
	sim.step()
	_check(sim.now == t, "대화 중 step()은 시간을 멈춤")
	while sim.talk.result == "":
		var s: Dictionary = sim.talk.step()
		if str(s.get("kind", "")) == "menu":
			sim.talk.choose(sim.talk.first_open())
	sim.finish_talk()
	_check(sim.talk == null and sim.actor("n1").talk_until == _t("06:02"), "finish_talk → 06:02까지 묶임")
	sim.close()


## NPC끼리 talk: 갈래는 시작할 때 · 효과·talked는 성공으로 끝날 때 (DC1)
func _ov_effects() -> void:
	var sim: Sim = _sim({
		"n1": [_row("stay", {"duration": 1}), _row("talk", {"target": "n2", "duration": 5, "overhear_id": "ov015_tfx"}), _row("end")],
		"n2": [_row("join", {"target": "n1", "end": _t("07:00")}), _row("end")],
	})
	sim.world.vars["t_gossip"] = false
	for i: int in 3:
		sim.step()
	_check(sim.world.vars["t_gossip"] == false and not sim.eval.talked("ov015_tfx"), "talk 노드 중에는 효과·talked 없음")
	var log: PackedStringArray = _drive(sim, "06:20")
	_check(sim.world.vars["t_gossip"] == true and sim.eval.talked("ov015_tfx"), "talk 노드가 끝나면 효과·talked (DC1)\n      " + "\n      ".join(log))
	sim.close()


## 트리거가 talk 노드를 끊으면 효과·talked 없음 (DC2 · 4.5)
func _ov_cut() -> void:
	var sim: Sim = _sim({
		"n1": [_row("stay", {"duration": 1}), _row("talk", {"target": "n2", "duration": 5, "overhear_id": "ov015_tfx"}), _row("end"),
			_row("stay", {"duration": 2}), _row("end")],
		"n2": [_row("join", {"target": "n1", "end": _t("07:00")}), _row("end")],
	}, {"n1": [{"id": "cut", "mode": "jump", "row": 3, "label": "on_cut", "priority": 50, "force": false,
		"repeat": "once", "cond_x": 'day("t_cut") == true', "_line": 0}]})
	sim.world.vars["t_gossip"] = false
	sim.world.vars["t_cut"] = false
	for i: int in 3:
		sim.step()
	sim.world.vars["t_cut"] = true
	var log: PackedStringArray = _drive(sim, "06:20")
	_check(_has(log, "트리거 cut") and sim.world.vars["t_gossip"] == false and not sim.eval.talked("ov015_tfx"), "끊긴 NPC끼리 대화 — 효과·talked 없음 (DC2)\n      " + "\n      ".join(log))
	sim.close()


# ── 도우미 ──

func _sim(routines: Dictionary, trigs: Dictionary = {}) -> Sim:
	var sim: Sim = Sim.new()
	sim.setup(1, {}, LOBBY)
	sim.actors.clear()  # 실제 인물은 빼고 시험 인물만 (로비 트리거의 대화가 겹치지 않게)
	sim._by_id.clear()
	sim._by_id["phil"] = sim.phil
	for id: Variant in routines:
		var a: ActorState = ActorState.new()
		a.id = str(id)
		a.place = LOBBY
		a.home = LOBBY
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
	return sim


func _drive(sim: Sim, until: String) -> PackedStringArray:
	var stop: int = _t(until)
	while sim.now < stop:
		sim.step()
	var errs: PackedStringArray = sim.errors + sim.eval.errors
	if not errs.is_empty():
		_check(false, "실행 오류 %s" % str(errs.slice(0, 3)))
	var mine: PackedStringArray = []
	for line: String in sim.log_lines:
		var who: String = line.substr(6).get_slice(" ", 0)
		if who in ["n1", "n2", "phil"]:
			mine.append(line)
	return mine


func _row(action: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"action": action}
	r.merge(extra)
	return r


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


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("  실패: %s" % label)
