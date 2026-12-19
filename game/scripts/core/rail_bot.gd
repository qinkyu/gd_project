class_name RailBot
extends RefCounted
## 레일 봇 시험의 필 역할 (system RL14-3) — 매분 Sim.phil_bot으로 불려 플레이어와 같은 입력 함수(phil_*)를 씀
## idle  = 아무것도 안 함 · 집중 모드에서는 허용 버튼만 누름 (합격 기준: 이 봇으로 모든 단계가 끝까지 감)
## ideal = 목표를 바로 이룸 — 걸어갈 곳이면 걸어가고 · 기다릴 수 있으면 기다리고 · 잘 구간이면 침대로 가서 잠
## wander = 계속 레일 밖으로 나가려 함 (10분마다 레일 밖 이웃 장소로 걸음 → turn_back 확인) · 그 밖은 idle과 같음 (G4b)
## chaos = 시험 목록대로 일을 일으킴 (RL14-3·RL14-4 형식 inject — G6g) · 집중 모드는 idle처럼 누름 · `seed`가 있으면 틈틈이 아무 입력이나
##   inject: `kill@HH:MM`(추락사 died) · `end@HH:MM`(고를 수 있는 첫 스스로 죽음) · `save@HH:MM`·`load@HH:MM`(책갈피 — run_day 처리기로) · `absent:인물`(하루 내내 안 보임 — "NPC 없음") · `release`(출시판 RL13 — 막히면 넘어감)
##   아무 입력: 분마다 (seed, 분)으로 정한 난수 → 같은 시드면 같은 하루 · 되감기 재현도 같은 입력 (BM 재현 확인)
## 대화 선택 (choose — Sim.talk_choose): idle = 고를 수 있는 첫 선택지 · ideal = 고를 수 있는 마지막 선택지 (단계 5·6 낸시 *classmate → *yes)
## 책갈피 (G6a-2): 집중 모드 bookmark_save·bookmark_load면 Sim.bookmark_req만 남김 → run_day가 분 처리 사이에 처리

var kind: String = "idle"
var log: PackedStringArray = []  # 봇이 한 입력 "HH:MM 입력 → 결과"
var turn_backs: int = 0  # wander — 돌아선 횟수
var _next_try: int = -1
var seed: int = -1  # chaos — 아무 입력 시드 (-1 = 안 함)
var injects: Array[Dictionary] = []  # chaos — {what, at, arg}
var absent: PackedStringArray = []
var release: bool = false  # chaos inject `release` — 출시판처럼 막히면 넘어감 (RL13 skip_stuck)
var counts: Dictionary = {}  # chaos — 입력 종류별 "시도/됨"
const CHAOS_CHOICES: PackedStringArray = ["attack", "guard", "dodge", "idle", "flee"]


func _init(bot_kind: String = "idle", inject: PackedStringArray = [], chaos_seed: int = -1) -> void:
	kind = bot_kind
	seed = chaos_seed
	for t: String in inject:
		if t.begins_with("absent:"):
			absent.append(t.substr(7))
		elif t == "release":
			release = true
		elif t.contains("@"):
			var hm: PackedStringArray = t.get_slice("@", 1).split(":")
			injects.append({"what": t.get_slice("@", 0), "at": int(hm[0]) * 60 + int(hm[1])})


func choose(menu: Array) -> int:
	if kind == "chaos" and seed >= 0:
		var ok: Array[int] = []
		for i: int in menu.size():
			if not bool((menu[i] as Dictionary)["gray"]):
				ok.append(i)
		return -1 if ok.is_empty() else ok[_rng_n(menu.size()) % ok.size()]  # 선택지도 시드로
	var pick: int = -1
	for i: int in menu.size():
		if not bool((menu[i] as Dictionary)["gray"]):
			pick = i
			if kind != "ideal":
				return i
	return pick


func act(sim: Sim) -> void:
	if kind == "chaos":
		_inject(sim)
		if sim.end_reason != "":
			return
	if sim.phil_block() != "" and not sim.phil.sleeping:
		if kind == "chaos" and seed >= 0 and sim.combat.active():
			_chaos_fight(sim)
		return
	var focus: PackedStringArray = sim.rail.focus_list()
	if not focus.is_empty():
		if sim.rail.focus_waiting():
			_press(sim, focus)
		return
	if kind == "ideal":
		_ideal(sim)
	elif kind == "wander":
		_wander(sim)
	elif kind == "chaos" and seed >= 0:
		_chaos(sim)


