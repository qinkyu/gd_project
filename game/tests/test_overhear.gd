extends Node
## G6e-1 엿듣기 시험 (system 7.2·7.4 · OH1~OH12 · DC7·DC8):
##   Godot --headless --path game res://tests/test_overhear.tscn
## 1 말풍선 → mem·일지 (퀴즈 TV) · 곁에 없으면 못 들음 · 2 비밀 대화는 소곤소곤만 (수송차)
## 3 그래픽 노블 들킴 (프랭크 🔴) · 4 성공 → 비밀 기억 · 읽은 만큼 시간 · 5 일부만 읽음 · 6 끼어들기 · 7 재현 · 8 퍼센트 배치 — 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_bubbles()
	_whisper()
	_caught()
	_novel()
	_partial()
	_interject()
	_replay()
	_pcts()
	print("엿듣기 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 1 ──

func _bubbles() -> void:
	var s: Sim = _day()
	_drive(s, 17 * 60 + 35)
	var martha: ActorState = s.actor("martha")
	_join(s, "martha")
	_drive(s, 18 * 60 + 21)
	var got: bool = bool(s.world.mem.get("quiz_answers", false))
	var said: bool = s.overhear.bubbles.any(func(b: Dictionary) -> bool: return str(b["dlg"]) == "ov005_quiz" and not bool(b["secret"]))
	var jn: bool = s.journal_today.any(func(j: Dictionary) -> bool: return str(j["text"]).contains("퀴즈 방송을 끝까지"))
	_check(got and said and jn, "말풍선 — 마사의 퀴즈 TV(%s)를 같은 공간에서 끝까지 → mem.quiz_answers · 대사 일지 (7.4·JN12)" % martha.place)
	s.close()
	var s2: Sim = _day()
	_drive(s2, 18 * 60 + 21)
	_check(not bool(s2.world.mem.get("quiz_answers", false)) and not s2.overhear.bubbles.any(func(b: Dictionary) -> bool: return str(b["dlg"]) == "ov005_quiz"),
		"곁에 없으면 못 들음 (숙소 방의 필 — 퀴즈 대사 없음)")
	_errors(s2, "말풍선")
	s2.close()


# ── 2 ──

func _whisper() -> void:
	var s: Sim = _truck()
	_drive(s, 11 * 60 + 40)
	var whisper: bool = s.overhear.bubbles.any(func(b: Dictionary) -> bool: return str(b["dlg"]) == "ov011_truck") \
		and s.overhear.bubbles.all(func(b: Dictionary) -> bool: return str(b["dlg"]) != "ov011_truck" or str(b["text"]) == Overhear.WHISPER)
	_check(whisper and not bool(s.world.mem.get("frank_crush", false)), "OH11 비밀 대화(secret 20)는 말풍선에 「(소곤소곤……)」만 — frank_crush 없음")
	s.close()


# ── 3 ──

func _caught() -> void:
	var s: Sim = _truck()
	_drive(s, 11 * 60 + 32)
	var list: Array[Dictionary] = s.overhear.targets()
	var t: Dictionary = list[0] if not list.is_empty() else {}
	var judge: Dictionary = t.get("judge", {})
	var r: String = s.phil_overhear("bruce")
	var bruce: ActorState = s.actor("bruce")
	_check(str(t.get("owner", "")) == "bruce" and bool(judge.get("frank", false)) and not bool(judge.get("bruce", true)) and r == "들킴"
		and s.world.rel_get("frank", "phil", "trust") == 20 + Data.cfg_int("listen_trust") and s.eval.test('saw("frank", "eavesdrop")', "frank")
		and not bool(s.world.mem.get("frank_crush", false)) and bruce.fail == "overheard" and s.overhear.session.is_empty(),
		"OH3·OH5 프랭크 60−30+20 = 50 > 은신 30 🔴 · 브루스 20 🟢 → 들어가자 들킴 · 신뢰 %d · saw(frank, eavesdrop) · 브루스 노드 overheard · 기억 없음 (OH6~OH8)" % Data.cfg_int("listen_trust"))
	_check(Array(s.trade.reacts).any(func(x: String) -> bool: return x.contains("frank noticed")), "알아챈 프랭크의 내장 반응 bark bk007_noticed")
	s.close()


# ── 4 ──

func _novel() -> void:
	var s: Sim = _truck()
	s.world.stats["phil"]["stealth"] = 50
	_drive(s, 11 * 60 + 32)
	var r: String = s.phil_overhear("bruce")
	var lines: Dictionary = s.overhear.session_lines()
	var past: Array = lines["past"]
	var cur: Array = lines["now"]
	var blocked: String = s.phil_block()
	var r2: String = s.phil_overhear_done(cur.size())
	var until: int = s.phil.busy_until
	var t: Dictionary = s.overhear.talks.get("bruce", {})
	_check(r == "" and not past.is_empty() and not cur.is_empty() and blocked == "엿듣는 중" and r2 == "" and bool(s.world.mem.get("frank_crush", false))
		and s.phil.action == "overhear" and until == int(t.get("end", -1)),
		"은신 50 → 들어감 · 앞 %d줄(흐리게)·지금부터 %d줄 · 읽는 동안 다른 조작 막힘 · 끝까지 읽음 → frank_crush · 노드 끝(%s)까지 엿듣는 중 (7.2·DC8)" % [past.size(), cur.size(), Sim.clock(until)])
	_drive(s, until + 1)
	_check(s.phil.action == "idle" and s.phil_block() == "", "엿듣기 시간이 끝나면 다시 조작")
	_errors(s, "그래픽 노블")
	s.close()


# ── 5 ──

func _partial() -> void:
	var s: Sim = _truck()
	s.world.stats["phil"]["stealth"] = 50
	_drive(s, 11 * 60 + 32)
	s.phil_overhear("bruce")
	var t: Dictionary = s.overhear.talks["bruce"]
	var first: int = int(s.overhear.session["first"])
	var at: int = s.now
	s.phil_overhear_done(1)
	var want: int = int(t["lines"][first + 1]["m"])
	_check(s.phil.busy_until == want and not bool(s.world.mem.get("frank_crush", false)),
		"한 줄만 읽고 나옴 → 다음 줄이 오는 %s까지만 흐름 (%d분 · 읽은 퍼센트만큼) · 마지막 줄의 기억은 아직 없음" % [Sim.clock(want), want - at])
	s.close()


# ── 6 ──

func _interject() -> void:
	var s: Sim = _truck()
	s.world.stats["phil"]["stealth"] = 50
	_drive(s, 11 * 60 + 32)
	s.phil_overhear("bruce")
	var r: String = s.phil_overhear_done(0, true)
	_check(r == "" and Array(s.talks).any(func(x: String) -> bool: return x.contains("tk011_truck")), "[끼어들기] → 노드의 talk_id 대화 tk011_truck (7.2 · DC6)")
	s.close()


# ── 7 ──

func _replay() -> void:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = _truck_of(g)
	s.world.stats["phil"]["stealth"] = 50
	var from: int = s.replay_log.size()  # 11:29 곁까지는 두 sim이 같게 준비 (시험용 순간 이동은 입력이 아님)
	_drive(s, 11 * 60 + 32)
	s.phil_overhear("bruce")
	s.phil_overhear_done(3)
	_drive(s, 11 * 60 + 45)
	var dg: String = s.digest()
	var log: Array = s.replay_log.slice(from).duplicate(true)
	var steps: int = s.step_count
	s.close()
	var s2: Sim = _truck_of(g)
	s2.world.stats["phil"]["stealth"] = 50
	var note: String = s2.replay(JSON.to_native(JSON.from_native(log)), steps)
	_check(note == "" and s2.digest() == dg, "같은 입력 → 같은 결과 (엿듣기 입력 재현 · 세상 요약 같음) %s" % note)
	s2.close()


# ── 8 ──

func _pcts() -> void:
	var rows: Array[Dictionary] = [{"text": "가나"}, {"text": "가나다라", "pct": 50}, {"text": "가나"}, {"text": "가나"}]
	var p: PackedFloat32Array = Overhear._pcts(rows)
	_check(is_equal_approx(p[0], 0.0) and is_equal_approx(p[1], 50.0) and is_equal_approx(p[2], 75.0) and is_equal_approx(p[3], 87.5),
		"7.3 줄 시작 퍼센트 — pct 칸은 그대로 · 빈칸은 앞뒤 사이를 글자 수 비율로 %s" % str(p))


# ── 도우미 ──

func _day() -> Sim:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	return s


## 11:29 수송차 곁 (브루스 · 프랭크 입회 11:30~11:39)
func _truck() -> Sim:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	return _truck_of(g)


func _truck_of(g: GameState) -> Sim:
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	_drive(s, 11 * 60 + 29)
	_join(s, "bruce")
	return s


## 필을 그 사람의 장소로 (시험용 순간 이동 — 분 시작 기록도)
func _join(s: Sim, who: String) -> void:
	var a: ActorState = s.actor(who)
	s.phil.place = a.place
	s.phil.moving = false
	s.phil.road = ""
	s.phil.take_snapshot()


func _errors(s: Sim, what: String) -> void:
	var errs: PackedStringArray = s.errors + s.eval.errors
	_check(errs.is_empty(), "%s — 오류 0 %s" % [what, str(errs.slice(0, 3))])


func _drive(s: Sim, until: int) -> void:
	var guard: int = 0
	while s.now < until and guard < 3000:
		guard += 1
		if s.talk != null:
			s.talk.run_through()
			s.finish_talk()
		elif s.cut != null:
			s.cut.run_through()
			s.finish_cut()
		elif not s.step():
			return


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
		print("  ✓ " + label)
	else:
		_fails += 1
		print("  ✗ " + label)
