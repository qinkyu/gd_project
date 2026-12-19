class_name RailRunner
extends RefCounted
## 이탈 방지 레일 (system 6.6) — 필 쪽만 제한·이동. NPC는 움직이지 않음 (NPC를 이끄는 것은 루틴의 단계 노드 RL12)
## 매분 분 시작 기록 뒤에 update(): 켜기(RL1) → cancel → 구간 진행(RL2) → 자동 이동(RL4-1) · 늦음(RL5) · 막힘(RL13)
## 플레이어·봇의 입력은 Sim.phil_*()이 이 실행기에 물어 거름 (RL4 장소 · RL6 행동 · FO 집중 모드)
## 가정 (godot.md 3장 결정 대기): 초반 단계 레일(start에 mem.rail_stage)은 06:00에만 켜짐 · 오늘 끝난·풀린 레일은 그날 다시 켜지지 않음

const TALKED_RE: String = "talked\\(\"([a-z0-9_]+)\"\\)"

var sim: Sim
var rails: Dictionary[String, Array] = {}  # 레일 id → 행들 (step 순)
var order: PackedStringArray = []  # 표의 위쪽 먼저 (RL1)
var rail_id: String = ""  # "" = 자유 (아무 제한 없음)
var rows: Array[Dictionary] = []
var idx: int = -1
var sec_start: int = -1
var late_done: bool = false
var stuck_done: bool = false
var focus_go: bool = false  # 집중 모드의 허용 행동을 시작함 (FO3 시간 정지 풀림)
var approach_done: bool = false  # 자동 이동 + 인물 + talked() — 대화를 이미 시작함 (RL4-1 approach)
var hurry_sleep: bool = false  # hurry로 침대에 가면 바로 잠 (가정 — 결정 대기)
var sec_how: String = "goal"  # 이 구간을 넘긴 방법 (RL14-4 보고)
var barks_done: Dictionary[String, bool] = {}
var trail_barks: String = ""  # 걷는 중에 넘긴 구간의 barks — 그 걸음이 끝날 때까지 유효 (4.5 이동 중 goal이 먼저 참)
var done_today: Dictionary[String, bool] = {}
var skip_stuck: bool = false  # 출시판 RL13 — 막히면 effect를 적용하고 넘어감 (개발판·시험은 경고만)
var log: PackedStringArray = []  # "HH:MM 레일 …"
var passed: Array[Dictionary] = []  # 넘긴 구간 {rail, step, label, enter, leave, how, gate}
var stuck: PackedStringArray = []
var _re: RegEx = RegEx.new()
var _any_time: bool = false


func _init(owner: Sim) -> void:
	sim = owner
	_re.compile(TALKED_RE)
	use_rows(Data.sheet("rail"))


## 레일 행을 직접 줌 (시험용 가짜 레일도 같은 길) — rail 칸이 같은 이어진 행 = 한 레일
func use_rows(given: Array[Dictionary]) -> void:
	rails.clear()
	order.clear()
	rail_id = ""  # 이미 켜진 레일(start_now)도 끄고 새 표로
	rows.clear()
	idx = -1
	for r: Dictionary in given:
		var id: String = str(r.get("rail", ""))
		if not rails.has(id):
			rails[id] = []
			order.append(id)
		rails[id].append(r)


func is_on() -> bool:
	return rail_id != ""


func cur() -> Dictionary:
	return rows[idx] if rail_id != "" and idx >= 0 and idx < rows.size() else {}


## "stage1 3 ned" — 화면·로그용
func where() -> String:
	var r: Dictionary = cur()
	return "자유" if r.is_empty() else "%s %d %s" % [rail_id, int(r.get("step", 0)), str(r.get("label", ""))]


# ── 매분 ──

func update() -> void:
	if rail_id == "":
		_try_start()
	if rail_id == "":
		return
	var cancel: String = str(rows[0].get("cancel_x", ""))
	if cancel != "" and _test(cancel, "cancel"):
		_off("cancel로 풀림")
		return
	for _guard: int in rows.size() + 1:
		var r: Dictionary = cur()
		if not _goal_met(r):
			break
		_pass(r)
		if idx + 1 >= rows.size():
			_off("끝")
			return
		_enter(idx + 1)
	_tick(cur())


## 하루를 시작하며 켜기만 미리 (화면이 06:00 첫 화면에 레일 상태를 보이게 — 같은 분의 update()는 켜진 레일을 이어 감)
func start_now() -> void:
	if rail_id == "":
		_try_start()


