class_name Sim
extends RefCounted
## 하루 시뮬레이션 (system 4.4 · TR13) — 화면과 무관하게 로직 1분씩
## 1분: 1 예약된 변화 → 0 분 시작 기록 → (필 모드 player) 레일·플레이어 입력 자리 → 2·3 트리거·강제 시작(TR11) → 4 노드 실행 → 5 다음 분
## 필 모드: player = 플레이어·봇이 phil_*()로 조작하고 레일이 거름 (G4a) · idle·follow = G2 필 대역
## 상태는 이 객체 안에만 — Sim.new()를 새로 만들면 새 하루 (시험·디버그 화면이 각자 만듦)

const DAY_LENGTH: int = 1440

var now: int = 0
var day_start: int = 0
var day_end: int = 0
var loop: int = 1
var world: WorldState = WorldState.new()
var travel: Travel = Travel.new()
var items: Items  # 세상의 아이템 (5.4 · G6b)
var trade: Trade  # 거래·훔치기·목격자·성장 한도 (5.4·5.5·GR · G6c)
var combat: Combat  # 타격·맞은 반응·실시간 전투·기절 (5.2 · G6d)
var overhear: Overhear  # 말풍선·그래픽 노블 엿듣기 (7.2 · OH · G6e)
var journal_today: Array[Dictionary] = []  # 이 루프의 일지 {time, place, who, text} (4.13 JN · 화면·저장은 G6e-3)
var _journal_keys: Dictionary = {}  # 같은 것은 한 루프에 한 번 (JN5·JN13)
var journal_replayed: Array[Dictionary] = []  # 책갈피로 되감을 때 재현한 구간의 일지 (몽타주 · JN15 — 일지에는 안 남음)
var end_reason: String = ""  # 그 자리에서 끝난 하루 — died · suicide (LE3 · 남은 시간은 진행하지 않음)
var eval: ExprEval
var runner: RoutineRunner
var triggers: TriggerRunner
var groups: GroupRunner
var actors: Array[ActorState] = []  # 처리 순서: 이벤트 → NPC, sheet_num 오름차순 (TR13-3)
var phil: ActorState = ActorState.new()  # 필 (player 모드 = 플레이어·봇 · idle·follow = G2 필 대역)
var last_end: Dictionary = {}  # 지난 루프 결과 end.값 (4.17)
var phil_mode: String = "idle"  # player = 플레이어·봇 (G4a) · idle = 가만히 있는 필 · follow = NPC가 데려가거나 시키면 따르는 필 (G2c)
var rail: RailRunner  # 이탈 방지 레일 (6.6 — player 모드에서만 돎)
var game: GameState = null  # 루프를 넘는 상태 (6.2 — setup_game으로 이어받음)
var phil_bot: Callable = Callable()  # (sim) -> void · 매분 플레이어 입력 자리에서 부름 (봇 시험 RL14-3)
var phil_sleep_total: int = 0  # end.sleep (잔 시간 합계, 분)
var stage_at_start: Variant = null  # 이 하루를 시작할 때 mem.rail_stage (보고용)
var cut: DialogueRunner = null  # 화면 모드 컷신 — 끝날 때까지 정지 (finish_cut)
var cuts: PackedStringArray = []  # 컷신 기록 "HH:MM 컷신 id"
var barks: PackedStringArray = []  # 필 혼잣말 기록 "HH:MM id — 대사" (RL7 · turn_back)
var _seats: Dictionary[String, bool] = {}  # seat_ 자리가 있는 장소 (TS4)

var log_lines: PackedStringArray = []  # 사건 기록 "HH:MM 인물 내용"
var arrivals: PackedStringArray = []  # 장소 도착 기록 "HH:MM 인물 장소 @시트:줄" (G2c 하루 검증)
var visited: Dictionary[String, bool] = {}  # 시작한 행 "시트:줄" (하루 검증 — 갈래를 탔는지)
var errors: PackedStringArray = []  # 데이터·실행 오류 (시험 실패)
var warnings: PackedStringArray = []  # 실행 로그 경고 (TR13-3 같은 분 충돌 등)
var talk: DialogueRunner = null  # 지금 필과의 대화 — 화면 모드에서는 끝날 때까지 시뮬레이션 정지 (PT4)
var talk_auto: bool = true  # 자동 모드(시험·하루 검증): 메뉴에서 talk_choose(없으면 고를 수 있는 첫 선택지)로 바로 끝까지
var talk_choose: Callable = Callable()  # (메뉴: Array) -> 선택지 번호
var talk_req: Dictionary = {}  # 열 대화 {owner, dlg, kind: interrupt|player, mode: absorb|pause, frozen, at}
var talks: PackedStringArray = []  # 대화 기록 "HH:MM 대화 시작·끝 …" (시험·화면)
var step_count: int = 0  # 분 처리 횟수 — 시간이 가지 않은 처리(집중 모드 대기 FO3)도 셈 · 대화·컷신으로 멈춘 호출은 안 셈 (SV3 재실행 기록의 자리)
var replay_log: Array[Dictionary] = []  # 재실행 기록 (SV3) — 화면이 넣은 필 입력 {s: step_count, f: 함수, a: 인자} · 분 처리 안(봇·레일)에서 부른 것은 안 남김
var replaying: bool = false  # 재현 중 — 기록하지 않음
var bookmark_req: String = ""  # 봇이 분 처리 안에서 남긴 책갈피 요청 save · load — run_day가 처리 사이에 bookmark_handler로 넘김 (화면은 버튼)
var bookmark_handler: Callable = Callable()  # (sim, kind) -> bool 계속 돌릴지 (load면 false — 이 하루를 그만둠)
var _in_step: bool = false
var _mod_guard: bool = false  # 상태 보정 조건을 판정하는 중 — 그 안에서 읽는 스탯은 보정 없이 (CB4 고리 방지)
var _begun: bool = false  # 기상 반응을 열었는가 (WK1)
var _by_id: Dictionary[String, ActorState] = {}
var _scheduled: Array[Dictionary] = []  # {time, place, state}


func _init() -> void:
	eval = ExprEval.new(self)
	items = Items.new(self)
	world.items = items
	trade = Trade.new(self)
	combat = Combat.new(self)
	overhear = Overhear.new(self)
	runner = RoutineRunner.new(self)
	triggers = TriggerRunner.new(self)
	groups = GroupRunner.new(self)
	rail = RailRunner.new(self)
	for r: Dictionary in Data.sheet("spot"):
		if str(r.get("name", "")).begins_with("seat_"):
			_seats[str(r["place"])] = true


## 하루 준비. mem_override = {"rail_stage": 3} 같은 기억 값 · phil_place = 필 대역 위치
func setup(loop_no: int = 1, mem_override: Dictionary = {}, phil_place: String = "lodg_rm1", mode: String = "idle") -> void:
	loop = loop_no
	phil_mode = mode
	day_end = Data.cfg_time("day_end")
	day_start = day_end - DAY_LENGTH  # 06:00 (LE1 — 루프 마감 30:00 = 다음 날 06:00)
	now = day_start
	world.reset_loop(true)
	for k: Variant in mem_override:
		world.mem[str(k)] = mem_override[k]
	world.begin_minute()
	actors.clear()
	_by_id.clear()
	log_lines.clear()
	arrivals.clear()
	visited.clear()
	errors.clear()
	warnings.clear()
	_scheduled.clear()
	last_end = {"reason": "none" if loop_no == 1 else "slept"}
	for e: Dictionary in Data.sheet("event"):
		var a: ActorState = _make(str(e["id"]), "event_%03d" % int(e["sheet_num"]), str(e.get("place", "")))
		a.is_event = true
		a.order = int(e["sheet_num"])
	for c: Dictionary in Data.sheet("character"):
		if str(c.get("kind", "")) == "player":
			phil.id = str(c["id"])
			phil.place = phil_place
			phil.home = str(c.get("home", ""))
			phil.phase = ActorState.Phase.DONE
			phil.action = "idle"
			_by_id[phil.id] = phil
			continue
		var a: ActorState = _make(str(c["id"]), "npc_%03d" % int(c["sheet_num"]), str(c.get("home", "")))
		a.bed = str(c.get("bed", ""))
		a.order = 1000 + int(c["sheet_num"])
	actors.sort_custom(func(x: ActorState, y: ActorState) -> bool: return x.order < y.order)
	for a: ActorState in actors:
		a.take_snapshot()
	phil.take_snapshot()
	rail = RailRunner.new(self)
	phil_sleep_total = 0
	cuts.clear()
	barks.clear()
	stage_at_start = world.mem.get("rail_stage")
	items.reset(null)  # 아이템 처음 배치 (IN2 — cond는 이때 한 번)
	trade.reset()
	combat.reset()
	overhear.reset()
	journal_today.clear()
	_journal_keys.clear()