# ── chaos (G6g) ──

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _rng_at: int = -999


## 분마다 (seed, 분)으로 다시 정함 — 되감기 재현 때도 같은 분에 같은 수
func _rng_for(now: int) -> void:
	if _rng_at != now:
		_rng_at = now
		_rng.seed = hash([seed, now])


func _rng_n(n: int) -> int:
	return _rng.randi() % maxi(1, n)


func _inject(sim: Sim) -> void:
	sim.rail.skip_stuck = sim.rail.skip_stuck or release
	for id: String in absent:
		var a: ActorState = sim.actor(id)
		if a != null and a.shown:
			a.shown = false  # 하루 내내 안 보임 — 곁·말 걸기·gate 판정에서 빠짐
	for inj: Dictionary in injects:
		if int(inj["at"]) != sim.now or bool(inj.get("done", false)):
			continue
		inj["done"] = true
		match str(inj["what"]):
			"kill":
				sim.phil_execute("fall_death")
				_note(sim, "kill", "")
			"end":
				var opts: Array[Dictionary] = sim.phil_end_options()
				_note(sim, "end", "고를 끝 없음" if opts.is_empty() else sim.phil_end(str(opts[0]["id"])))
			"save", "load":
				sim.bookmark_req = str(inj["what"])
				_note(sim, str(inj["what"]), "")


func _count(what: String, r: String) -> void:
	var c: Array = counts.get(what, [0, 0])
	counts[what] = [int(c[0]) + 1, int(c[1]) + (1 if r == "" else 0)]


## 아무 입력 — 4분에 한 번쯤 · 할 수 있는 것 중 하나
func _chaos(sim: Sim) -> void:
	if sim.combat.active():
		_chaos_fight(sim)
		return
	_rng_for(sim.now)
	if sim.phil.moving or sim.phil.sleeping or sim.phil.action not in ["idle", "wait"] or _rng.randf() > 0.25:
		return
	var kinds: PackedStringArray = ["go", "go", "go", "talk", "act", "strike", "pickup", "use", "wait", "sleep"]
	var k: String = kinds[_rng_n(kinds.size())]
	var r: String = "할 것 없음"
	match k:
		"go":
			var ns: PackedStringArray = sim.travel.neighbors(sim.phil.place)
			if not ns.is_empty():
				r = sim.phil_go(ns[_rng_n(ns.size())])
		"talk":
			var ppl: PackedStringArray = sim.people_near()
			if not ppl.is_empty():
				r = sim.phil_talk(ppl[_rng_n(ppl.size())])
		"act":
			var acts: Array[Dictionary] = sim.phil_actions()
			if not acts.is_empty():
				var a: Dictionary = acts[_rng_n(acts.size())]
				r = sim.phil_act(str(a["id"]), str(a["target"]))
		"strike":
			var st: Array[Dictionary] = sim.phil_strikes()
			if not st.is_empty():
				var t: Dictionary = st[_rng_n(st.size())]
				r = sim.phil_strike(str(t["id"]), str(t["target"]))
		"pickup":
			var ground: Array = sim.items.on_ground(sim.phil.place).keys()
			if not ground.is_empty():
				r = sim.phil_pickup(str(ground[_rng_n(ground.size())]))
		"use":
			var bag: Array = (sim.items.bag.get(sim.phil.id, {}) as Dictionary).keys()
			if not bag.is_empty():
				r = sim.phil_use(str(bag[_rng_n(bag.size())]))
		"wait":
			r = sim.phil_wait(mini(sim.now + 10 + _rng_n(50), sim.day_end))
		"sleep":
			if sim.now >= 20 * 60:
				r = sim.phil_sleep(-1)  # 저녁 전 잠은 하루를 일찍 끝내 시험이 짧아짐
	_count(k, r)
	_note(sim, k, r)


## 싸우는 중 — 이번 분의 합 몇 개를 아무 선택으로 (나머지는 combat.fill_minute이 가만히)
func _chaos_fight(sim: Sim) -> void:
	_rng_for(sim.now)
	for i: int in 1 + _rng_n(4):
		if not sim.combat.active():
			break
		var ch: String = CHAOS_CHOICES[_rng_n(CHAOS_CHOICES.size())]
		var r: String = sim.phil_combat(ch)
		_count("fight", r)