## 되감기 뒤 (BM4 — 기억이 지금 값으로 바뀜) — 초반 단계 레일도 지금 분에 켤 수 있음 (단계 6 "불러왔으면 이미 06:36 그 자리")
func start_after_rewind() -> void:
	_any_time = true
	_try_start()
	_any_time = false


func _try_start() -> void:
	for id: String in order:
		if done_today.has(id):
			continue
		var first: Dictionary = rails[id][0]
		var start: String = str(first.get("start_x", ""))
		if start == "":
			continue
		if start.contains("mem(\"rail_stage\")") and sim.now != sim.day_start and not _any_time:
			continue  # 초반 단계 레일은 루프 시작에만 (가정)
		if _test(start, "start"):
			rail_id = id
			rows.assign(rails[id])
			_note("켜짐")
			_enter(0)
			return


func _enter(i: int) -> void:
	idx = i
	sec_start = sim.now
	late_done = false
	stuck_done = false
	focus_go = false
	approach_done = false
	hurry_sleep = false
	sec_how = "goal"
	barks_done.clear()
	_note("구간 시작 %s" % where())


func _pass(r: Dictionary) -> void:
	trail_barks = str(r.get("barks", "")) if sim.phil.moving else ""
	Effects.apply_all(sim, r.get("effect_x", []), "phil", "", "레일 %s effect" % where())
	passed.append({"rail": rail_id, "step": int(r.get("step", 0)), "label": str(r.get("label", "")),
		"enter": sec_start, "leave": sim.now, "how": sec_how, "gate": _gate_state(r)})
	_note("구간 넘김 %s (%s)" % [where(), sec_how])


func _off(why: String) -> void:
	_note("꺼짐 %s — %s" % [rail_id, why])
	done_today[rail_id] = true
	rail_id = ""
	rows.clear()
	idx = -1


func _goal_met(r: Dictionary) -> bool:
	var goal: String = str(r.get("goal_x", ""))
	if goal == "":
		return false  # goal을 비우면 루프가 끝날 때까지 (RL2)
	if r.has("from") and sim.now < int(r["from"]):
		return false
	return _test(goal, "goal")


func _tick(r: Dictionary) -> void:
	if r.is_empty():
		return
	var from_ok: bool = not r.has("from") or sim.now >= int(r["from"])
	if from_ok and str(r.get("go", "")) == "auto" and not _phil_held():
		_auto(r)
	if r.has("deadline") and sim.now > int(r["deadline"]) and not late_done:
		_late(r)
	if r.has("deadline") and sim.now > int(r["deadline"]) + Data.cfg_int("rail_stuck_min") and not stuck_done:
		stuck_done = true
		var msg: String = "레일 막힘 %s — 마감 %s + %d분 · gate %s (RL13)" % [where(), Sim.clock(int(r["deadline"])),
			Data.cfg_int("rail_stuck_min"), _gate_state(r)]
		stuck.append("%s %s" % [Sim.clock(sim.now), msg])
		sim.warn(msg)
		if skip_stuck:
			sec_how = "stuck"
			_pass(r)
			if idx + 1 >= rows.size():
				_off("막힘 뒤 끝")
			else:
				_enter(idx + 1)


## 필이 다른 것에 묶여 레일이 움직이지 못함 — 대화 · 데려가는 중(escort) · 행동 중
func _phil_held() -> bool:
	var ph: ActorState = sim.phil
	return ph.mirror_of != "" or ph.talk_until > sim.now or sim.talk != null or ph.action in ["act", "execute"]


## 자동 이동 (RL4-1) — route_to 장소로 걸어감 / 인물이면 그 사람에게 가서 goal의 대화를 시작 (approach)
func _auto(r: Dictionary) -> void:
	var ph: ActorState = sim.phil
	var route: String = str(r.get("route_to", ""))
	var person: ActorState = sim.actor(route) if Data.row("place", route).is_empty() else null
	var dest: String = route
	if person != null:
		dest = str(person.snap.get("dest", person.place))
		var m: RegExMatch = _re.search(str(r.get("goal_x", "")))
		if m != null and sim.near("phil", route, "phil"):
			if not approach_done and not sim.phil_busy():
				approach_done = true
				sim.rail_talk(person, m.get_string(1))
			return
	if ph.sleeping:
		sim.phil_wake_up()
	if ph.moving or ph.place == dest:
		return
	sim.phil_walk(dest, "auto")