## 루프를 넘는 상태를 이어받아 하루 준비 (6.2) — 필은 06:00 숙소1 (LE2)
func setup_game(g: GameState, mode: String = "player") -> void:
	game = g
	setup(g.loop, {}, "lodg_rm1", mode)
	for k: String in g.mem:
		world.mem[k] = g.mem[k]
	world.talked_ever = g.talked_ever.duplicate()
	world.chosen_ever = g.chosen_ever.duplicate()
	if not g.phil_stats.is_empty():
		var st: Dictionary = world.stats.get("phil", {})
		for k: Variant in g.phil_stats:
			st[k] = g.phil_stats[k]
	last_end = g.last_end if not g.last_end.is_empty() else {"reason": "none", "time": day_start, "sleep": 0, "ending": ""}
	world.begin_minute()
	stage_at_start = world.mem.get("rail_stage")
	items.reset(g)  # 기억을 넣은 뒤 다시 (item_init cond가 mem을 볼 수 있음) · persist 보관함은 ①에서 (PB1)
	trade.reset()
	combat.reset()
	overhear.reset()
	journal_today.clear()
	_journal_keys.clear()


func _make(id: String, sheet_name: String, start_place: String) -> ActorState:
	var a: ActorState = ActorState.new()
	a.id = id
	a.home = start_place
	a.place = start_place
	if Data.sheet_names().has(sheet_name):
		var rows: Array[Dictionary] = Data.sheet(sheet_name).duplicate()
		if not id.begins_with("event_"):
			rows.append_array(Combat.react_rows(rows.size(), start_place))  # 맞은 반응 내장 행 (CB1 · G6d)
		a.use_rows(sheet_name, rows)
		triggers.load_for(a)
	else:
		a.phase = ActorState.Phase.DONE
	actors.append(a)
	_by_id[id] = a
	return a


## 다 쓴 뒤 부름 — 평가기·실행기와 서로 붙잡은 고리를 끊음 (RefCounted 누수 방지)
func close() -> void:
	if talk != null:
		talk.sim = null  # 대사 실행기 ↔ Sim 순환 참조 끊기
	talk = null
	if cut != null:
		cut.sim = null
	cut = null
	rail.sim = null
	for a: ActorState in actors:
		if a.ov != null:
			a.ov.sim = null
		a.ov = null
	eval.sim = null
	items.sim = null
	world.items = null
	if trade != null:
		trade.sim = null
	if combat != null:
		combat.sim = null
	if overhear != null:
		overhear.sim = null
	runner.sim = null
	triggers.sim = null
	groups.sim = null


## 시험용 — 준비가 끝난 하루에 가짜 루틴 한 명을 더함 (맨 뒤 순서)
func add_actor(a: ActorState) -> void:
	a.order = 9000 + actors.size()
	actors.append(a)
	_by_id[a.id] = a
	a.take_snapshot()


func actor(id: String) -> ActorState:
	return _by_id.get(id)


## 1분 진행. 하루가 끝났으면 false
func step() -> bool:
	if talk != null or cut != null:
		return true  # 대화·컷신 중 — 세상이 멈춤 (PT4 · WK15) · 화면이 finish_talk()·finish_cut()을 부를 때까지
	if now >= day_end or end_reason != "":
		return false  # 사망·스스로 죽음은 그 자리에서 끝 (LE3)
	step_count += 1
	_in_step = true
	var going: bool = _step_body()
	_in_step = false
	return going


func _step_body() -> bool:
	# 1. 예약된 세계 변화 (seal 자동 해제 DL1) — 그 분의 시작 상태에 포함되도록 기록보다 먼저
	_apply_scheduled()
	# 0. 분 시작 기록
	world.begin_minute()
	for a: ActorState in actors:
		a.take_snapshot()
	phil.take_snapshot()
	# 플레이어 입력 자리 — 레일(필 쪽) → 봇·화면 입력 · 집중 모드는 허용 행동을 시작할 때까지 시간 정지 (FO3)
	if phil_mode == "player":
		if phil.sleeping and phil.action == "sleep" and now >= phil.busy_until:
			phil_wake_up()  # 고른 깰 시각 = 깨어 있는 첫 분 (SL3) — 레일이 같은 분에 goal을 봄 · 화면이 미리 깨워도 같은 기록
		if phil.talk_until <= now:
			rail.update()
		if phil_bot.is_valid():
			phil_bot.call(self)
		if talk != null or cut != null or rail.focus_waiting():
			return true
	# 2·3. 트리거 (TR5~TR10) · 강제 시작 ! (TR11) — 필과 대화 중인 인물은 대화가 끝날 때까지 정지 (7.6)
	for a: ActorState in actors:
		if a.talk_until > now:
			continue
		triggers.run(a)
		_force_start(a)
	# 4. 노드 실행 — 필 대역의 걸음(command)이 먼저 (플레이어 입력 자리)
	if phil.talk_until <= now:
		phil.talking = false
		if phil_mode == "player":
			_tick_phil()
		elif phil.mirror_of == "":
			runner.advance_move(phil)
	combat.fill_minute()  # 이번 분의 남은 합 (CB3 · G6d) — 노드가 결과를 읽기 전에
	for a: ActorState in actors:
		runner.run(a)
	groups.sync()
	_update_met()
	overhear.minute_end()  # 말풍선 — 이번 분의 줄을 같은 공간의 필이 들음 (7.2 · 위치가 정해진 뒤)
	_journal_watch()
	# 4-2. 이번 분에 요청된 필과의 대화 — 모든 노드를 처리한 뒤 엶 (자동·화면 모드 결과가 같게)
	if not talk_req.is_empty():
		_open_talk()
	# 5. 다음 분
	now += 1
	return now < day_end


func run_day() -> void:
	begin_day()
	var frozen: int = 0
	while true:
		var before: int = now
		if not step():
			return
		if bookmark_req != "":
			var kind: String = bookmark_req
			bookmark_req = ""
			frozen = 0
			if bookmark_handler.is_valid() and not bool(bookmark_handler.call(self, kind)):
				return
			continue
		frozen = frozen + 1 if now == before else 0
		if frozen > 5:
			error("시간이 멈춤 — %s (집중 모드 %s · 허용 행동을 하지 않음 FO3)" % [rail.where(), ",".join(rail.focus_list())])
			return


# ── 필과의 대화 (G3b · 7.6) ──

## 필이 대화 중이거나 대화가 잡혀 있음 — 다른 NPC의 대화 노드는 다음 분에 다시 (RL12-6)
func phil_busy() -> bool:
	return talk != null or not talk_req.is_empty() or phil.talk_until > now


## 대화 요청 — NPC 노드(interrupt 등)는 이번 분 끝에 열림 · 필의 말 걸기는 바로
func request_talk(owner: ActorState, dlg: String, kind: String, mode: String, frozen: PackedStringArray) -> void:
	talk_req = {"owner": owner.id, "dlg": dlg, "kind": kind, "mode": mode, "frozen": frozen, "at": now}


func _open_talk() -> void:
	if phil.action == "wait":
		_phil_idle("기다리기 멈춤 — 대화 (TS4)")
	talk = DialogueRunner.new(self, str(talk_req["dlg"]))
	talks.append("%s 대화 시작 %s (%s · %s)" % [clock(now), talk_req["dlg"], talk_req["owner"], talk_req["kind"]])
	log_event(phil, "대화 %s (%s)" % [talk_req["dlg"], talk_req["owner"]])
	if talk_auto:
		talk.run_through(talk_choose)
		finish_talk()


## 대화가 끝남 — 그 분 수만큼 필과 상대가 묶임 (absorb = 노드 시간에 포함 · pause = 노드를 그만큼 미룸, 7.6)
func finish_talk() -> void:
	if talk == null:
		return
	_rec("talk_done", [talk.path.duplicate()])
	if talk.result == "":
		talk.run_through(talk_choose)  # 화면에서 닫으면 남은 흐름을 자동으로
	var n: int = 0 if str(talk_req.get("kind", "")) == "wake" else talk.minutes()  # 기상 반응은 06:00 장면 — 시간이 흐르지 않음 (WK1)
	var until: int = int(talk_req["at"]) + n
	var owner: ActorState = actor(str(talk_req["owner"]))
	var ids: Array = Array(talk_req["frozen"]) + ["phil"]
	for id: Variant in ids:
		var a: ActorState = phil if str(id) == "phil" else actor(str(id))
		if a == null:
			continue
		a.talk_until = until
		a.talking = true
		if a.moving and (a == phil or str(talk_req["mode"]) == "pause"):
			a.leg_start += n  # 걷던 중이면 그만큼 늦게 도착 (pause)
			a.leg_end += n
	if owner != null:
		if str(talk_req["mode"]) == "pause" and owner.busy_until >= 0:
			owner.busy_until += n
		if talk.result == "fail":
			owner.talk_fail = talk.fail_code if talk.fail_code != "" else "dlg_failed"  # PT5
	for j: String in talk.journal:
		journal_add(int(talk_req["at"]), str(talk_req["owner"]), j, "dlg|%s|%s" % [talk.id, j])  # 대사 일지 (JN9~JN11)
	talks.append("%s 대화 끝 %s — %s%s · %d분 (%d줄)" % [clock(int(talk_req["at"])), talk.id, talk.result,
		"" if talk.fail_code == "" else " " + talk.fail_code, n, talk.lines])
	if not trade.negotiating.is_empty():
		_negotiate_done()
	talk = null
	talk_req = {}