## 레일 밖 이웃 장소로 가 봄 — 레일이 돌려세워야 함 (RL4)
func _wander(sim: Sim) -> void:
	if sim.now < _next_try or sim.phil.moving or sim.phil.sleeping or sim.phil.action != "idle" or sim.rail.move_block() != "":
		return
	_next_try = sim.now + 10
	for other: String in sim.travel.neighbors(sim.phil.place):
		if not sim.rail.path_ok(PackedStringArray([sim.phil.place, other])):
			var r: String = sim.phil_go(other)
			_note(sim, "go " + other, r)
			if r == "turn_back":
				turn_backs += 1
			return


## 집중 모드 — 허용 행동 하나를 누름 (FO1)
func _press(sim: Sim, focus: PackedStringArray) -> void:
	for o: String in focus:
		var r: String = "못 누름"
		if o == "wait":
			r = sim.phil_wait(sim.rail.wait_limit() if sim.rail.wait_limit() >= 0 else sim.day_end)
		elif o.begins_with("sleep"):
			r = sim.phil_sleep(-1)
		elif o.begins_with("talk:"):
			r = sim.phil_talk(o.substr(5))
		elif o == "bookmark_save" or o == "bookmark_load":
			sim.bookmark_req = o.substr(9)  # run_day가 분 처리 사이에 처리 (화면의 버튼과 같은 자리)
			r = ""
		elif o.begins_with("act:"):
			var id: String = o.substr(4)
			for t: String in sim.phil_act_targets(id):
				r = sim.phil_act(id, t)
				if r == "":
					break
		else:
			r = "봇이 못 하는 행동 (G6)"
		_note(sim, o, r)
		if r == "":
			return


func _ideal(sim: Sim) -> void:
	var r: Dictionary = sim.rail.cur()
	if r.is_empty() or sim.phil.moving:
		return
	var goal: String = str(r.get("goal", ""))
	var route: String = str(r.get("route_to", ""))
	if sim.phil.sleeping:
		return
	if goal.contains("sleeping") and sim.rail.sleep_mode() != "none":
		if route != "" and sim.phil.place != route:
			_note(sim, "go " + route, sim.phil_go(route))
		else:
			_note(sim, "sleep", sim.phil_sleep(-1))
		return
	if goal.begins_with("phil.place == ") and str(r.get("go", "")) != "auto":
		var dest: String = goal.trim_prefix("phil.place == ").strip_edges()
		if sim.phil.place != dest and sim.rail.path_ok(sim.travel.path(sim.phil.place, dest)):
			_note(sim, "go " + dest, sim.phil_go(dest))
		return
	var limit: int = sim.rail.wait_limit()
	if limit >= 0 and sim.phil.action != "wait":
		_note(sim, "wait", sim.phil_wait(limit))


func _note(sim: Sim, what: String, result: String) -> void:
	log.append("%s %s → %s" % [Sim.clock(sim.now), what, "됨" if result == "" else result])


## 디버그 바로 이동 (RL14-5) — 06:00부터 until까지 실제 규칙으로 돌림 → 그 시각의 루틴·레일 상태 (순간 이동이 아님 · 결정적)
## 필 역할 = sim.phil_bot(없으면 가만히) · 대화는 자동(talk_choose, 없으면 첫 선택지) · 컷신은 넘김 · 책갈피 저장은 그 자리 · 불러오기는 무시
## 돌려줌: "" = 그 시각에 도착 · 그 밖 = 멈춘 이유 (하루 끝·시간 멈춤)
static func fast_forward(sim: Sim, until: int) -> String:
	var auto: bool = sim.talk_auto
	sim.talk_auto = true
	var why: String = ""
	var frozen: int = 0
	sim.begin_day()
	while sim.now < until:
		if sim.cut != null:
			sim.finish_cut()
			continue
		if sim.talk != null:
			sim.finish_talk()  # 남은 흐름은 자동 (talk_choose)
			continue
		var before: int = sim.now
		if not sim.step():
			why = "하루가 끝남 (%s)" % (sim.end_reason if sim.end_reason != "" else "day_end")
			break
		if sim.bookmark_req != "":
			if sim.bookmark_req == "save":
				sim.bookmark_save()
			sim.bookmark_req = ""
		frozen = frozen + 1 if sim.now == before else 0
		if frozen > 5:
			why = "시간이 멈춤 — %s (집중 모드 %s)" % [sim.rail.where(), ",".join(sim.rail.focus_list())]
			break
	sim.talk_auto = auto
	return why