## 늦음 (RL5 — 필 쪽 처리만)
func _late(r: Dictionary) -> void:
	late_done = true
	var late: String = str(r.get("late", "none"))
	match late:
		"hurry":
			sec_how = "hurry"
			hurry_sleep = str(r.get("sleep", "none")) != "none" and str(r.get("goal_x", "")).contains("\"sleeping\"")
			if sim.phil.sleeping:
				return
			if sim.phil.place == str(r.get("route_to", "")) and hurry_sleep:
				sim.phil_sleep(-1, true)
			else:
				sim.phil_walk(str(r.get("route_to", "")), "hurry")
		"execute":
			sec_how = "execute"
			sim.phil_execute(str(r.get("late_act", "")))
	_note("늦음 %s → %s" % [where(), late])


## 필이 장소에 들어섬 — 그 구간에서 처음이면 혼잣말 (RL7) · hurry로 도착하면 잠 (가정)
func on_phil_arrive(place: String) -> void:
	var r: Dictionary = cur()
	var spec: String = trail_barks + "|" + str(r.get("barks", "")) if not r.is_empty() else trail_barks
	for part: String in spec.split("|", false):
		var kv: PackedStringArray = part.split(":")
		if kv.size() == 2 and kv[0] == place and not barks_done.has(part):
			barks_done[part] = true
			sim.phil_bark(kv[1])


func on_phil_stop() -> void:
	trail_barks = ""
	if hurry_sleep and sim.phil.action == "hurry" and sim.phil.place == str(cur().get("route_to", "")):
		hurry_sleep = false
		sim.phil_sleep(-1, true)


# ── 입력 거르기 (RL4 · RL6 · FO) ──

## 집중 모드 허용 목록 — 자동 이동이면 도착한 뒤부터 (RL4-1) · from 전에는 아님 (FO3)
func focus_list() -> PackedStringArray:
	var r: Dictionary = cur()
	if r.is_empty() or str(r.get("only", "")) == "":
		return []
	if r.has("from") and sim.now < int(r["from"]):
		return []
	if str(r.get("go", "")) == "auto" and not _arrived(r):
		return []
	if sim.phil.moving and not focus_go:
		return []  # 걷던 걸음을 마친 뒤 시작 (FO2 걷기 불가 · 4.5 이동 중 goal이 먼저 참이 될 수 있음)
	return str(r["only"]).split("|", false)


func focus_active() -> bool:
	return not focus_list().is_empty()


## FO3 — 허용 행동을 시작할 때까지 시간 정지
func focus_waiting() -> bool:
	return focus_active() and not focus_go


## 허용 행동을 시작했다고 알림 (wait · sleep · talk:인물 · act:행동 …)
func note_action(kind: String) -> void:
	var list: PackedStringArray = focus_list()
	for o: String in list:
		if o == kind or (kind == "sleep" and o.begins_with("sleep")):
			focus_go = true


func _arrived(r: Dictionary) -> bool:
	var route: String = str(r.get("route_to", ""))
	if not Data.row("place", route).is_empty():
		return sim.phil.place == route and not sim.phil.moving
	return sim.near("phil", route, "phil")


## 이동 입력 — "" = 됨 / 그 밖 = 못 하는 이유
func move_block() -> String:
	var r: Dictionary = cur()
	if r.is_empty():
		return ""
	if str(r.get("go", "")) == "auto":
		return "자동 이동 구간 (RL4-1)"
	if focus_active():
		return "집중 모드 (FO2)"
	return ""


## 갈 수 있는 장소 (RL4) — 빈 사전 = 제한 없음
func allowed_places() -> Dictionary[String, bool]:
	var out: Dictionary[String, bool] = {}
	var r: Dictionary = cur()
	if r.is_empty():
		return out
	for part: String in str(r.get("places", "")).split("|", false):
		if part.ends_with("*"):
			for p: Dictionary in Data.sheet("place"):
				if str(p["id"]).begins_with(part.trim_suffix("*")):
					out[str(p["id"])] = true
		else:
			out[part] = true
	var route: String = str(r.get("route_to", ""))
	if route != "":
		var dest: String = route
		if Data.row("place", route).is_empty() and sim.actor(route) != null:
			dest = sim.actor(route).place
		for p: String in sim.travel.path(sim.phil.place, dest):
			out[p] = true  # route_to까지 최단 경로의 장소는 자동 허용
	out[sim.phil.place] = true
	return out


func path_ok(path: PackedStringArray) -> bool:
	if not is_on():
		return true
	var ok: Dictionary[String, bool] = allowed_places()
	for p: String in path:
		if not ok.has(p):
			return false
	return true