## 필이 말을 걺 (7.6) — 하루 사이(분 처리 전)에 부름. 돌려줌: "" = 대화 열림 / 그 밖 = 거절 bark·이유
func player_talk(id: String, dlg_override: String = "") -> String:
	var a: ActorState = actor(id)
	if a == null or a.is_event:
		return "없는 인물"
	if phil_busy() or a.talk_until > now:
		return "대화 중"
	if not near(id, "phil", "phil"):
		return "곁에 없음"
	var owner: ActorState = a
	if a.group_of != "" and actor(a.group_of) != null:
		owner = actor(a.group_of)  # 공동 구간 = 주관자 노드의 대화·시간 처리 (PT2)
	var r: Dictionary = owner.rows[owner.pc] if owner.pc >= 0 and owner.pc < owner.rows.size() else {}
	var act: String = str(r.get("action", "end"))
	var mode: String = str(Data.row("action", act).get("player_talk", "absorb"))
	var dlg: String = str(r.get("talk_id", "")) if dlg_override == "" else dlg_override
	if dlg == "" or mode == "block" or not Data.has_dialogue(dlg) or a.sleeping:
		var bark: String = busy_bark(a.id)
		log_event(a, "말 걸기 거절 (%s) — %s" % [act if dlg != "" else "talk_id 없음", bark])  # PT1
		return bark if bark != "" else "거절"
	var frozen: PackedStringArray = [owner.id]
	if groups.is_open(owner.id):
		for m: Variant in groups.groups[owner.id]["members"]:
			frozen.append(str(m))
	request_talk(owner, dlg, "player", "pause" if mode == "pause" else "absorb", frozen)
	_open_talk()
	return ""


## 거절 bark bk{nnn}_busy의 대사 (PT1 · ID4)
func busy_bark(id: String) -> String:
	var num: int = int(Data.row("character", id).get("sheet_num", 0))
	var bark: String = "bk%03d_busy" % num
	if not Data.has_dialogue(bark):
		return ""
	var rows: Array[Dictionary] = Data.dialogue(bark)
	return str(rows[0].get("text", "")) if not rows.is_empty() else ""


## 기준 행보다 아래 · 시각이 지난 ! 행 중 가장 아래 행으로 (TR11-1·TR11-2)
## 기준 행 = 지금 본 루틴 행, 처리 구간 중이면 트리거가 끊은 행
func _force_start(a: ActorState) -> void:
	if a.rows.is_empty():
		return
	var base: int = a.cut_row if a.in_handler() else a.pc
	var target: int = -1
	for i: int in range(maxi(base + 1, 0), a.first_on):
		var r: Dictionary = a.rows[i]
		if bool(r.get("start_force", false)) and int(r.get("start", 0)) <= now and not a.forced_done.has(i):
			target = i
	if target < 0 or target == a.forced_wait:
		return
	if a.in_handler():
		if a.handler_force:
			a.forced_wait = target  # TR11-4 force 처리 구간이 이김 — 끝나는 순간 시작
			log_event(a, "강제 시작 %s줄 대기 (force 처리 구간 중 · TR11-4)" % str(a.rows[target].get("_line", "?")))
			return
		# TR11-3 일반 처리 구간 → 버림, 그 트리거는 소모 (보류로 되돌리지 않음)
		log_event(a, "처리 구간 %s 버림 (강제 시작 TR11-3)" % (a.handler if a.handler != "" else "on_"))
		if not a.rp.is_empty() and groups.is_open(a.id):
			groups.cancel(a, "주관자 call 구간이 강제 시작에 버려짐 — TR12-5")
		a.handler = ""
		a.handler_prio = -1
		a.handler_force = false
		a.rp = {}
		a.cut_row = -1
		a.returning = {}
	start_forced(a, target, "지금 노드 중단 · 실패 아님 4.7")


func start_forced(a: ActorState, row: int, why: String) -> void:
	if a.group_of != "" or a.join_wait != "":
		groups.leave(a, "강제 시작 — TR12-3")
	log_event(a, "강제 시작 → %s줄 (%s)" % [str(a.rows[row].get("_line", "?")), why])
	a.moving = false
	a.sleeping = false
	a.busy_until = -1
	a.chase = ""
	a.pc = row
	a.phase = ActorState.Phase.FRESH
	a.skip_late = true
	a.forced_done[row] = true


func schedule_door(time: int, place: String, state: String) -> void:
	_scheduled.append({"time": time, "place": place, "state": state})


func _apply_scheduled() -> void:
	for s: Dictionary in _scheduled.duplicate():
		if int(s["time"]) <= now:
			world.write("door", str(s["place"]), str(s["state"]), "world")
			log_lines.append("%s 세계 %s → %s (예약)" % [clock(now), s["place"], s["state"]])
			_scheduled.erase(s)
			on_seal(str(s["place"]), false)


## 같은 장소(이동 중이면 같은 길)에 있는가 — me는 지금 상태, 나머지는 분 시작 기록
func near(a: String, b: String, me: String) -> bool:
	var x: ActorState = actor(a)
	var y: ActorState = actor(b)
	if x == null or y == null:
		return false
	var sx: Dictionary = x.public_state() if a == me else x.snap
	var sy: Dictionary = y.public_state() if b == me else y.snap
	if not bool(sx["shown"]) or not bool(sy["shown"]):
		return false
	if _spot(sx) == _spot(sy):
		return true
	# 길 위에서 끊겨 멈춘 사람(TR4-4) = 그 길과 위치로 잡힌 가까운 끝 장소 둘 다에서 곁
	var rx: String = str(sx.get("road", "")) if not bool(sx["moving"]) else ""
	var ry: String = str(sy.get("road", "")) if not bool(sy["moving"]) else ""
	return (rx != "" and (rx == _spot(sy) or str(sx["place"]) == _spot(sy))) or (ry != "" and (ry == _spot(sx) or str(sy["place"]) == _spot(sx)))


func _spot(s: Dictionary) -> String:
	if not bool(s["moving"]):
		return str(s["place"])
	var ends: PackedStringArray = [str(s["from"]), str(s["to"])]
	ends.sort()
	return "~" + "|".join(ends)


func _update_met() -> void:
	var groups: Dictionary[String, PackedStringArray] = {}
	var everyone: Array[ActorState] = actors.duplicate()
	everyone.append(phil)
	for a: ActorState in everyone:
		if a.is_event or not a.shown:
			continue
		var key: String = _spot(a.public_state())
		if not groups.has(key):
			groups[key] = PackedStringArray()
		groups[key].append(a.id)
	for key: String in groups:
		var ids: PackedStringArray = groups[key]
		for i: int in ids.size():
			for j: int in range(i + 1, ids.size()):
				var pair: String = "%s|%s" % ([ids[i], ids[j]] if ids[i] < ids[j] else [ids[j], ids[i]])
				world.met_today[pair] = true


## "HH:MM 인물 장소 @시트:줄" — 줄 = 그때 실행 중인 행 (하루 검증이 메모의 도착 시각과 맞춰 봄)
func record_arrival(a: ActorState) -> void:
	var line: String = str(a.rows[a.pc].get("_line", "-")) if a.pc >= 0 and a.pc < a.rows.size() else "-"
	arrivals.append("%s %s %s @%s:%s" % [clock(now), a.id, a.place, a.sheet if a.sheet != "" else "-", line])
	if a == phil and phil_mode == "player":
		rail.on_phil_arrive(a.place)


func log_event(a: ActorState, msg: String) -> void:
	log_lines.append("%s %s %s" % [clock(now), a.id, msg])


func warn(msg: String) -> void:
	var line: String = "%s %s" % [clock(now), msg]
	warnings.append(line)
	log_lines.append(line + " [경고]")


func error(msg: String) -> void:
	var line: String = "%s %s" % [clock(now), msg]
	errors.append(line)
	log_lines.append(line + " [오류]")


static func clock(m: int) -> String:
	return "%02d:%02d" % [m / 60, m % 60]


# ── 필 (player 모드 · G4a) — 플레이어 화면과 봇이 같은 입력 함수를 씀 ──

## 이번 분 필의 행동 진행 — 기다리기·잠·행동 끝 · 걸음 (플레이어 입력 자리 다음, NPC보다 먼저)
func _tick_phil() -> void:
	match phil.action:
		"wait":
			if now >= phil.busy_until:
				_phil_idle("기다리기 끝")
		"sleep":
			if now >= phil.busy_until:
				phil_wake_up()
		"act", "execute", "overhear":
			if now >= phil.busy_until:
				_phil_idle("행동 끝")
	if phil.sleeping:
		phil_sleep_total += 1
	if phil.mirror_of != "":
		return  # escort — GroupRunner.sync가 데려가는 사람과 같은 길로 (KY2)
	var was_moving: bool = phil.moving
	runner.advance_move(phil)
	if was_moving and not phil.moving:
		if phil.blocked != "":
			log_event(phil, "%s 앞에서 막힘 — 기다림 (RL4-1)" % phil.blocked)
			phil.blocked = ""
		rail.on_phil_stop()
		if phil.action in ["walk", "auto", "hurry"]:
			phil.action = "idle"


func _phil_idle(why: String) -> void:
	phil.action = "idle"
	phil.busy_until = -1
	log_event(phil, why)


