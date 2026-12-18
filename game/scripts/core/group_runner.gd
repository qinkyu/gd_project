class_name GroupRunner
extends RefCounted
## 공동 행동 (system 4.10 GB·GC·GD · GT3 · TR12 · ET4-4) — 주관자의 gather~release 동안 참여자가 주관자를 따름
## 공동 구간 = groups[주관자 id] = {"members": {id: 필수?}, "listed": {id: 필수?}, "talk": NPC끼리 talk가 연 구간?}
## 참여자 쪽 상태: ActorState.group_of(따르는 주관자) · join_wait(기다리는 주관자) · join_result(released·cancelled)

var sim: Sim
var groups: Dictionary[String, Dictionary] = {}
var _absent_due: Dictionary[String, String] = {}  # 주관자 → 빠진 필수 참여자 (GC1 · 이번 분 끝에 absent)


func _init(owner: Sim) -> void:
	sim = owner


func is_open(leader: String) -> bool:
	return groups.has(leader)


## "a|b?" → {a: 필수, b: 선택}
static func parse_targets(raw: String) -> Dictionary:
	var out: Dictionary = {}
	for part: String in raw.split("|", false):
		var p: String = part.strip_edges()
		if p == "":
			continue
		out[p.trim_suffix("?")] = not p.ends_with("?")
	return out


# ── 주관자 ──

## gather — 필수 참여자가 모두 모이면 열림 · end까지 기다림 · 모자라면 absent/busy (GB2·GB3·GB6)
func begin_gather(a: ActorState, r: Dictionary) -> bool:
	a.busy_until = int(r.get("end", -1))
	return tick_gather(a, r)


func tick_gather(a: ActorState, r: Dictionary) -> bool:
	var listed: Dictionary = parse_targets(str(r.get("target", "")))
	var missing: String = ""
	var missing_code: String = "absent"
	var present: Array[String] = []
	for id: Variant in listed:
		var code: String = _ready_code(a, str(id))
		if code == "":
			present.append(str(id))
		elif bool(listed[id]) and missing == "":
			missing = str(id)
			missing_code = code
	if missing != "":
		if a.busy_until >= 0 and sim.now < a.busy_until:
			return false  # 아직 기다림
		var opened: bool = is_open(a.id)
		if not opened:
			cancel_waiting(a, "모이기 실패 (GD3)")
		return sim.runner.fail_at(a, r, missing_code, missing)
	if not is_open(a.id):
		groups[a.id] = {"members": {}, "listed": {}, "talk": false}
	var g: Dictionary = groups[a.id]
	var lst: Dictionary = g["listed"]
	lst.merge(listed, true)
	for id: String in present:
		_add_member(a, sim.actor(id), bool(listed[id]))
	sim.log_event(a, "gather → 공동 구간 [%s]" % ", ".join(PackedStringArray((g["members"] as Dictionary).keys())))
	return sim.runner.succeed(a, r)


## 참여자가 모였는가 — 분 시작 기록으로: 같은 장소 · 이 주관자를 기다리는 join (GB2 · TR13-4) / 아니면 실패 코드
func _ready_code(a: ActorState, id: String) -> String:
	var p: ActorState = sim.actor(id)
	if p == null:
		return "absent"
	if is_open(a.id) and (groups[a.id]["members"] as Dictionary).has(id):
		return ""  # 이미 구간 안
	var s: Dictionary = p.snap
	if bool(s.get("moving", false)) or str(s.get("place", "")) != a.place:
		return "absent"
	if str(s.get("join_wait", "")) != a.id:
		return "busy"  # 같은 장소에서 다른 행동 중 — 끌어오지 않음 (GB3)
	return ""


func _add_member(leader: ActorState, p: ActorState, required: bool) -> void:
	if p == null:
		return
	(groups[leader.id]["members"] as Dictionary)[p.id] = required
	p.group_of = leader.id
	p.join_wait = ""
	sim.log_event(p, "%s 공동 구간에 들어감%s" % [leader.id, "" if required else " (선택)"])