## 기다리기 한계 시각 — -2 = 제한 없음(레일 꺼짐) / -1 = 못 함 / 그 밖 = 그 시각까지 (RL6)
func wait_limit() -> int:
	var r: Dictionary = cur()
	if r.is_empty():
		return -2
	var list: PackedStringArray = focus_list()
	if not list.is_empty() and not list.has("wait"):
		return -1
	if r.has("wait_until") and sim.now < int(r["wait_until"]):
		return int(r["wait_until"])
	return -1


## 잠 — none(숨김) · auto(day_end까지) · window(시간 창) · fixed:N (FO1 sleep:N) (RL6 · SL3)
func sleep_mode() -> String:
	var r: Dictionary = cur()
	if r.is_empty():
		return "window"
	var list: PackedStringArray = focus_list()
	if not list.is_empty():
		for o: String in list:
			if o.begins_with("sleep:"):
				return "fixed:" + o.substr(6)
			if o == "sleep":
				return "window" if str(r.get("sleep", "none")) == "none" else str(r.get("sleep"))
		return "none"
	return str(r.get("sleep", "none"))


## 잠 시간 창의 칸 = 깰 시각 목록 (SL3 · 2026-12-18 사용자 결정) — 빈 배열 = 잘 수 없음
## window: sleep_step_minutes 단위, 최대 sleep_max_minutes, day_end를 넘는 칸은 마지막 한 칸 day_end("06:00 = 그대로 마감")로 묶음
## 가장 긴 칸 하나만: 집중 모드의 잠(FO6 — sleep:분이면 그 분 · sleep이면 최대) · 레일 auto(마감 한 칸 · RL6)
func sleep_choices(now: int, day_end: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	var mode: String = sleep_mode()
	if mode == "none" or now >= day_end:
		return out
	if not cur().is_empty() and _goal_met(cur()):
		return out  # goal을 막 이룸 — 다음 분 처리에서 다음 구간으로 넘어감 (깬 직후 같은 잠을 다시 고르지 않게 · 단계 4 잠 1)
	var step: int = Data.cfg_int("sleep_step_minutes")
	var most: int = Data.cfg_int("sleep_max_minutes")
	var focus_sleep: bool = false
	for o: String in focus_list():
		focus_sleep = focus_sleep or o.begins_with("sleep")
	if mode.begins_with("fixed:"):
		out.append(mini(now + int(mode.substr(6)), day_end))
	elif mode == "auto":
		out.append(day_end)
	elif focus_sleep:
		out.append(mini(now + most, day_end))
	else:
		var m: int = step
		while m <= most and now + m < day_end:
			out.append(now + m)
			m += step
		if now + most >= day_end:
			out.append(day_end)
	return out


func talk_ok(id: String) -> bool:
	var list: PackedStringArray = focus_list()
	return list.is_empty() or list.has("talk:" + id)


## RL6 숨기는 행동 — 레일이 켜진 동안 자물쇠 따기·스스로 죽음은 버튼이 안 보임 (훔치기는 교환 화면 G6 · 타격 strike는 G6)
func act_hidden(row: Dictionary) -> bool:
	if not is_on():
		return false
	return str(row.get("ends_loop", "none")) == "suicide" or str(row.get("id", "")) == "pick_lock"


func act_ok(id: String) -> bool:
	var list: PackedStringArray = focus_list()
	return list.is_empty() or list.has("act:" + id)


# ── 기타 ──

func hint() -> String:
	var r: Dictionary = cur()
	if not focus_active() or str(r.get("hint", "")) == "":
		return ""
	return sim.dialogue_text(str(r["hint"]))


## 디버그 레일 줄 (RL14-5) — 지금 구간의 gate 인물 상태 · 막힘까지 남은 분 (deadline 없으면 -1)
func gate_now() -> String:
	return _gate_state(cur())


func stuck_in() -> int:
	var r: Dictionary = cur()
	if not r.has("deadline") or stuck_done:
		return -1
	return int(r["deadline"]) + Data.cfg_int("rail_stuck_min") - sim.now


func _gate_state(r: Dictionary) -> String:
	var parts: PackedStringArray = []
	for g: String in str(r.get("gate", "")).split("|", false):
		var who: String = g.split(":")[0]
		var a: ActorState = sim.actor(who)
		if a != null:
			parts.append("%s@%s(%s)" % [who, a.place, a.node()])
	return " · ".join(parts)


func _test(text: String, col: String) -> bool:
	return sim.eval.test(text, "phil", "", "rail:%s %s" % [where(), col])


func _note(msg: String) -> void:
	var line: String = "%s 레일 %s" % [Sim.clock(sim.now), msg]
	log.append(line)
	sim.log_lines.append(line)