## 지금 필이 조작을 받을 수 있는가 — "" = 됨
func phil_block() -> String:
	if talk != null or phil.talk_until > now:
		return "대화 중"
	if cut != null:
		return "컷신 중"
	if phil.mirror_of != "":
		return "데려가는 중"
	if phil.action in ["act", "execute"]:
		return "행동 중"
	if phil.action == "overhear" or not overhear.session.is_empty():
		return "엿듣는 중"
	if phil.sleeping:
		return "자는 중"
	return ""


## 걸어가기 (입력) — 레일 밖이 길에 있으면 문 앞에서 돌아섬 turn_back (RL4)
func phil_go(dest: String) -> String:
	_rec("go", [dest])
	var why: String = phil_block()
	if why == "":
		why = rail.move_block()
	if why != "":
		return why
	if dest == phil.place and not phil.moving:
		return "이미 여기"
	var p: PackedStringArray = travel.path(phil.place, dest)
	if p.size() < 2:
		return "길 없음"
	if not rail.path_ok(p):
		log_event(phil, "turn_back %s — 레일 %s 밖 (RL4)" % [dest, rail.where()])
		var bark: String = str(Data.row("player_action", "turn_back").get("bark", ""))
		if bark != "":
			phil_bark(bark)  # bk001_turn_back (2026-12-18 결정)
		return "turn_back"
	return phil_walk(dest, "walk")


## 기다리기 그만 (3D에서 이동 키를 누름 — 텍스트의 phil_go처럼 기다리기를 멈춤)
func phil_stop_wait() -> void:
	_rec("stop_wait", [])
	if phil.action == "wait":
		_phil_idle("기다리기 멈춤 — 걸음")


## 3D에서 필이 장소 경계를 넘음 (G5b · TL5 — 필은 실제로 걸으므로 이동 시간 없이 바로 도착) — "" = 넘음
## 레일 밖이면 turn_back + 혼잣말 (RL4 — 화면이 문턱에서 되돌림) · 조작을 받을 수 없거나 자동 이동·집중 모드면 거절
func phil_cross(dest: String) -> String:
	_rec("cross", [dest])
	var why: String = phil_block()
	if why == "":
		why = rail.move_block()
	if why == "" and phil.moving:
		why = "걷는 중"
	if why != "":
		return why
	if dest == phil.place or dest == "":
		return ""
	if not rail.path_ok(PackedStringArray([phil.place, dest])):
		log_event(phil, "turn_back %s — 레일 %s 밖 (RL4)" % [dest, rail.where()])
		var bark: String = str(Data.row("player_action", "turn_back").get("bark", ""))
		if bark != "":
			phil_bark(bark)
		return "turn_back"
	if phil.action == "wait":
		_phil_idle("기다리기 멈춤 — 걸음")
	phil.road = ""
	phil.place = dest
	log_event(phil, "3D → %s" % dest)
	record_arrival(phil)
	rail.on_phil_stop()
	return ""


## 걷기 시작 (레일 자동 이동·hurry·입력 공용 — 거르지 않음)
func phil_walk(dest: String, kind: String) -> String:
	if world.read_door(phil.place, "phil") == "sealed":
		return "봉인된 곳 (VH3)"
	var p: PackedStringArray = travel.path(phil.place, dest)
	if p.size() < 2:
		if dest != phil.place:
			warn("필 %s → %s 길 없음" % [phil.place, dest])
		return "길 없음"
	if phil.action == "wait":
		_phil_idle("기다리기 멈춤 — 걸음")
	runner.start_path(phil, p)
	phil.action = kind
	log_event(phil, "%s → %s" % [kind, dest])
	return ""


## 기다리기 (TS4 · RL6) — 앉을 곳(seat_)이 있는 장소에서 그 시각까지
func phil_wait(until: int) -> String:
	_rec("wait", [until])
	var why: String = phil_block()
	if why == "" and combat.active():
		why = "싸우는 중"
	if why != "":
		return why
	if phil.moving:
		return "걷는 중"
	var limit: int = rail.wait_limit()
	if limit == -1:
		return "기다릴 수 없음 (RL6)"
	if not _seats.has(phil.place):
		return "앉을 곳 없음 (TS4)"
	if limit >= 0:
		until = mini(until, limit)
	until = mini(until, day_end)
	if until <= now:
		return "이미 지난 시각"
	phil.action = "wait"
	phil.busy_until = until
	rail.note_action("wait")
	log_event(phil, "기다리기 → %s" % clock(until))
	return ""


## 잠 시간 창의 칸 = 깰 시각 목록 (SL3 · RL6 · FO6) — 빈 배열 = 잘 수 없음
func phil_sleep_choices() -> PackedInt32Array:
	return rail.sleep_choices(now, day_end)


## 잠 (SL) — until = 시간 창에서 고른 깰 시각 (-1 = 가장 긴 칸 · 봇·안전장치) · 화면은 고른 시각까지 한 번에 넘김 (SL4)
## forced(레일 hurry 안전장치) = 시간 창을 거르지 않음 — 칸이 없으면 day_end까지
func phil_sleep(until: int = -1, forced: bool = false) -> String:
	if not forced:
		_rec("sleep", [until])
		var why: String = phil_block()
		if why != "":
			return why
		if phil.moving:
			return "걷는 중"
	var choices: PackedInt32Array = phil_sleep_choices()
	if not forced and choices.is_empty():
		return "잘 수 없음 (RL6)"
	if until < 0 or forced:
		until = choices[choices.size() - 1] if not choices.is_empty() else day_end
	elif not choices.has(until):
		return "고를 수 없는 시각 (SL3)"
	phil.moving = false
	phil.sleeping = true
	phil.action = "sleep"
	phil.busy_until = mini(until, day_end)
	rail.note_action("sleep")
	log_event(phil, "잠 → %s%s" % [clock(phil.busy_until), " (안전장치)" if forced else ""])
	return ""


## 깨우기 — 고른 시각이 됨·안전장치·깨우는 사건만 (SL8). 플레이어의 [일어나기]는 없음 (SL5 · 2026-12-18 결정)
func phil_wake_up() -> String:
	if not phil.sleeping:
		return "깨어 있음"
	phil.sleeping = false
	_phil_idle("깨어남")
	return ""


## 상호작용 행동 (player_action interact) — 집중 모드 act: (FO1) · 효과는 시작할 때
func phil_act(id: String, target: String = "") -> String:
	_rec("act", [id, target])
	var row: Dictionary = Data.row("player_action", id)
	if row.is_empty():
		return "없는 행동"
	var why: String = phil_block()
	if why != "":
		return why
	if rail.act_hidden(row):
		return "레일 중에는 못 함 (RL6)"
	if not rail.act_ok(id):
		return "집중 모드 (FO1)"
	if not eval.test(str(row.get("cond_x", "")), "phil", target, "player_action:%s cond" % id):
		return "조건이 안 맞음"
	var gray: String = act_gray(row, target)
	if gray != "":
		if gray != "-":
			phil_bark(gray)
		return "회색"
	_do_act(row, target, "act")
	rail.note_action("act:" + id)
	return ""


## 회색 조건 (player_action locked_x) — "" = 아님 · "-" = 회색(혼잣말 없음) · 그 밖 = 혼잣말 bark id
func act_gray(row: Dictionary, target: String) -> String:
	for it: Variant in row.get("locked_x", []):
		var item: Array = it
		if eval.test(str(item[0]), "phil", target, "player_action:%s locked" % str(row.get("id", ""))):
			return str(item[1]) if str(item[1]) != "" else "-"
	return ""


## 행동 대상 후보 — item = 이 장소 바닥의 아이템 + 필의 소지품 (G6b) · character = 곁의 인물
## place = 바로 붙은 장소(그 문 앞) · container = 이 장소의 보관함 · none = [""]
func phil_act_targets(id: String) -> PackedStringArray:
	var row: Dictionary = Data.row("player_action", id)
	var out: PackedStringArray = []
	match str(row.get("target", "none")):
		"item":
			for it: Variant in items.on_ground(phil.place):
				out.append(str(it))
			for it: Variant in items.bag.get(phil.id, {}):
				if not out.has(str(it)):
					out.append(str(it))
		"character":
			out = people_near()
		"place":
			out.append_array(travel.neighbors(phil.place))  # 문 앞 = 바로 붙은 장소 (자기 방 문을 두드리지 않게)
		"container":
			for r: Dictionary in Data.sheet("container"):
				if str(r.get("place", "")) == phil.place:
					out.append(str(r["id"]))
		_:
			out.append("")
	return out


## 필의 상황 행동 (situation — 레일 late = execute · NPC execute) — 조작을 빼앗고 minutes 동안
func phil_execute(id: String) -> void:
	var row: Dictionary = Data.row("player_action", id)
	if row.is_empty():
		error("필 상황 행동 %s 없음" % id)
		return
	if phil.sleeping:
		phil.sleeping = false
	_do_act(row, "", "execute")
	if str(row.get("ends_loop", "none")) == "died":
		_end_now("died", row)  # 사고 사망 (LE3)


