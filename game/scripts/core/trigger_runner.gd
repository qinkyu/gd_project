class_name TriggerRunner
extends RefCounted
## 트리거 (system 4.12 TR4~TR11) — 1분의 2·3단계: 조건 평가 → 끊기·처리 구간 이동·보류
## 처리 구간 상태(복귀 지점·우선순위·보류 목록)는 ActorState에 둔다

var sim: Sim
var _actions: Dictionary[String, Dictionary] = {}


func _init(owner: Sim) -> void:
	sim = owner
	for r: Dictionary in Data.sheet("action"):
		_actions[str(r["id"])] = r


## 루틴 시트 짝 트리거 시트를 읽음 (TR1)
func load_for(a: ActorState) -> void:
	var name: String = a.sheet + "_trg"
	if a.sheet == "" or not Data.sheet_names().has(name):
		return
	use_trigs(a, Data.sheet(name))


func use_trigs(a: ActorState, given: Array[Dictionary]) -> void:
	a.trigs = given
	for t: Dictionary in a.trigs:
		a.trig_prev[str(t["id"])] = false  # TR5-1 시작 직전은 거짓


## 2·3단계 — 한 명의 트리거 (분 시작 기록으로 평가 · TR13)
func run(a: ActorState) -> void:
	if a.trigs.is_empty():
		return
	var now_true: Dictionary[String, bool] = {}
	var rising: Array[Dictionary] = []
	for t: Dictionary in a.trigs:
		var tid: String = str(t["id"])
		var ok: bool = sim.eval.test(str(t.get("cond_x", "")), a.id, "", "%s_trg:%s" % [a.sheet, str(t.get("_line", "?"))])
		now_true[tid] = ok
		if ok and not a.trig_prev.get(tid, false):
			rising.append(t)
		a.trig_prev[tid] = ok
	# bark — jump·call과 따로 경쟁, 가장 높은 하나만 · 나머지는 버림 (TR7-6)
	var best_bark: Dictionary = {}
	for t: Dictionary in rising:
		if str(t["mode"]) == "bark" and _available(a, t) and _higher(t, best_bark):
			best_bark = t
	if not best_bark.is_empty():
		_fire_bark(a, best_bark)
	# jump·call — 참이 된 것을 보류 목록에 (재발동 대기 중이면 버림 TR6)
	for t: Dictionary in rising:
		if str(t["mode"]) != "bark" and _available(a, t) and not a.pending.has(str(t["id"])):
			a.pending.append(str(t["id"]))
	# 보류 재판정 — 조건이 거짓이 됐으면 취소 (TR7-4)
	for tid: String in a.pending.duplicate():
		if not now_true.get(tid, false):
			a.pending.remove_at(a.pending.find(tid))
			sim.log_event(a, "트리거 %s 보류 취소 (조건 거짓)" % tid)
	if a.pending.is_empty():
		return
	var best: Dictionary = {}
	for t: Dictionary in a.trigs:  # 행 순서 = 같은 우선순위의 순서
		if a.pending.has(str(t["id"])) and _higher(t, best):
			best = t
	if _can_cut(a, best):
		a.pending.remove_at(a.pending.find(str(best["id"])))
		_fire(a, best)


func _available(a: ActorState, t: Dictionary) -> bool:
	var tid: String = str(t["id"])
	if str(t.get("repeat", "once")) != "always" and a.trig_used.has(tid):
		return false
	return sim.now >= int(a.trig_cool.get(tid, -1))


func _higher(t: Dictionary, than: Dictionary) -> bool:
	return than.is_empty() or int(t.get("priority", 0)) > int(than.get("priority", 0))


func _consume(a: ActorState, t: Dictionary) -> void:
	a.trig_used[str(t["id"])] = true
	var cool: int = int(t.get("cooldown", 0))
	if cool > 0:
		a.trig_cool[str(t["id"])] = sim.now + cool


func _fire_bark(a: ActorState, t: Dictionary) -> void:
	var speaker: String = a.id
	if a.is_event:
		speaker = str(t.get("actor", ""))
		if not sim.near(speaker, a.id, ""):
			return  # 화자가 이벤트 장소에 없으면 건너뜀 (TR4-6)
	_consume(a, t)
	sim.log_event(a, "트리거 %s → bark %s%s" % [t["id"], t.get("param", ""), "" if speaker == a.id else " (%s)" % speaker])


