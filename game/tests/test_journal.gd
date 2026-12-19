extends Node
## G6e-3 일지 시험 (system 4.13 JN1~JN15 · PA8 · SD7):
##   Godot --headless --path game res://tests/test_journal.tscn
## 1 노드 일지(같은 공간 + 성공 · 시각 = 노드 시작) · 곁에 없으면 없음 · 2 대사 일지 · 3 행동 일지({target}) · 4 스스로 죽음 마지막 줄 → 루프 일지
## 5 저장·불러오기 · 6 책갈피 되감기 첫 줄(JN15)·몽타주 · 7 같은 것은 한 번 — 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_node_journal()
	_dialogue_journal()
	_act_journal()
	_end_and_save()
	_rewind()
	print("일지 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 1 ──

func _node_journal() -> void:
	var s: Sim = _day()
	_drive(s, 12 * 60 + 30)
	_join(s, "lucy")
	_drive(s, 13 * 60 + 5)
	var hit: Array[Dictionary] = _find(s, "점심을 나르는 루시")
	_check(hit.size() == 1 and str(hit[0]["who"]) == "lucy" and int(hit[0]["time"]) < 12 * 60 + 30,
		"JN1·JN2 식당에서 루시의 점심 노드를 함께 봄 → 성공 순간 일지 · 시각 = 노드 시작 %s (필이 온 12:30보다 앞)" % (Sim.clock(int(hit[0]["time"])) if not hit.is_empty() else "-"))
	_errors(s, "노드 일지")
	s.close()
	var s2: Sim = _day()
	_drive(s2, 13 * 60 + 5)
	_check(_find(s2, "점심을 나르는 루시").is_empty(), "곁에 없었으면 노드 일지 없음 (JN1)")
	s2.close()


# ── 2 ──

func _dialogue_journal() -> void:
	var s: Sim = _day()
	_drive(s, 10 * 60)
	_join(s, "claire")
	var r: String = s.player_talk("claire", "tk014_recital")
	var hit: Array[Dictionary] = _find(s, "일곱 살 발표회")
	_check(r == "" and hit.size() == 1 and int(hit[0]["time"]) == 10 * 60, "JN9~JN11 대화 경로가 지난 줄의 journal → 일지 (시각 = 대화 시작)")
	s.close()


# ── 3 ──

func _act_journal() -> void:
	var s: Sim = _day()
	_drive(s, 6 * 60 + 3)
	for who: String in ["ned", "arthur"]:
		var a: ActorState = s.actor(who)
		a.place = s.phil.place
		a.moving = false
		a.shown = true
		a.take_snapshot()
	var r1: String = s.phil_strike("punch", "ned")
	var r2: String = s.phil_strike("shove", "arthur")
	var hit: Array[Dictionary] = _find(s, "네드를 때렸다")
	_check(r1 == "" and r2 == "" and hit.size() == 1 and not _find(s, "아서를 밀쳤다").is_empty(),
		"PA8 필 혼자 한 일 — 행동 행 journal의 {target} → 이름 (네드를 때렸다 · 아서를 밀쳤다) %s" % str(s.journal_today.map(func(j: Dictionary) -> String: return str(j["text"]))))
	s.close()


# ── 4·5 ──

func _end_and_save() -> void:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	_drive(s, 12 * 60 + 30)
	_join(s, "lucy")
	_drive(s, 13 * 60 + 5)
	s.items.add("phil", "medicine", 3)
	s.phil_end("overdose")
	var last: Dictionary = Sim.journal_sorted(s.journal_today).back()
	g.finish_day(s)
	s.close()
	var loop1: Array = g.journal.filter(func(j: Dictionary) -> bool: return int(j["loop"]) == 1)
	_check(str(last["text"]) == "약을 한꺼번에 삼켰다" and loop1.size() >= 2 and str(loop1.back()["text"]) == "약을 한꺼번에 삼켰다",
		"SD7 스스로 죽음 → 끝난 루프 일지의 마지막 줄 · 하루 끝에 game.journal로 (루프 1 · %d줄)" % loop1.size())
	var g2: GameState = GameState.from_dict(JSON.to_native(JSON.from_native(g.to_dict())))
	var s2: Sim = g2.start_day("player")
	_check(g2.journal.size() == g.journal.size() and str(g2.journal.back()["text"]) == "약을 한꺼번에 삼켰다" and s2.journal_today.is_empty(),
		"JN7 저장·불러오기 뒤에도 그대로 · 루프가 바뀌어도 지우지 않음 · 새 루프는 빈 오늘")
	s2.close()


# ── 6 ──

func _rewind() -> void:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	g.mem["bookmark_unlocked"] = true
	var g0: Dictionary = g.to_dict()
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	s.rail.start_now()
	_drive(s, 6 * 60 + 5)
	var act: Dictionary = {}
	for a: Dictionary in s.phil_actions():  # 숙소 방에서 일지가 있는 행동 하나 (재실행 기록에 남는 진짜 입력)
		if str(a["gray"]) == "" and str(Data.row("player_action", str(a["id"])).get("journal", "")) != "" and act.is_empty():
			act = a
	if not act.is_empty():
		s.phil_act(str(act["id"]), str(act["target"]))
	_drive(s, 6 * 60 + 20)
	var mark: int = s.now
	var bm: Dictionary = Bookmarks.make(s, g0, true)
	var before: int = s.journal_today.size()
	_drive(s, 14 * 60)
	var res: Dictionary = Bookmarks.rewind(g, s, bm)
	var s2: Sim = res["sim"]
	var notes: PackedStringArray = res["notes"]
	var first: String = str(s2.journal_today[0]["text"]) if not s2.journal_today.is_empty() else ""
	_check(not act.is_empty() and notes.is_empty() and s2.journal_today.size() == 1 and first == "기억을 따라 %s까지 같은 하루를 보냈다" % Sim.clock(mark)
		and s2.journal_replayed.size() == before and before > 0 and Bookmarks.label(bm).contains("「"),
		"JN15 책갈피로 시작한 루프 — 첫 줄 고정 문구 · 재현 구간(%d줄)은 몽타주로만 · 책갈피 이름에 일지 마지막 줄 %s" % [before, Bookmarks.label(bm)])
	_check(g.journal.any(func(j: Dictionary) -> bool: return int(j["loop"]) == 1), "되감기로 끝난 루프(rewound)의 일지도 남음")
	s2.close()


# ── 도우미 ──

func _find(s: Sim, part: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for j: Dictionary in s.journal_today:
		if str(j["text"]).contains(part):
			out.append(j)
	return out


func _day() -> Sim:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	return s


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