func _do_act(row: Dictionary, target: String, kind: String) -> void:
	var id: String = str(row["id"])
	Effects.apply_all(self, row.get("effect_x", []), "phil", target, "행동 %s" % id)
	var m: int = int(row.get("minutes", 0))
	log_event(phil, "%s %s%s · %d분" % ["행동" if kind == "act" else "상황 행동", id, "" if target == "" else " → " + target, m])
	for key: String in ["%s|%s" % [id, target], "%s|" % id]:
		world.acted_today[key] = true
	journal_add(now, phil.id, journal_text(str(row.get("journal", "")), target), "act|%s|%s" % [id, target])  # 필 혼자 한 일 (PA8 · JN8)
	match str(row.get("witness", "")):
		"always":
			saw_always(id, target)
		"stealth":
			trade.act_judge(id, target)  # 은신 판정 (WT3 — pick_witness_cost)
	if id == "wake_npc" and target != "":
		trade.react(target, "woken")  # WT11
	if m > 0:
		phil.moving = false
		phil.action = kind
		phil.busy_until = now + m


## 시끄러운 행동 — 같은 공간의 깨어 있는 NPC가 모두 봄 (WT1·WT8) · 자는 사람은 깸 (WT10)
func saw_always(id: String, target: String) -> void:
	for who: String in people_near():
		if str(Data.row("character", who).get("kind", "")) != "npc":
			continue
		if actor(who).sleeping:
			trade.react(who, "woken")
			continue
		world.saw_today["%s|%s|%s" % [who, id, target]] = true
		world.saw_today["%s|%s|" % [who, id]] = true


## 말 걸기 (입력) — 집중 모드면 talk:인물만 (FO1)
func phil_talk(id: String) -> String:
	_rec("talk", [id])
	if not rail.talk_ok(id):
		return "집중 모드 (FO1)"
	if phil.sleeping:
		return "자는 중"
	if combat.active():
		return "싸우는 중"
	var r: String = player_talk(id)
	if r == "":
		rail.note_action("talk:" + id)
	return r


## 레일이 시작하는 대화 (RL4-1 approach — 그 사람의 노드 talk_id와 상관없이 goal의 대화)
func rail_talk(owner: ActorState, dlg: String) -> void:
	if not Data.has_dialogue(dlg):
		error("레일 %s — 없는 대화 %s" % [rail.where(), dlg])
		return
	var head: ActorState = actor(owner.group_of) if owner.group_of != "" and actor(owner.group_of) != null else owner
	var frozen: PackedStringArray = [head.id]
	if groups.is_open(head.id):
		for m: Variant in groups.groups[head.id]["members"]:
			frozen.append(str(m))
	var r: Dictionary = head.rows[head.pc] if head.pc >= 0 and head.pc < head.rows.size() else {}
	var mode: String = str(Data.row("action", str(r.get("action", "end"))).get("player_talk", "absorb"))
	request_talk(head, dlg, "rail", "pause" if mode == "pause" else "absorb", frozen)
	_open_talk()


## 필 곁의 인물 (말 걸 수 있는 후보)
func people_near() -> PackedStringArray:
	var out: PackedStringArray = []
	for a: ActorState in actors:
		if not a.is_event and a.shown and near(a.id, "phil", "phil"):
			out.append(a.id)
	return out


func phil_bark(id: String) -> void:
	barks.append("%s %s — %s" % [clock(now), id, dialogue_text(id)])
	log_event(phil, "혼잣말 %s" % id)


## 대화·bark 첫 줄 대사
func dialogue_text(id: String) -> String:
	if not Data.has_dialogue(id):
		return ""
	var rows: Array[Dictionary] = Data.dialogue(id)
	return str(rows[0].get("text", "")) if not rows.is_empty() else ""


## 화면에 보일 상호작용 행동 (G4b 결정 4) — 조건이 참이고 대상이 곁에 있는 것 · 회색은 gray에 bark
## 잠은 따로(잠 버튼) · 죽음(ends_loop)은 G6 · 레일이 숨기는 것(RL6) 뺌 · spot까지 거리는 G5
func phil_actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if phil.moving:
		return out
	for row: Dictionary in Data.sheet("player_action"):
		var id: String = str(row["id"])
		if str(row.get("kind", "")) != "interact" or id == "sleep":
			continue
		if str(row.get("ends_loop", "none")) not in ["", "none"] or rail.act_hidden(row):
			continue
		if str(row.get("item", "")) != "" and items.count(phil.id, str(row["item"])) < 1:
			continue  # 필요 아이템 (소지품 [사용]에도 보임 PI2)
		for t: String in phil_act_targets(id):
			if not eval.test(str(row.get("cond_x", "")), "phil", t, "player_action:%s cond" % id):
				continue
			out.append({"id": id, "target": t, "name": str(row.get("name", id)), "minutes": int(row.get("minutes", 0)), "gray": act_gray(row, t)})
	return out


## 화면·봇이 보는 지금 할 수 있는 것
func phil_options() -> Dictionary:
	var moves: Array[Dictionary] = []
	for other: String in travel.neighbors(phil.place):
		moves.append({"place": other, "minutes": travel.leg_minutes(phil.place, other), "ok": rail.path_ok(PackedStringArray([phil.place, other]))})
	return {"block": phil_block(), "move_block": rail.move_block(), "moves": moves, "people": people_near(),
		"wait": rail.wait_limit(), "seat": _seats.has(phil.place), "sleep": rail.sleep_mode(), "sleep_choices": phil_sleep_choices(),
		"focus": rail.focus_list(), "hint": rail.hint(), "rail": rail.where()}


# ── 최종 스탯 (5.2 CB4 · G6b) ──

## 읽으면 최종값 = 기본값 + 장착 보너스 + 상태 보정(stat_mod) → stat.csv min~max로 자름
func stat(who: String, name: String) -> int:
	var n: int = int((world.stats.get(who, {}) as Dictionary).get(name, 0)) + items.bonus(who, name)
	if not _mod_guard:
		_mod_guard = true
		for m: Dictionary in Data.sheet("stat_mod"):
			for b: Variant in m.get("bonus_x", []):
				if str(b[0]) == name and eval.test(str(m.get("cond_x", "")), who, "", "stat_mod:%s" % str(m.get("id", ""))):
					n += int(b[1])
		_mod_guard = false
	var s: Dictionary = Data.row("stat", name)
	if s.has("min") and s.has("max"):
		n = clampi(n, int(s["min"]), int(s["max"]))
	return n


# ── 필의 아이템 조작 (5.4 PI · BX · G6b) — 모두 재실행 기록 (SV3) ──

func _item_block() -> String:
	var why: String = phil_block()
	if why != "":
		return why
	if phil.moving:
		return "걷는 중"
	if combat.active():
		return "싸우는 중"  # 소지품 화면은 전투 중 금지 (PI2)
	return ""


## 줍기 (PI1 · 0분) — 이 장소 바닥에서 · 가득 차면 줍지 않음
func phil_pickup(item: String) -> String:
	_rec("pickup", [item])
	var why: String = _item_block()
	if why != "":
		return why
	if not items.on_ground(phil.place).has(item):
		return "없음"
	if not items.fits(phil.id, {item: 1}):
		return "가방이 가득 참"
	var owner: String = items.ground_owner(phil.place, item)
	items.take_ground(phil.place, item)
	items.add(phil.id, item)
	log_event(phil, "줍기 %s" % item)
	for key: String in ["pickup|%s" % item, "pickup|"]:
		world.acted_today[key] = true
	if owner != "" and owner != phil.id:
		trade.steal_ground(owner, item)  # NPC가 내려놓은 것 = 훔치기 (G6c · 돈가방 털기)
	rail.note_action("pickup:" + item)
	return ""


## 버리기 (PI4 · 0분) — 발밑 (3D면 x·z · 텍스트면 i_entry) · 장착품이면 풀어서
func phil_drop(item: String, x: float = NAN, z: float = NAN) -> String:
	_rec("drop", [item] if is_nan(x) else [item, x, z])
	var why: String = _item_block()
	if why != "":
		return why
	if not items.remove(phil.id, item, 1):
		return "없음"
	items.put_ground(phil.place, item, 1, "", x, z)
	log_event(phil, "버리기 %s" % item)
	for key: String in ["drop|%s" % item, "drop|"]:
		world.acted_today[key] = true  # acted(drop, rookie_card) — 프랭크 넋 놓음 (G6c)
	return ""


## 장착·해제 (소지품 화면 — 시간 정지 중이라 0분)
func phil_equip(item: String) -> String:
	_rec("equip", [item])
	var why: String = _item_block()
	if why == "":
		why = items.equip(phil.id, item)
	if why == "":
		log_event(phil, "장착 %s" % item)
	return "없음" if why == "no_item" else why


func phil_unequip(item: String) -> String:
	_rec("unequip", [item])
	var why: String = _item_block()
	if why == "":
		why = items.unequip(phil.id, item)
	if why == "":
		log_event(phil, "장착 해제 %s" % item)
	return "없음" if why == "no_item" else why