## release — 대상만 / 비우면 모두 해산 (GD1) · 열리지 않은 구간이면 아무 일도 없음 (GD4)
func release(a: ActorState, r: Dictionary) -> void:
	if not is_open(a.id):
		sim.log_event(a, "release — 열리지 않은 구간 (GD4)")
		return
	var members: Dictionary = groups[a.id]["members"]
	var raw: String = str(r.get("target", "")).strip_edges()
	var who: Array = parse_targets(raw).keys() if raw != "" else members.keys()
	for id: Variant in who:
		_finish_member(str(id), "released")
	if raw == "":
		groups.erase(a.id)
		sim.log_event(a, "release — 공동 구간 끝")
	else:
		sim.log_event(a, "release %s" % raw)


func release_all(leader: String) -> void:
	if not is_open(leader):
		return
	for id: Variant in (groups[leader]["members"] as Dictionary).keys():
		_finish_member(str(id), "released")
	groups.erase(leader)


## 공동 구간 취소 (GC2 · GC6 · TR12-5) — 참여자는 join의 fail (cancelled)
func cancel(leader: ActorState, why: String) -> void:
	if not is_open(leader.id):
		return
	sim.log_event(leader, "공동 구간 취소 (%s)" % why)
	for id: Variant in (groups[leader.id]["members"] as Dictionary).keys():
		_finish_member(str(id), "cancelled")
	groups.erase(leader.id)
	cancel_waiting(leader, why)


## 이 주관자를 join으로 기다리던 사람 → 바로 cancelled (GD3)
func cancel_waiting(leader: ActorState, why: String) -> void:
	for p: ActorState in sim.actors:
		if p.join_wait == leader.id:
			p.join_wait = ""
			p.join_result = "cancelled"
			sim.log_event(p, "%s 기다림 끝 — %s" % [leader.id, why])


func _finish_member(id: String, result: String) -> void:
	var p: ActorState = sim.actor(id)
	if p == null or p.group_of == "":
		return
	if p.group_of != "" and groups.has(p.group_of):
		(groups[p.group_of]["members"] as Dictionary).erase(id)
	p.group_of = ""
	p.join_result = result


# ── 참여자 ──

## join — 주관자의 gather를 기다림 (end = 최대 대기) → 구간 안에서는 주관자를 따름 → 해산되면 다음 행 (GB·GD1)
func begin_join(a: ActorState, r: Dictionary) -> bool:
	var leader: String = str(r.get("target", ""))
	a.join_wait = leader
	a.join_result = ""
	var end: int = int(r.get("end", -1))
	a.busy_until = end if end >= 0 else sim.day_end
	return tick_join(a, r)


func tick_join(a: ActorState, r: Dictionary) -> bool:
	match a.join_result:
		"released":
			a.join_result = ""
			return sim.runner.succeed(a, r)
		"cancelled":
			a.join_result = ""
			a.join_wait = ""
			return sim.runner.fail_at(a, r, "cancelled")
	if a.group_of != "":
		return false  # 구간 안 — 위치는 sync가 맞춤
	var leader: String = str(r.get("target", ""))
	a.join_wait = leader
	# 늦은 합류 — 열린 구간 · 주관자가 지금 있는 장소 · 목록에 있음 (GB4·GB5)
	var l: ActorState = sim.actor(leader)
	if l != null and is_open(leader) and not bool(l.snap.get("moving", false)) and str(l.snap.get("place", "")) == a.place:
		var listed: Dictionary = groups[leader]["listed"]
		if listed.has(a.id) and not bool(groups[leader]["talk"]):
			_add_member(l, a, bool(listed[a.id]))
			return false
	if sim.now >= a.busy_until:
		a.join_wait = ""
		return sim.runner.fail_at(a, r, "timeout")
	return false


## 참여자가 구간에서 빠짐 — 트리거·강제 시작 (GC1·GC3·TR12-3) · 필수면 주관자 absent
func leave(p: ActorState, why: String) -> void:
	p.join_wait = ""
	p.join_result = ""
	if p.group_of == "":
		return
	var leader: String = p.group_of
	var required: bool = bool((groups[leader]["members"] as Dictionary).get(p.id, false)) if groups.has(leader) else false
	if groups.has(leader):
		(groups[leader]["members"] as Dictionary).erase(p.id)
	p.group_of = ""
	sim.log_event(p, "%s 공동 구간에서 빠짐 (%s)" % [leader, why])
	if required:
		_absent_due[leader] = p.id