## 끊을 수 있는가 — 처리 구간 중이면 더 높은 것만 (TR10-1) · 끊김 막기는 force만 넘음 (TR8) · 컷신은 못 끊음
func _can_cut(a: ActorState, t: Dictionary) -> bool:
	var force: bool = bool(t.get("force", false))
	if a.in_handler() and int(t.get("priority", 0)) <= a.handler_prio:
		return false
	# 공동 구간 참여자 — 주관자 지금 노드가 끊김 금지면 보류 (GC3 표)
	if a.group_of != "" and not force:
		var l: ActorState = sim.actor(a.group_of)
		if l != null and not l.cur_int and l.phase != ActorState.Phase.DONE:
			return false
	if a.phase != ActorState.Phase.DONE and a.action == "scene":
		return false  # TR8-4
	if not a.cur_int and not force and a.phase != ActorState.Phase.DONE:
		return false  # TR8-2
	return true


func _fire(a: ActorState, t: Dictionary) -> void:
	var mode: String = str(t["mode"])
	var was_handler: bool = a.in_handler()
	# 공동 행동: 참여자는 빠짐 (GC1) · 주관자 jump = 구간 취소 (GC2) / call = 일시 정지 (TR12-1)
	if a.group_of != "" or a.join_wait != "":
		sim.groups.leave(a, "트리거 %s" % t["id"])
	if mode == "jump" and sim.groups.is_open(a.id):
		sim.groups.cancel(a, "주관자 jump %s — GC2" % t["id"])
	if sim.phil.mirror_of == a.id:
		sim.phil.mirror_of = ""  # 데려가던 필을 놓음
	if a.fighting != "" and sim.combat != null:
		sim.combat.stop()  # 다른 트리거가 전투를 끊음 (CB6 — 예: 프랭크 개입)
	# 버려지는 처리 구간의 트리거는 발동 안 한 것으로 되돌려 보류 (TR10-5)
	if was_handler and a.handler != "":
		a.trig_used.erase(a.handler)
		if not a.pending.has(a.handler):
			a.pending.append(a.handler)
	if mode == "call":
		if not was_handler or a.rp.is_empty():
			a.rp = save_point(a)  # 본 루틴의 끊긴 노드 · jump 구간 중이면 그 노드 (TR10-6)
	else:
		a.rp = {}  # TR10-4
	if not was_handler:
		a.cut_row = a.pc
	_stop_on_road(a)
	a.returning = {}
	a.pc = int(t["row"])
	a.phase = ActorState.Phase.FRESH
	a.busy_until = -1
	a.sleeping = false
	a.chase = ""
	a.handler = str(t["id"])
	a.handler_prio = int(t.get("priority", 0))
	a.handler_force = bool(t.get("force", false))
	_consume(a, t)
	sim.log_event(a, "트리거 %s → %s %s (우선순위 %d%s)" % [
		t["id"], mode, t.get("label", ""), a.handler_prio, " · force" if a.handler_force else ""])


## 복귀 지점 — 끊긴 노드와 그때 상태 (TR9)
func save_point(a: ActorState) -> Dictionary:
	if not a.returning.is_empty():
		return a.returning.get("rp", {}).duplicate()  # 복귀 이동 중 다시 끊김 → 같은 복귀 지점
	return {
		"pc": a.pc, "phase": a.phase, "busy_until": a.busy_until, "cut_time": sim.now,
		"place": a.place, "action": a.action, "cur_int": a.cur_int,
	}


## 이동 중 끊김 — 길 위의 위치에서 처리 시작 (TR4-4) · 장소는 구간의 가까운 쪽 끝 (G2b · 오차 ≤ 구간 절반)
## G4a: 곁 판정(near)은 다시 걸을 때까지 그 길 위로 — 같이 걷던 필과 엇갈리지 않게
func _stop_on_road(a: ActorState) -> void:
	if not a.moving:
		return
	var ends: PackedStringArray = [a.leg_from(), a.leg_to()]
	ends.sort()
	a.road = "~" + "|".join(ends)  # near()는 길 위로 (TR4-4 — 같은 길을 걷던 사람과 곁)
	if a.progress(sim.now) >= 50 and a.path_i + 1 < a.path.size():
		a.place = a.path[a.path_i + 1]
		sim.record_arrival(a)
	a.moving = false