## 사용 (PI3) — use_effect를 필에게 (mem도 됨) · 1개 소모 · use_minutes 동안 행동 중
func phil_use(item: String) -> String:
	_rec("use", [item])
	var info: Dictionary = Items.info(item)
	if (info.get("use_effect_x", []) as Array).is_empty():
		return "사용할 수 없음"
	var why: String = _item_block()
	if why != "":
		return why
	if rail.focus_active():
		return "집중 모드 (FO1)"
	if not items.remove(phil.id, item, 1):
		return "없음"
	Effects.apply_all(self, info["use_effect_x"], "phil", "", "아이템 사용 %s" % item)
	var m: int = int(info.get("use_minutes", 0))
	log_event(phil, "사용 %s · %d분" % [item, m])
	for key: String in ["use|%s" % item, "use|"]:
		world.acted_today[key] = true
	rail.note_action("use:" + item)
	if m > 0:
		phil.action = "act"
		phil.busy_until = now + m
	return ""


## 보관함에 손이 닿는가 (BX6) — 같은 장소 · **판단(G6b)**: 차(vehicle) 안 보관함은 바로 붙은 장소에서도, 차 문이 열려 있으면 (트렁크처럼 — npc_011 브루스가 차 밖에서 돈가방 칸을 씀)
func box_near(box: String, place: String, reader: String) -> bool:
	var at: String = str(Data.row("container", box).get("place", ""))
	if at == place:
		return true
	if str(Data.row("place", at).get("kind", "")) != "vehicle" or not travel.neighbors(at).has(place):
		return false
	return world.read_door(at, reader) == "open"


## 보관함을 지금 다룰 수 있는가 — "" = 됨 (BX1·BX7·BX9)
func box_block(box: String) -> String:
	var row: Dictionary = Data.row("container", box)
	if row.is_empty():
		return "없는 보관함"
	if not box_near(box, phil.place, phil.id):
		return "멀리 있음"
	if world.doors.get(box, "open") != "open":  # 주인이 봐도 열 수 있음 — 꺼내기·넣기가 훔치기 판정 (BX9 · G6c)
		return "잠김"
	return ""


## 잠긴 보관함 열기 (BX8·PB2) — key = 열쇠(0분) · pick = 자물쇠 따기(최종 손재주 ≥ lock_level · pick_minutes) · code = 비밀번호(box_minutes)
func phil_box_unlock(box: String, how: String) -> String:
	_rec("box_unlock", [box, how])
	var why: String = _item_block()
	if why != "":
		return why
	var row: Dictionary = Data.row("container", box)
	if row.is_empty() or not box_near(box, phil.place, phil.id):
		return "멀리 있음"
	if world.doors.get(box, "open") == "open":
		return ""
	var code: String = str(row.get("unlock_cond_x", ""))
	var m: int = 0
	match how:
		"key":
			if code != "" or not items.has_key(phil.id, box):
				return "열쇠 없음"
		"pick":
			if code != "" or not row.has("lock_level"):
				return "딸 수 없음"
			if stat(phil.id, "dexterity") < int(row["lock_level"]):
				return "손재주 부족"
			m = Data.cfg_int("pick_minutes")
		"code":
			if code == "":
				return "비밀번호 자물쇠가 아님"
			if not eval.test(code, "phil", box, "container:%s unlock_cond" % box):
				return "비밀번호를 모름"
			m = Data.cfg_int("box_minutes")
		_:
			return "모르는 방법"
	world.write("door", box, "open", phil.id)
	log_event(phil, "보관함 %s 열기 (%s) · %d분" % [box, how, m])
	if how == "pick":
		trade.act_judge("pick_lock", box)  # 자물쇠 따기 목격 (WT3)
	rail.note_action("box_unlock:" + box)
	if m > 0:
		phil.action = "act"
		phil.busy_until = now + m
	return ""


## 보관함 꺼내기·넣기 확정 (BX7) — take·put = {아이템: 개수} · box_minutes 동안 행동 중
## 칸이 넘치면 안 됨 · no_keep은 persist에 못 넣음 (PB6) · persist에서 꺼낸 것은 BM5용으로 기억
func phil_box_move(box: String, take: Dictionary, put: Dictionary) -> String:
	_rec("box_move", [box, take.duplicate(), put.duplicate()])
	var why: String = _item_block()
	if why == "":
		why = box_block(box)
	if why != "":
		return why
	var persist: bool = Items.is_persist(box)
	var delta_phil: Dictionary = {}
	var delta_box: Dictionary = {}
	for it: Variant in take:
		if items.count(box, str(it)) < int(take[it]):
			return "보관함에 없음"
		delta_phil[it] = int(delta_phil.get(it, 0)) + int(take[it])
		delta_box[it] = int(delta_box.get(it, 0)) - int(take[it])
	for it: Variant in put:
		if items.count(phil.id, str(it)) < int(put[it]):
			return "소지품에 없음"
		if persist and bool(Items.info(str(it)).get("no_keep", false)):
			return "넣을 수 없음"
		delta_phil[it] = int(delta_phil.get(it, 0)) - int(put[it])
		delta_box[it] = int(delta_box.get(it, 0)) + int(put[it])
	if not items.fits(phil.id, delta_phil):
		return "가방이 가득 참"
	if not items.fits(box, delta_box):
		return "보관함이 가득 참"
	for it: Variant in put:
		items.remove(phil.id, str(it), int(put[it]))  # 장착품이면 풀어서 (XC8)
		items.add(box, str(it), int(put[it]))
		if persist and items.from_keep.has(it):
			items.from_keep[it] = maxi(0, int(items.from_keep[it]) - int(put[it]))
	trade.box_judge(box, take, put)  # 주인이 보는 앞 = 훔치기 · 다른 목격자 (BX9 · 옮기기 전 수량으로)
	for it: Variant in take:
		items.remove(box, str(it), int(take[it]))
		items.add(phil.id, str(it), int(take[it]))
		if persist:
			items.from_keep[it] = int(items.from_keep.get(it, 0)) + int(take[it])
	var m: int = Data.cfg_int("box_minutes")
	log_event(phil, "보관함 %s — 꺼냄 %s · 넣음 %s · %d분" % [box, str(take), str(put), m])
	rail.note_action("box:" + box)
	if m > 0:
		phil.action = "act"
		phil.busy_until = now + m
	return ""


# ── 거래·훔치기 (5.4 XC·TD·SH·ST · G6c) — 교환 화면이 확정할 때 부름 · 재실행 기록 ──

## 거래 화면을 열 수 있는가 — "" = 됨 · 신뢰가 낮으면 거절 bark (TD6) · 그 밖 = 이유
func trade_open(npc: String) -> String:
	var why: String = trade.target_block(npc, false)
	if why != "":
		return why
	if trade.trade_refused(npc):
		var bark: String = busy_bark(npc)
		log_event(phil, "거래 거절 %s (신뢰 %d < %d)" % [npc, world.rel_get(npc, phil.id, "trust"), Data.cfg_int("trade_trust_min")])
		return bark if bark != "" else "거절"
	return ""


## 거래 확정 (TD·PI5) — moves = [{item, n, dir: buy | sell | gift, shop}]
func phil_trade(npc: String, moves: Array) -> String:
	_rec("trade", [npc, moves.duplicate(true)])
	var why: String = trade_open(npc)
	if why == "":
		why = trade.do_trade(npc, moves)
	if why == "":
		rail.note_action("trade:" + npc)
	return why


## 훔치기·몰래 넣기 확정 (ST) — take = NPC에게서 · slip = 필에게서 {아이템: 개수}
func phil_steal(npc: String, take: Dictionary, slip: Dictionary) -> String:
	_rec("steal", [npc, take.duplicate(), slip.duplicate()])
	var why: String = trade.target_block(npc, true)
	if why == "":
		why = trade.do_steal(npc, take, slip)
	if why == "":
		rail.note_action("steal:" + npc)
	return why


## 영업 외 협상 (SH9) — 상점 closed_talk 대화를 그 판매자와 엶 · 끝나면 _negotiate_done
func phil_negotiate(npc: String, shop: String) -> String:
	_rec("negotiate", [npc, shop])
	var why: String = trade.target_block(npc, false)
	if why != "":
		return why
	var s: Dictionary = Data.row("shop", shop)
	if s.is_empty() or not (s.get("seller", []) as Array).has(npc):
		return "판매자가 아님"
	var dlg: String = str(s.get("closed_talk", ""))
	if dlg == "":
		return "협상할 수 없음"
	for x: Dictionary in trade.shops_of(npc):
		if str(x["id"]) == shop and bool(x["open"]):
			return "영업 중"
	trade.negotiating = {"npc": npc, "shop": shop}
	trade.negotiated = {}
	var r: String = player_talk(npc, dlg)
	if r != "":
		trade.negotiating = {}
	return r


## 협상 대화가 끝남 (SH10·SH14) — 성공 = 상점 cond가 참이 됨 (판매자 자리는 따지지 않음 — 가게 밖이면 트리거가 데려감)
func _negotiate_done() -> void:
	var n: Dictionary = trade.negotiating
	trade.negotiating = {}
	var shop: String = str(n["shop"])
	var ok: bool = eval.test(str(Data.row("shop", shop).get("cond_x", "")), "", "", "shop:%s cond" % shop)
	if not ok:
		for key: String in ["trade_closed|%s" % n["npc"], "trade_closed|"]:
			world.acted_today[key] = true
	trade.negotiated = {"npc": n["npc"], "shop": shop, "ok": ok}
	log_event(phil, "협상 %s · %s — %s" % [n["npc"], shop, "성공" if ok else "실패"])