# ── NPC끼리 talk (GT3·GT4) ──

## 구간 밖 talk = 자동 gather → 대화 → 자동 release · 상대는 나를 기다리는 join이어야 함
func begin_talk(a: ActorState, r: Dictionary) -> bool:
	var t: String = str(r.get("target", ""))
	if is_open(a.id) and (groups[a.id]["members"] as Dictionary).has(t):
		_start_ov(a, r)
		return sim.runner.begin_time(a, r, "talk")  # GT4 — 구간 안 참여자와 대화
	var code: String = _ready_code(a, t)
	if code != "":
		return sim.runner.fail_at(a, r, code, t)
	groups[a.id] = {"members": {}, "listed": {t: true}, "talk": true}
	_add_member(a, sim.actor(t), true)
	_start_ov(a, r)
	return sim.runner.begin_time(a, r, "talk")


## NPC끼리 대화의 갈래는 talk 노드가 시작할 때 한 번 (7.3) — 효과는 성공으로 끝날 때 (RoutineRunner._success)
func _start_ov(a: ActorState, r: Dictionary) -> void:
	var ov: String = str(r.get("overhear_id", ""))
	if not ov.begins_with("ov") or not Data.has_dialogue(ov):
		return
	var d: DialogueRunner = DialogueRunner.new(sim, ov, a.id)
	d.quiet = true
	d.run_through()
	a.ov = d
	a.ov_pc = a.pc


## talk 노드가 끝남 — 자동으로 연 구간이면 해산
func end_talk(a: ActorState) -> void:
	if is_open(a.id) and bool(groups[a.id]["talk"]):
		release_all(a.id)


# ── 이벤트 수행자 (ET4-4) ──

## 실행 순간 actor가 이벤트 참여자로 같은 장소에 있는가
func actor_ready(event: ActorState, actor_id: String) -> bool:
	if not is_open(event.id) or not (groups[event.id]["members"] as Dictionary).has(actor_id):
		return false
	var p: ActorState = sim.actor(actor_id)
	return p != null and p.place == event.place


# ── 1분 끝: 위치 맞추기 ──

## 구간 참여자는 주관자와 같은 위치·같은 길 (GC6) · 주관자 call 중이면 일시 정지 (TR12-1)
func sync() -> void:
	if sim.phil.mirror_of != "":
		var who: ActorState = sim.actor(sim.phil.mirror_of)
		if who != null:
			mirror(sim.phil, who)  # escort — 필은 데려가는 사람과 같은 길
	for leader: String in _absent_due.keys():
		var l: ActorState = sim.actor(leader)
		var who: String = _absent_due[leader]
		if l != null and l.phase == ActorState.Phase.RUNNING and l.pc >= 0 and l.pc < l.rows.size():
			sim.runner.fail_at(l, l.rows[l.pc], "absent", who)
	_absent_due.clear()
	for leader: String in groups.keys():
		var l: ActorState = sim.actor(leader)
		if l == null:
			continue
		# call 처리 중 + return 뒤 끊긴 곳으로 걸어 돌아가는 동안 = 일시 정지 (TR12-1·TR12-2)
		var paused: bool = (l.in_handler() and not l.rp.is_empty()) or not l.returning.is_empty()
		for id: Variant in (groups[leader]["members"] as Dictionary).keys():
			var p: ActorState = sim.actor(str(id))
			if p == null:
				continue
			if paused:
				if p.moving:
					p.moving = false  # 그 자리에서 기다림 (waiting)
				continue
			mirror(p, l)


## p를 l의 위치·이동 상태로 (도착이 바뀌면 기록)
func mirror(p: ActorState, l: ActorState) -> void:
	var before: String = p.place
	p.place = l.place
	p.moving = l.moving
	p.path = l.path
	p.path_i = l.path_i
	p.leg_start = l.leg_start
	p.leg_end = l.leg_end
	if p.place != before:
		sim.record_arrival(p)