## 처리 구간이 끝남 — 본 루틴 영역 행에 닿았거나 return (TR7 "처리 구간이 끝남")
func end_handler(a: ActorState, why: String) -> void:
	if not a.in_handler():
		return
	if why != "return" and not a.rp.is_empty() and sim.groups.is_open(a.id):
		sim.groups.cancel(a, "주관자 call 구간이 본 루틴으로 나감 — TR12-5")
	sim.log_event(a, "처리 구간 끝 (%s)" % why)
	a.handler = ""
	a.handler_prio = -1
	a.handler_force = false
	a.rp = {}
	a.cut_row = -1
	if a.forced_wait >= 0:
		var row: int = a.forced_wait
		a.forced_wait = -1
		sim.start_forced(a, row, "force 처리 구간 뒤 바로 (TR11-4)")


## 행 이동 직후 (RoutineRunner._jump) — 처리 구간 들고남 판별
func on_jump(a: ActorState, from_pc: int) -> void:
	if a.in_handler() and a.pc >= 0 and a.pc < a.first_on:
		end_handler(a, "본 루틴 %s줄 도착" % str(a.rows[a.pc].get("_line", "?")))
	elif not a.in_handler() and a.pc >= a.first_on and a.pc < a.rows.size():
		a.handler_prio = 0  # 트리거 없이 branch·goto로 on_ 진입 (TR10 경계 상황)
		a.handler = ""
		a.cut_row = from_pc


## return 행동 (TR9) — 끊긴 노드로. 실행기가 계속 처리하면 true
func do_return(a: ActorState) -> bool:
	if a.rp.is_empty():
		sim.error("%s:%s return인데 복귀 지점이 없음 (jump 구간·트리거 없이 들어온 구간 · TR2-5)" % [a.sheet, str(a.rows[a.pc].get("_line", "?"))])
		a.pc += 1
		a.phase = ActorState.Phase.FRESH
		return true
	var point: Dictionary = a.rp
	a.rp = {}
	var waiting_row: int = a.forced_wait
	a.forced_wait = -1
	end_handler(a, "return")
	if waiting_row >= 0:
		sim.start_forced(a, waiting_row, "force 처리 구간 return 뒤 바로 (TR11-4)")
		return true
	var pc: int = int(point["pc"])
	if pc < 0 or pc >= a.rows.size():
		a.pc = pc
		a.phase = ActorState.Phase.DONE
		return false
	var row: Dictionary = a.rows[pc]
	var act: String = str(row.get("action", ""))
	var resume: String = str(_actions.get(act, {}).get("resume", "none"))
	if int(point["phase"]) == ActorState.Phase.WAITING or int(point["phase"]) == ActorState.Phase.FRESH:
		resume = "restart"  # start 전 대기 중 끊김 → 다시 판정 (늦었으면 late TR9-3)
	sim.log_event(a, "return → %s줄 %s (%s)" % [str(row.get("_line", "?")), act, resume])
	a.pc = pc
	a.phase = ActorState.Phase.FRESH
	a.cur_int = bool(point.get("cur_int", true))  # 끊긴 노드의 끊김 막기로 되돌림 (복귀 이동 포함)
	match resume:
		"continue":
			a.skip_pre = true  # 목적지 그대로, 남은 길 다시 계산
			return true
		"none":
			a.pc = int(row.get("next", pc + 1))  # 성공이 아님 — 효과·실패 정보 그대로 (TR9-4)
			return true
	# remain · restart — 끊긴 곳과 지금 장소가 다르면 먼저 걸어감 (TR9-6)
	var target_busy: int = -1
	if resume == "remain":
		target_busy = _remain_target(a, row, point)
		if target_busy == -2:
			return true  # overtime 실패로 이미 넘어감
	var place: String = str(point["place"])
	a.returning = {"mode": resume, "busy": target_busy, "place": place, "rp": point}
	a.phase = ActorState.Phase.RUNNING
	a.action = "return_move"
	if place != a.place:
		var p: PackedStringArray = sim.travel.path(a.place, place)
		if p.size() >= 2:
			sim.runner.start_path(a, p)
	return sim.runner.tick_return(a)


## remain — 남은 시간 (이동 시간 포함 TR9-6) · duration+end가 넘치면 overtime (TR9-2) · -2 = 실패 처리함
func _remain_target(a: ActorState, row: Dictionary, point: Dictionary) -> int:
	var busy: int = int(point["busy_until"])
	if str(row.get("action", "")) == "end" or busy < 0:
		return -1
	var dur: int = int(row.get("duration", -1))
	var end: int = int(row.get("end", -1))
	if dur >= 0:
		var target: int = sim.now + maxi(0, busy - int(point["cut_time"]))
		if end >= 0 and target > end:
			sim.runner.fail_at(a, row, "overtime")
			return -2
		return target
	return busy  # end까지인 노드 — 이미 지났으면 그냥 끝남 (실패 아님)