# ── 일지 (4.13 JN · G6e) ──

## 일지 한 줄 — 시각 = 노드·대화 시작 (JN2·JN11) · key가 같으면 한 루프에 한 번 (JN5·JN13) · 플레이어 모드에서만 (대역 필은 안 씀)
func journal_add(time: int, who: String, text: String, key: String) -> void:
	if text == "" or _journal_keys.has(key) or phil_mode != "player":
		return
	_journal_keys[key] = true
	journal_today.append({"time": time, "place": phil.place, "who": who, "text": text})


## 시간 순 (JN2 — 같은 시각은 기록한 순서)
static func journal_sorted(list: Array[Dictionary]) -> Array[Dictionary]:
	var idx: Array = range(list.size())
	idx.sort_custom(func(x: int, y: int) -> bool: return int(list[x]["time"]) < int(list[y]["time"]) or (int(list[x]["time"]) == int(list[y]["time"]) and x < y))
	var out: Array[Dictionary] = []
	for i: int in idx:
		out.append(list[i])
	return out


## {target} → 이름 (행동 행의 journal "{target}를 때렸다")
func journal_text(text: String, target: String) -> String:
	if target == "":
		return text
	var n: String = str(Data.row("character", target).get("name", ""))
	if n == "":
		n = str(Data.row("item", target).get("name", Data.row("place", target).get("name", target)))
	return text.replace("{target}", n)


## 필과 같은 공간인가 (RM9 · 지금 상태 · 같은 길 포함)
func same_space(id: String) -> bool:
	var a: ActorState = actor(id)
	if a == null:
		return false
	var sa: Dictionary = a.public_state()
	var sp: Dictionary = phil.public_state()
	return bool(sa["shown"]) and bool(sp["shown"]) and _spot(sa) == _spot(sp)


## 분 처리 끝 — 일지 칸이 있는 노드를 필과 같은 공간에서 진행 중이면 표시 (JN1 "한 번이라도")
func _journal_watch() -> void:
	if phil_mode != "player":
		return
	for a: ActorState in actors:
		if a.phase != ActorState.Phase.RUNNING or a.pc < 0 or a.pc >= a.rows.size():
			continue
		if str(a.rows[a.pc].get("journal", "")) != "" and same_space(a.id):
			a.jn_seen = "%d|%d" % [a.pc, a.began]


# ── 엿듣기 (7.2 · OH · G6e) — 재실행 기록 ──

## 그래픽 노블 엿듣기에 들어감 — "" = 열림 (읽는 동안 시간 정지) · "들킴" = 끊김 (OH6)
func phil_overhear(owner: String) -> String:
	_rec("overhear", [owner])
	var why: String = phil_block()
	if why == "" and phil.moving:
		why = "걷는 중"
	if why == "" and combat.active():
		why = "싸우는 중"
	if why == "" and rail.focus_active():
		why = "집중 모드 (FO1)"
	if why != "":
		return why
	return overhear.enter(owner)


## 그래픽 노블에서 나옴 — n줄 읽음 · 읽은 만큼 필이 엿듣는 중으로 묶임 (화면이 그 분들을 한 번에 넘김) · 끼어들기면 바로 말 걸기 (DC6)
func phil_overhear_done(n: int, interject: bool = false) -> String:
	_rec("overhear_done", [n, interject])
	if overhear.session.is_empty():
		return "엿듣는 중이 아님"
	var owner: String = str(overhear.session["owner"])
	var minutes: int = overhear.done(n, interject)
	if interject:
		return player_talk(owner)
	if minutes > 0:
		phil.action = "overhear"
		phil.busy_until = now + minutes
	return ""


# ── 전투·죽음 (5.2 CB · 6.1 LE3·SD · G6d) — 재실행 기록 ──

## 타격 (punch·shove — strike) — 맞히면 효과·피해 → 맞은 반응 (CB1)
func phil_strike(id: String, target: String) -> String:
	_rec("strike", [id, target])
	var why: String = phil_block()
	if why == "" and phil.moving:
		why = "걷는 중"
	if why == "" and phil.sleeping:
		why = "자는 중"
	if why == "" and rail.focus_active():
		why = "집중 모드 (FO1)"
	if why != "":
		return why
	return combat.strike(id, target)


## 전투 한 합 (CB3) — attack · guard · dodge · idle
func phil_combat(choice: String) -> String:
	_rec("combat", [choice])
	return combat.phil_round(choice)


## 화면에 보일 타격 — 곁의 인물(NPC·동물) × strike 행 (cond = 효과가 있는가 PA4)
func phil_strikes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if phil.moving or phil.sleeping:
		return out
	for row: Dictionary in Data.sheet("player_action"):
		if str(row.get("kind", "")) != "strike":
			continue
		for t: String in people_near():
			if str(Data.row("character", t).get("kind", "")) not in ["npc", "animal"]:
				continue
			if eval.test(str(row.get("cond_x", "")), "phil", t, "player_action:%s cond" % row["id"]):
				out.append({"id": str(row["id"]), "target": t, "name": str(row.get("name", row["id"]))})
	return out


## 스스로 고르는 끝 (SD1~SD4) — interact + ends_loop suicide · cond·item이 맞을 때만 보임 (SD3)
func phil_end_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in Data.sheet("player_action"):
		if str(row.get("kind", "")) != "interact" or str(row.get("ends_loop", "none")) != "suicide":
			continue
		if str(row.get("item", "")) != "" and items.count(phil.id, str(row["item"])) < 1:
			continue
		if eval.test(str(row.get("cond_x", "")), "phil", "", "player_action:%s cond" % row["id"]):
			out.append({"id": str(row["id"]), "name": str(row.get("name", row["id"]))})
	return out


## 스스로 죽음 확정 (확인 창 뒤 · SD2) — 그 자리에서 하루가 끝남 (LE3·SD6)
func phil_end(id: String) -> String:
	_rec("end", [id])
	var why: String = phil_block()
	if why == "" and phil.moving:
		why = "걷는 중"
	if why != "":
		return why
	var ok: bool = false
	for o: Dictionary in phil_end_options():
		ok = ok or str(o["id"]) == id
	if not ok:
		return "할 수 없음"
	_end_now("suicide", Data.row("player_action", id))
	return ""


func _end_now(reason: String, row: Dictionary) -> void:
	if end_reason != "":
		return
	end_reason = reason
	combat.stop()
	log_event(phil, "하루가 끝남 — %s (%s)" % [reason, str(row.get("id", ""))])
	if reason == "suicide":
		journal_add(now, phil.id, str(row.get("journal", "")), "end")  # SD7 — 끝난 루프의 마지막 줄 (사고 사망은 상황 행동이 이미 씀)
	world.acted_today["%s|" % str(row.get("id", ""))] = true


# ── 차 컷신 (VH4) ──

## 봉인·해제 — 필이 그 안에 있으면 {차 id}_leave · _return
func on_seal(place: String, sealed: bool) -> void:
	if phil_mode != "player" or phil.place != place or phil.moving:
		return
	play_cut("%s_%s" % [place, "leave" if sealed else "return"])


func play_cut(id: String) -> void:
	_rec("cut", [id])
	if not Data.has_cutscene(id):
		return
	cuts.append("%s 컷신 %s" % [clock(now), id])
	log_event(phil, "컷신 %s" % id)
	var runner_cut: DialogueRunner = DialogueRunner.new(self, id, "", true)
	if talk_auto:
		runner_cut.run_through()  # 자동 모드 — 흐름만 확인
		runner_cut.sim = null
	else:
		cut = runner_cut


func finish_cut() -> void:
	if cut != null:
		_rec("cut_done", [])
		cut.sim = null
	cut = null


# ── 재실행 기록 (SV3 · G6a) — 화면이 넣은 필 입력만 남기고, 06:00부터 같은 순서로 다시 넣어 같은 세상을 만듦 ──

func _rec(f: String, a: Array) -> void:
	if _in_step or replaying or phil_mode != "player":
		return  # 분 처리 안(봇·레일 안전장치·자동 대화)은 재현 때 저절로 다시 일어남
	replay_log.append({"s": step_count, "f": f, "a": a})


## 화면이 미리 깨움 (잠 SL4 — 고른 시각이 되면 그 분 처리 전에) · 기록에 남김
func phil_wake_due() -> bool:
	if phil.sleeping and phil.action == "sleep" and now >= phil.busy_until:
		_rec("wake", [])
		phil_wake_up()
		return true
	return false


## 기록을 처음부터 다시 넣음 — steps = 저장 때 step_count (마지막 입력 뒤 분 처리까지) · 돌려줌 "" = 됨
## 대화는 기록된 선택지 번호대로 끝까지 돌리고 닫음 (화면이 닫을 때와 같은 자리) · 컷신은 흐름만 돌리고 닫음
func replay(log: Array, steps: int) -> String:
	replaying = true
	var why: String = ""
	for e: Variant in log:
		var d: Dictionary = e
		why = _replay_steps(int(d["s"]))
		if why != "":
			break
		_replay_apply(d)
	if why == "":
		why = _replay_steps(steps)
	replay_log.assign(log)
	replaying = false
	return why


func _replay_steps(target: int) -> String:
	while step_count < target:
		var before: int = step_count
		var going: bool = step()
		bookmark_req = ""  # 봇의 요청은 기록된 입력으로 다시 들어옴
		if step_count == before:
			return "재현 막힘 — %s %d번째 분 처리에서 %s" % [clock(now), step_count, "대화·컷신이 열려 있음" if going else "하루 끝"]
	return ""


func _replay_apply(d: Dictionary) -> void:
	var a: Array = d["a"]
	match str(d["f"]):
		"go":
			phil_go(str(a[0]))
		"stop_wait":
			phil_stop_wait()
		"cross":
			phil_cross(str(a[0]))
		"wait":
			phil_wait(int(a[0]))
		"sleep":
			phil_sleep(int(a[0]))
		"wake":
			phil_wake_due()
		"act":
			phil_act(str(a[0]), str(a[1]))
		"talk":
			phil_talk(str(a[0]))
		"talk_done":
			if talk != null:
				var path: Array = Array(a[0])
				talk.run_through(func(_menu: Array) -> int: return int(path.pop_front()) if not path.is_empty() else talk.first_open())
				finish_talk()
		"cut":
			play_cut(str(a[0]))
		"cut_done":
			if cut != null:
				cut.run_through()
				finish_cut()
		"bookmark_save":
			bookmark_save()
		"pickup":
			phil_pickup(str(a[0]))
		"drop":
			phil_drop(str(a[0]), float(a[1]) if a.size() > 2 else NAN, float(a[2]) if a.size() > 2 else NAN)
		"equip":
			phil_equip(str(a[0]))
		"unequip":
			phil_unequip(str(a[0]))
		"use":
			phil_use(str(a[0]))
		"box_unlock":
			phil_box_unlock(str(a[0]), str(a[1]))
		"box_move":
			phil_box_move(str(a[0]), a[1], a[2])
		"trade":
			phil_trade(str(a[0]), a[1])
		"steal":
			phil_steal(str(a[0]), a[1], a[2])
		"negotiate":
			phil_negotiate(str(a[0]), str(a[1]))
		"overhear":
			phil_overhear(str(a[0]))
		"overhear_done":
			phil_overhear_done(int(a[0]), bool(a[1]))
		"strike":
			phil_strike(str(a[0]), str(a[1]))
		"combat":
			phil_combat(str(a[0]))
		"end":
			phil_end(str(a[0]))
		"rewind":
			rewind_to(GameState.from_dict(a[0]))
		_:
			error("재실행 기록 — 모르는 입력 %s" % str(d["f"]))


## 세상 요약 (SV3 재현 검사 · G6a ⭐3) — 저장 때 값과 불러온 뒤 값이 같아야 함
func digest() -> String:
	var parts: PackedStringArray = ["%d|%d" % [now, step_count]]
	for a: ActorState in [phil] + actors:
		parts.append("%s:%s:%s:%d:%s:%d:%d:%s:%s" % [a.id, a.place, a.action, a.pc, a.moving, a.busy_until, a.talk_until, a.sleeping, a.road])
	parts.append(JSON.stringify(JSON.from_native(world.vars), "", true))
	parts.append(JSON.stringify(JSON.from_native(world.mem), "", true))
	parts.append(JSON.stringify(JSON.from_native(world.doors), "", true))
	parts.append(JSON.stringify(JSON.from_native(world.stats), "", true))
	parts.append(JSON.stringify(JSON.from_native(items.to_dict()), "", true))
	parts.append(JSON.stringify(JSON.from_native(trade.to_dict()), "", true))
	parts.append(JSON.stringify(JSON.from_native(combat.to_dict()), "", true) + end_reason)
	parts.append(JSON.stringify(JSON.from_native(overhear.to_dict()), "", true) + str(journal_today.size()))
	parts.append(JSON.stringify(JSON.from_native(world.rels), "", true))
	parts.append(rail.where())
	return "|".join(parts).md5_text()


# ── 기상 반응 (6.3 WK1 · G6a-2 — 단계 5 해금 BM12이 여기 있음) ──

## 하루 시작 — 06:00 필의 반응 mo001_wake를 대화로 엶 (시간 안 흐름 · 말하는 줄이 없으면 안 엶)
## 화면은 _start_day에서 · 봇·자동은 run_day 첫머리에서 · 책갈피 재현도 같은 자리
func begin_day() -> void:
	if _begun or phil_mode != "player":
		return
	_begun = true
	if not Data.has_dialogue("mo001_wake"):
		return
	var peek: DialogueRunner = DialogueRunner.new(self, "mo001_wake", "phil")
	peek.quiet = true  # 미리 보기 — 기억·효과를 남기지 않음
	var spoken: int = 0
	for _guard: int in 200:
		var st: Dictionary = peek.step()
		var kind: String = str(st.get("kind", ""))
		if kind == "line" and str(st.get("text", "")) != "":
			spoken += 1
		elif kind == "menu":
			peek.choose(peek.first_open())
		elif kind != "line":
			break
	peek.sim = null
	if spoken == 0:
		return  # 말 없는 줄(깨어나는 동작만 — 대사 비우면 침묵)뿐이면 창을 열지 않음 · 동작은 3D 연출 몫
	talk_req = {"owner": "phil", "dlg": "mo001_wake", "kind": "wake", "mode": "absorb", "frozen": PackedStringArray(), "at": now}
	_open_talk()


# ── 책갈피 (6.4 BM · G6a-2) ──

const BODY_STATS: PackedStringArray = ["health", "drunk", "fatigue", "money", "alert"]  # BM4 — 그날 몸의 상태 (책갈피 순간 값)


## 책갈피에 저장하는 입력 (BM15 그날 변수 bookmark_saved · 집중 모드 bookmark_save FO3) — 책갈피 내용은 화면·봇 쪽(Bookmarks.make)이 만듦
func bookmark_save() -> void:
	_rec("bookmark_save", [])
	world.vars["bookmark_saved"] = true
	rail.note_action("bookmark_save")
	log_event(phil, "책갈피 저장")


## 되감기 (BM4) — 책갈피 순간까지 다시 산 세상에, 필의 기억·루프·스탯 기본값은 지금 값을 얹음
## 세상(인물·변수·문)과 필 몸의 상태(BODY_STATS)는 책갈피 순간 그대로 · 레일은 바뀐 기억으로 다시 켬
func rewind_to(g: GameState) -> void:
	_rec("rewind", [g.to_dict()])
	# JN15 — 재현 구간은 일지에 남기지 않음 · 첫 줄 고정 문구 → 그 뒤는 불러온 순간부터 (재현 구간 일지는 몽타주로)
	journal_replayed = journal_sorted(journal_today)
	journal_today.clear()
	_journal_keys.clear()
	if phil_mode == "player":
		journal_today.append({"time": now, "place": phil.place, "who": phil.id, "text": "기억을 따라 %s까지 같은 하루를 보냈다" % clock(now)})
	game = g
	loop = g.loop
	world.mem.clear()
	for k: String in g.mem:
		world.mem[k] = g.mem[k]
	world.talked_ever = g.talked_ever.duplicate()
	world.chosen_ever = g.chosen_ever.duplicate()
	var st: Dictionary = world.stats.get("phil", {})
	for k: Variant in g.phil_stats:
		if not BODY_STATS.has(str(k)):
			st[k] = g.phil_stats[k]
	# persist 보관함 = 지금 값 · 그 순간 거기서 꺼내 들고 있던 것은 소지품에서 뺌 (BM4·BM5 복제 방지)
	for box: Variant in g.boxes:
		items.bag[str(box)] = (g.boxes[box] as Dictionary).duplicate()
	for it: Variant in items.from_keep.keys():
		var n: int = mini(int(items.from_keep[it]), items.count(phil.id, str(it)))
		if n > 0:
			items.remove(phil.id, str(it), n)
			log_event(phil, "되감기 — 금고에서 꺼낸 %s %d개는 금고에 (BM5)" % [str(it), n])
	items.from_keep.clear()
	last_end = g.last_end
	stage_at_start = world.mem.get("rail_stage")
	world.begin_minute()  # 조건식은 분 시작 기록을 읽음 — 바뀐 기억이 바로 보이게 (분 처리 사이라 다른 기록에는 영향 없음)
	rail.sim = null
	rail = RailRunner.new(self)
	rail.start_after_rewind()
	log_event(phil, "되감기 — 루프 %d (%s)" % [loop, rail.where()])


## 대화 중 책갈피 (BM9) — 다시 연 대화를 고른 경로대로 그 메뉴(또는 끝)까지 진행
func talk_restore(path: Array) -> void:
	if talk == null:
		return
	var left: Array = path.duplicate()
	for _guard: int in 500:
		var s: Dictionary = talk.step()
		match str(s.get("kind", "")):
			"menu":
				if left.is_empty():
					return
				talk.choose(int(left.pop_front()))
			"end":
				return
