extends Node
## G4a 레일 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_rail.tscn [-- --dump]
## 1. 규칙 시험: 가짜 레일(rail.use_rows)로 RL1~RL7 · RL13 · FO · 입력 거르기 · 루프 넘기기
## 2. 봇 시험 (RL14-3): idle·ideal 봇으로 단계 1 하루 끝까지 (합격 기준) · 단계 2~6은 어디까지 가는지 보고
##    기준표(RL14-2)는 tools/verify/report/rail_bot.md (커밋하지 않음)
## 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_rules()
	_loop_carry()
	_bots()
	print("레일 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 1. 규칙 ──

## 가짜 레일 한 구간 (변환기가 만드는 모양 — 비운 칸은 없음)
func _row(rail: String, step: int, label: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"_line": step, "rail": rail, "step": step, "label": label, "late": "none", "sleep": "none"}
	r.merge(extra, true)
	return r


## 하루 준비 + 가짜 레일 (필 = player 모드 · 봇 없음 · 숙소1 06:00)
func _day(rows: Array[Dictionary], place: String = "lodg_rm1") -> Sim:
	var g: GameState = GameState.new()
	var sim: Sim = g.start_day("player")
	sim.rail.use_rows(rows)
	if place != "lodg_rm1":
		sim.phil.place = place
		sim.phil.take_snapshot()
	return sim


func _run_to(sim: Sim, t: int) -> void:
	var guard: int = 0
	while sim.now < t and guard < 3000:
		sim.step()
		guard += 1


func _rules() -> void:
	var T: Callable = func(h: int, m: int) -> int: return h * 60 + m

	# RL1 — 한 번에 하나 · 표의 위쪽
	var sim: Sim = _day([
		_row("a", 1, "x", {"start_x": "false", "goal_x": ""}),
		_row("b", 1, "x", {"start_x": "true", "goal_x": ""}),
		_row("c", 1, "x", {"start_x": "true", "goal_x": ""}),
	])
	sim.step()
	_check(sim.rail.rail_id == "b", "RL1 start가 참인 레일 중 표의 위쪽 하나만 켜짐 (%s)" % sim.rail.rail_id)
	sim.close()

	# RL2 — from 전에는 goal이 참이어도 안 넘어감 · 넘길 때 effect · goal을 비우면 끝까지
	sim = _day([
		_row("b", 1, "early", {"start_x": "true", "goal_x": "time >= 361", "from": T.call(6, 5),
			"effect_x": [{"k": "var", "name": "rail_test_flag", "op": "=", "x": "7"}]}),
		_row("b", 2, "forever", {"goal_x": ""}),
	])
	_run_to(sim, T.call(6, 4))
	var early: String = sim.rail.where()
	_run_to(sim, T.call(6, 30))
	_check(early == "b 1 early" and sim.rail.where() == "b 2 forever" and int(sim.world.vars.get("rail_test_flag", 0)) == 7,
		"RL2 from(06:05) 전엔 머묾 → 넘길 때 effect · 빈 goal은 끝까지 (%s → %s · flag %s)" % [early, sim.rail.where(), str(sim.world.vars.get("rail_test_flag"))])
	sim.close()

	# RL4 — places 밖으로 가려 하면 turn_back · 안쪽은 걸어감
	sim = _day([_row("b", 1, "stay", {"start_x": "true", "goal_x": "", "places": "lodg_*"})])
	sim.step()
	var out: String = sim.phil_go("town_square")
	var inn: String = sim.phil_go("lodg_lobby")
	_check(out == "turn_back" and inn == "" and sim.barks.size() == 1 and sim.barks[0].contains("bk001_turn_back"), "RL4 레일 밖 town_square = turn_back · 안쪽 lodg_lobby 걸어감 (%s · %s)" % [out, inn])
	sim.close()

	# RL4-1 자동 이동 + RL7 혼잣말 — 조작이 잠기고 route_to로 걸어감 · 지나는 장소에서 처음 한 번
	sim = _day([_row("b", 1, "go", {"start_x": "true", "goal_x": "at(\"phil\", \"lodg_front\")", "deadline": T.call(6, 20),
		"go": "auto", "route_to": "lodg_front", "barks": "lodg_hall:bk001_hurry1"})])
	sim.step()
	var locked: String = sim.phil_go("lodg_rm1")
	_run_to(sim, T.call(6, 15))
	var hurry_barks: int = 0
	for b: String in sim.barks:
		if b.contains("bk001_hurry1"):
			hurry_barks += 1
	_check(locked.contains("RL4-1") and sim.phil.place == "lodg_front" and sim.rail.passed.size() == 1 and hurry_barks == 1,
		"RL4-1 자동 이동 (입력 잠김 %s · %s 도착) · RL7 복도 혼잣말 %d번" % [locked, sim.phil.place, hurry_barks])
	sim.close()

	# RL4-1 approach — route_to 인물 + talked() → 그 사람에게 가서 그 대화를 시작
	var dlg: Array[Dictionary] = [{"_line": 1, "line": true, "who": "martha", "text": "레일 시험", "go": -1}]
	Data.add_test_dialogue("tk005_rail_t", dlg)
	sim = _day([_row("b", 1, "approach", {"start_x": "true", "goal_x": "talked(\"tk005_rail_t\")", "go": "auto", "route_to": "martha"})])
	_run_to(sim, T.call(6, 20))
	_check(sim.rail.passed.size() == 1 and "\n".join(sim.talks).contains("tk005_rail_t"),
		"RL4-1 approach — 마사에게 걸어가 tk005_rail_t 시작 (%s)" % ", ".join(sim.talks))
	sim.close()

	# RL5 hurry — 마감이 지나면 필이 route_to로 스스로
	sim = _day([_row("b", 1, "late", {"start_x": "true", "goal_x": "at(\"phil\", \"lodg_lobby\")", "deadline": T.call(6, 2),
		"late": "hurry", "route_to": "lodg_lobby", "places": "lodg_*"})])
	_run_to(sim, T.call(6, 2))
	var before_late: bool = sim.phil.moving
	_run_to(sim, T.call(6, 10))
	_check(not before_late and sim.rail.passed.size() == 1 and str(sim.rail.passed[0]["how"]) == "hurry",
		"RL5 hurry — 06:02까지 가만히 → 06:03 스스로 걸어가 넘김 (%s)" % str(sim.rail.passed))
	sim.close()

	# RL5 execute — late_act 상황 행동 (효과 · acted)
	sim = _day([_row("b", 1, "late", {"start_x": "true", "goal_x": "", "deadline": T.call(6, 1), "late": "execute", "late_act": "bar_rampage"})])
	var anger0: int = int(sim.world.stats["gus"].get("anger", 0))
	_run_to(sim, T.call(6, 5))
	_check(int(sim.world.stats["gus"]["anger"]) == anger0 + 40 and sim.eval.acted("bar_rampage") and sim.phil.action == "execute",
		"RL5 execute — bar_rampage 효과 gus.anger %d → %d · acted · 5분 조작 잠김" % [anger0, int(sim.world.stats["gus"]["anger"])])
	sim.close()

	# RL6 기다리기 — wait_until 있을 때만 그 시각까지 · 앉을 곳(seat_) 필요 (TS4)
	sim = _day([_row("b", 1, "w", {"start_x": "true", "goal_x": "", "places": "lodg_*"})])
	sim.step()
	var no_wait: String = sim.phil_wait(T.call(7, 0))
	sim.close()
	sim = _day([_row("b", 1, "w", {"start_x": "true", "goal_x": "", "places": "lodg_*", "wait_until": T.call(6, 30)})])
	sim.step()
	var capped: String = sim.phil_wait(T.call(7, 0))
	var until: int = sim.phil.busy_until
	sim.close()
	sim = _day([_row("b", 1, "w", {"start_x": "true", "goal_x": "", "places": "lodg_*", "wait_until": T.call(6, 30)})], "lodg_hall")
	sim.step()
	var no_seat: String = sim.phil_wait(T.call(6, 30))
	_check(no_wait.contains("RL6") and capped == "" and until == T.call(6, 30) and no_seat.contains("TS4"),
		"RL6 기다리기 — 없으면 거절(%s) · 06:30까지로 자름(%s) · 복도는 앉을 곳 없음(%s)" % [no_wait, Sim.clock(until), no_seat])
	sim.close()

	# RL6 잠 — none 숨김 · auto = 시간 창에 마감 한 칸
	sim = _day([_row("b", 1, "s", {"start_x": "true", "goal_x": "", "sleep": "none"})])
	sim.step()
	var no_sleep: String = sim.phil_sleep(-1)
	sim.close()
	sim = _day([_row("b", 1, "s", {"start_x": "true", "goal_x": "", "sleep": "auto"})])
	sim.step()
	var auto_choices: PackedInt32Array = sim.phil_sleep_choices()
	var odd: String = sim.phil_sleep(sim.now + 60)
	sim.phil_sleep(sim.day_end)
	_check(no_sleep.contains("RL6") and auto_choices == PackedInt32Array([sim.day_end]) and odd.contains("SL3") and sim.phil.sleeping and sim.phil.busy_until == sim.day_end,
		"RL6 잠 — none 거절(%s) · auto는 마감 한 칸 %s · 다른 시각 거절(%s)" % [no_sleep, str(auto_choices), odd])
	sim.close()

	# SL3 시간 창 — 30분 단위 · 최대 12시간 · day_end를 넘는 칸은 "06:00 = 그대로 마감" 한 칸으로 묶음
	sim = _day([_row("b", 1, "s", {"start_x": "true", "goal_x": "", "sleep": "window"})])
	sim.now = T.call(20, 0)
	var late: PackedInt32Array = sim.phil_sleep_choices()
	sim.now = T.call(8, 0)
	var morning: PackedInt32Array = sim.phil_sleep_choices()
	_check(late.size() == 20 and late[0] == T.call(20, 30) and late[18] == T.call(29, 30) and late[19] == sim.day_end
		and morning.size() == 24 and morning[23] == T.call(20, 0),
		"SL3 시간 창 — 20:00이면 20:30…29:30 + 마감 = %d칸 · 08:00이면 08:30…20:00 = %d칸 (마감 칸 없음)" % [late.size(), morning.size()])
	sim.close()

	# FO1·FO2·FO3 — 집중 모드: 허용 행동을 시작할 때까지 시간 정지 · 이동·다른 행동 거절
	sim = _day([_row("b", 1, "focus", {"start_x": "true", "goal_x": "time >= 390", "places": "lodg_rm1", "wait_until": T.call(6, 30), "only": "wait",
		"hint": "mo001_tut_wait"})])
	for i: int in 4:
		sim.step()
	var frozen_at: int = sim.now
	var go_no: String = sim.phil_go("lodg_hall")
	var sleep_no: String = sim.phil_sleep(60)
	var hint: String = sim.rail.hint()
	sim.phil_wait(T.call(6, 30))
	_run_to(sim, T.call(6, 40))
	_check(frozen_at == sim.day_start and go_no.contains("FO2") and sleep_no.contains("RL6") and hint != "" and sim.rail.passed.size() == 1,
		"FO 집중 모드 — 시간 정지(%s) · 이동 거절(%s) · 잠 거절 · 안내 %s · 기다리기로 풀림" % [Sim.clock(frozen_at), go_no, "있음" if hint != "" else "없음"])
	sim.close()

	# FO4·FO7 — 집중 모드 중 NPC 난입은 미뤄졌다가 풀린 뒤 (로비 · 아서 lobby 트리거)
	sim = _day([_row("b", 1, "focus", {"start_x": "true", "goal_x": "time >= 380", "places": "lodg_lobby", "wait_until": T.call(6, 20), "only": "wait"})], "lodg_lobby")
	sim.step()
	sim.phil_wait(T.call(6, 20))
	_run_to(sim, T.call(6, 40))
	var first_talk: String = sim.talks[0] if not sim.talks.is_empty() else ""
	_check(first_talk.contains("tk004_spring") and first_talk.substr(0, 5) >= "06:20",
		"FO4·FO7 — 아서의 말 걸기가 집중 모드가 풀린 뒤로 미뤄짐 (%s)" % first_talk)
	sim.close()

	# FO6 — 집중 모드의 잠: 시간 창에 가장 긴 칸 하나만 (sleep:N이면 그 분 · sleep이면 최대 또는 마감)
	sim = _day([_row("b", 1, "nap", {"start_x": "true", "goal_x": "", "places": "lodg_rm1", "only": "sleep:60"})])
	sim.step()
	var nap: PackedInt32Array = sim.phil_sleep_choices()
	var long_no: String = sim.phil_sleep(sim.now + 600)
	sim.phil_sleep(nap[0])
	_check(nap == PackedInt32Array([sim.day_start + 60]) and long_no.contains("SL3") and sim.phil.busy_until == sim.day_start + 60,
		"FO6 — sleep:60 = 한 칸 %s · 다른 시각 거절(%s)" % [Sim.clock(nap[0]) if nap.size() == 1 else str(nap), long_no])
	sim.close()
	sim = _day([_row("b", 1, "nap", {"start_x": "true", "goal_x": "", "places": "lodg_rm1", "only": "sleep", "sleep": "window"})])
	sim.step()
	sim.now = T.call(20, 0)
	var night: PackedInt32Array = sim.phil_sleep_choices()
	sim.now = T.call(8, 0)
	var day: PackedInt32Array = sim.phil_sleep_choices()
	_check(night == PackedInt32Array([sim.day_end]) and day == PackedInt32Array([T.call(20, 0)]),
		"FO6 — only sleep = 가장 긴 한 칸 (20:00 → 마감 %s · 08:00 → 12시간 %s)" % [str(night), str(day)])
	sim.close()

	# RL13 막힘 — 개발판 경고만 / 출시판(skip_stuck) effect 적용 뒤 넘어감
	sim = _day([_row("b", 1, "stuck", {"start_x": "true", "goal_x": "false", "deadline": T.call(6, 5)}), _row("b", 2, "next", {"goal_x": ""})])
	_run_to(sim, T.call(6, 40))
	var dev: bool = sim.rail.stuck.size() == 1 and sim.rail.where() == "b 1 stuck"
	sim.close()
	sim = _day([_row("b", 1, "stuck", {"start_x": "true", "goal_x": "false", "deadline": T.call(6, 5)}), _row("b", 2, "next", {"goal_x": ""})])
	sim.rail.skip_stuck = true
	_run_to(sim, T.call(6, 40))
	_check(dev and sim.rail.where() == "b 2 next" and str(sim.rail.passed[0]["how"]) == "stuck",
		"RL13 막힘 — 06:36 경고 (개발판 머묾 · 출시판 넘어감 %s)" % sim.rail.where())
	sim.close()

	# cancel · 오늘 끝난 레일은 다시 안 켜짐 (가정)
	sim = _day([_row("b", 1, "c", {"start_x": "true", "cancel_x": "time >= 365", "goal_x": ""})])
	_run_to(sim, T.call(6, 10))
	_check(sim.rail.rail_id == "" and sim.rail.done_today.has("b"), "cancel 06:05에 풀림 · 그날 다시 안 켜짐 (%s)" % sim.rail.where())
	sim.close()

	# 단계 레일은 06:00에만 켜짐 (가정) — 낮에 mem.rail_stage가 맞아도 안 켜짐
	sim = _day([_row("st", 1, "x", {"start_x": "mem(\"rail_stage\") == 9", "goal_x": ""})])
	_run_to(sim, T.call(6, 3))
	sim.world.mem["rail_stage"] = 9
	_run_to(sim, T.call(6, 10))
	_check(sim.rail.rail_id == "", "초반 단계 레일은 06:00에만 켜짐 (낮에 단계가 맞아도 꺼진 채)")
	sim.close()


# ── 루프 넘기기 (6.2 · LE6 · 4.17) ──

func _loop_carry() -> void:
	var g: GameState = GameState.new()
	var sim: Sim = g.start_day("player")
	var bot: RailBot = RailBot.new("idle")  # 변수에 담아 둠 (Callable만 남기면 봇이 해제됨)
	sim.phil_bot = bot.act
	sim.run_day()
	var final_mood: int = int(sim.world.stats["phil"]["mood"])
	var final_alert: int = int(sim.world.stats["phil"]["alert"])
	var end: Dictionary = g.finish_day(sim)
	sim.close()
	var dflt: Dictionary = {}
	for s: Dictionary in Data.sheet("stat"):
		dflt[str(s["id"])] = int(s.get("default", 0))
	var mood_ok: bool = absi(int(g.phil_stats["mood"]) - int(dflt["mood"])) <= absi(final_mood - int(dflt["mood"])) \
		and absi(int(g.phil_stats["mood"]) - final_mood) <= 10
	_check(end["reason"] == "slept" and g.loop == 2 and int(g.mem.get("rail_stage", 0)) == 2 and int(g.ends.get("slept", 0)) == 1,
		"LE6 하루 끝 — slept · loop 2 · mem.rail_stage 2 · ends(slept) 1 (%s)" % str(g.history))
	_check(mood_ok and int(g.phil_stats["alert"]) == int(dflt["alert"]),
		"4.17 phil_wake — mood %d → %d (~10 기본값 %d 쪽) · alert %d → reset %d" % [final_mood, int(g.phil_stats["mood"]), int(dflt["mood"]), final_alert, int(g.phil_stats["alert"])])
	var day2: Sim = g.start_day("player")
	day2.step()
	_check(day2.rail.rail_id == "stage2" and day2.eval.endv("reason") == "slept" and day2.eval.ever_talked("tk003_breakfast")
		and not day2.eval.talked("tk003_breakfast") and day2.eval.ends("slept") == 1,
		"6.2 다음 루프 — 06:00 stage2 켜짐 · end.reason slept · ever_talked 남음 · talked 비움 (%s)" % day2.rail.where())
	day2.close()


# ── 2. 봇 ──

func _bots() -> void:
	var report: PackedStringArray = ["# 레일 봇 시험 — 단계별 기준표 (RL14-2 · test_rail 자동 생성)", "",
		"> 구간마다 들어간 시각 · 넘긴 시각 · 넘긴 방법(goal / hurry / execute / stuck) · 넘길 때 gate 인물의 위치(노드). 손으로 옮겨 적지 않음", ""]
	var first: String = ""
	for kind: String in ["idle", "ideal"]:
		for stage: int in range(1, 7):
			var res: Dictionary = _bot_day(kind, stage)
			report += res["report"]
			print("  [%s 단계 %d] 넘긴 구간 %d/%d · 멈춘 곳 %s · 막힘 %d · 오류 %d · 끝 %s · 단계 → %s" % [kind, stage, res["passed"],
				res["total"], res["at"], res["stuck"], res["errors"].size(), res["reason"], str(res["next"])])
			for e: String in (res["errors"] as PackedStringArray).slice(0, 5):
				print("      오류: " + e)
			if stage <= 4:
				_check(res["passed"] == res["total"] and res["stuck"] == 0 and int(res["next"]) == stage + 1 and res["reason"] == "slept",
					"RL14-3 %s 봇 단계 %d 끝까지 (%d/%d구간 · 막힘 %d · 단계 %d → %s)" % [kind, stage, res["passed"], res["total"], res["stuck"], stage, str(res["next"])])
				_check((res["errors"] as PackedStringArray).is_empty(), "%s 봇 단계 %d 실행 오류 없음" % [kind, stage])
			else:
				print("      [책갈피] 저장 %d · 불러오기 %d · rewound %d · 알림 %s" % [res["marks"], res["loads"], res["rewound"], " / ".join(res["notes"])])
				_check((res["notes"] as PackedStringArray).is_empty() and (res["errors"] as PackedStringArray).is_empty() and res["stuck"] == 0,
					"%s 봇 단계 %d — 책갈피 재현이 맞음 · 오류·막힘 0 (불러오기 %d번)" % [kind, stage, res["loads"]])
				if kind == "ideal":
					_check(int(res["next"]) == 7 and str(res["at"]) == "자유" and res["loads"] == (1 if stage == 5 else 0) and res["rewound"] == res["loads"],
						"RL14-3 ideal 봇 단계 %d → 7 자유 (%s · 저장 %d · 불러오기 %d · rewound %d)" % [stage, res["at"], res["marks"], res["loads"], res["rewound"]])
				else:
					_check(str(res["at"]).contains("again") and res["loads"] == (3 if stage == 5 else 0),
						"idle 봇 단계 %d — 늘 첫 선택지(*push)라 again에서 멈춤 (책갈피 %d · 불러오기 %d번 상한)" % [stage, res["marks"], res["loads"]])
			if kind == "idle" and stage == 1:
				first = res["log"]
				var s1: Sim = res["sim"]
				_check(",".join(s1.cuts).contains("van_leave") and ",".join(s1.cuts).contains("van_return"),
					"VH4 필이 탄 중계차 봉인·해제 → 컷신 van_leave·van_return (%s)" % ", ".join(s1.cuts))
				var b: String = "\n".join(s1.barks)
				_check(b.contains("bk001_hurry1") and b.contains("bk001_hurry2") and b.contains("bk001_cold_water"),
					"RL7 단계 1 혼잣말 3개 (광장 가는 길 2 · 샤워 1)")
			(res["sim"] as Sim).close()
	# wander (G4b) — 레일 밖으로 가려 해도 돌려세워지고 단계 1~4가 끝까지 감
	for stage: int in range(1, 5):
		var w: Dictionary = _bot_day("wander", stage)
		_check(w["passed"] == w["total"] and w["stuck"] == 0 and int(w["next"]) == stage + 1 and int(w["turn_backs"]) > 0,
			"RL14-3 wander 봇 단계 %d 끝까지 (%d/%d구간 · turn_back %d번 · 막힘 %d)" % [stage, w["passed"], w["total"], w["turn_backs"], w["stuck"]])
		(w["sim"] as Sim).close()
	_chaos(report)
	_jump()
	var again: Dictionary = _bot_day("idle", 1)
	(again["sim"] as Sim).close()
	_check(again["log"] == first, "결정성 — idle 봇 단계 1을 두 번 돌린 기록이 같음")
	var path: String = ProjectSettings.globalize_path("res://").path_join("../tools/verify/report/rail_bot.md").simplify_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(report) + "\n")
		f.close()
		print("  기준표: " + path)


func _bot_day(kind: String, stage: int, inject: PackedStringArray = [], seed: int = -1) -> Dictionary:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = stage
	if stage >= 5:
		g.mem["bookmark_unlocked"] = true  # 단계 5 기상 혼잣말이 켜는 것 (BM12) — 미리 켜 둠
		g.mem["nancy_info"] = true  # 단계 4 식당에서 얻은 낸시 정보
	if stage >= 6:
		g.mem["nancy_wrong"] = true  # 단계 6을 따로 돌릴 때 — 단계 5에서 얻은 기억
	var sim: Sim = g.start_day("player")
	var bot: RailBot = RailBot.new(kind, inject, seed)
	sim.phil_bot = bot.act
	sim.talk_choose = bot.choose
	# 책갈피 (G6a-2) — 저장은 그 자리에서 · 불러오기는 이 하루를 멈추고 rewound로 끝낸 뒤 새 하루 (불러오기 3번까지 · 책갈피가 없으면 멈춤)
	var ctx: Dictionary = {"game0": g.to_dict(), "marks": [], "load": false, "loads": 0, "notes": PackedStringArray()}
	var handler: Callable = func(s: Sim, k: String) -> bool:
		if k == "save":
			ctx["marks"] = [Bookmarks.make(s, ctx["game0"], false)]
			s.bookmark_save()
			return true
		ctx["load"] = (ctx["marks"] as Array).size() > 0 and int(ctx["loads"]) < 3
		return false
	sim.bookmark_handler = handler
	while true:
		sim.run_day()
		if not bool(ctx["load"]):
			break
		ctx["load"] = false
		ctx["loads"] = int(ctx["loads"]) + 1
		var bm: Dictionary = (ctx["marks"] as Array)[0]
		var res: Dictionary = Bookmarks.rewind(g, sim, bm, bot.act, bot.choose)
		sim = res["sim"]
		sim.bookmark_handler = handler
		ctx["game0"] = bm["game0"]
		ctx["notes"] = (ctx["notes"] as PackedStringArray) + (res["notes"] as PackedStringArray)  # 값 타입 — 복사본에 덧붙이면 사라짐 (G6g에서 찾음)
	var at: String = sim.rail.where()
	var rid: String = "stage%d" % stage
	var total: int = (sim.rail.rails.get(rid, []) as Array).size()
	var passed: int = 0
	var lines: PackedStringArray = ["## %s 봇 · 단계 %d" % [kind, stage], "", "| 구간 | 들어감 | 넘김 | 방법 | gate (넘길 때) |", "|---|---|---|---|---|"]
	for p: Dictionary in sim.rail.passed:
		if str(p["rail"]) == rid:
			passed += 1
		lines.append("| %s %d %s | %s | %s | %s | %s |" % [p["rail"], p["step"], p["label"], Sim.clock(int(p["enter"])), Sim.clock(int(p["leave"])), p["how"], p["gate"]])
	var errors: PackedStringArray = sim.errors + sim.eval.errors
	var end: Dictionary = g.finish_day(sim)
	lines.append("")
	lines.append("- 멈춘 곳: %s · 막힘 %d · 끝 %s · 단계 → %s · 봇 입력 %d번" % [at, sim.rail.stuck.size(), end["reason"], str(g.mem.get("rail_stage")), bot.log.size()])
	for e: String in errors.slice(0, 5):
		lines.append("- 오류: " + e)
	lines.append("")
	if OS.get_cmdline_user_args().has("--dump") and kind == "idle":
		var f: FileAccess = FileAccess.open("user://rail_stage%d.txt" % stage, FileAccess.WRITE)
		f.store_string("\n".join(sim.log_lines) + "\n\n# 대화\n" + "\n".join(sim.talks) + "\n# 혼잣말\n" + "\n".join(sim.barks) + "\n# 봇\n" + "\n".join(bot.log) + "\n")
		f.close()
	return {"sim": sim, "passed": passed, "total": total, "at": at, "stuck": sim.rail.stuck.size(), "errors": errors,
		"reason": end["reason"], "next": g.mem.get("rail_stage"), "report": lines, "log": "\n".join(sim.log_lines), "turn_backs": bot.turn_backs,
		"loads": int(ctx["loads"]), "notes": ctx["notes"], "rewound": int(g.ends.get("rewound", 0)), "marks": (ctx["marks"] as Array).size(), "bot": bot, "g": g}


func _check(ok: bool, what: String) -> void:
	if ok:
		_passes += 1
		print("  ✓ " + what)
	else:
		_fails += 1
		print("  ✗ " + what)


## G6g chaos 봇 (RL14-3·RL14-4) — 시험 목록대로 일을 일으킴 · 아무 입력(고정 시드) · 결과는 기준표 끝에
## [이름, 단계, inject, 시드]
const CHAOS_CASES: Array = [
	["kill", 1, ["kill@08:00"], -1],
	["absent", 1, ["absent:rita"], -1],
	["absent_release", 1, ["absent:rita", "release"], -1],
	["rail_noise_1", 1, [], 11],
	["rail_noise_3", 3, [], 13],
	["free_1", 7, [], 1],
	["free_2", 7, [], 2],
	["free_3", 7, [], 3],
	["free_load", 7, ["save@09:00", "load@13:00"], 4],
]


func _chaos(report: PackedStringArray) -> void:
	report.append_array(["## chaos 봇 (G6g)", "", "| 시험 | 단계 | inject · 시드 | 끝 | 단계 → | 넘긴 구간 | 막힘 | 오류 | 입력 (종류 시도/됨) |", "|---|---|---|---|---|---|---|---|---|"])
	var res_by: Dictionary = {}
	for c: Array in CHAOS_CASES:
		var res: Dictionary = _bot_day("chaos", int(c[1]), PackedStringArray(c[2]), int(c[3]))
		res_by[c[0]] = res
		var bot: RailBot = res["bot"]
		var cnt: PackedStringArray = []
		for k: String in bot.counts:
			cnt.append("%s %d/%d" % [k, bot.counts[k][0], bot.counts[k][1]])
		var errs: PackedStringArray = res["errors"]
		print("  [chaos %s] 멈춘 곳 %s · 막힘 %s" % [c[0], res["at"], str((res["sim"] as Sim).rail.stuck)])
		print("  [chaos %s] 끝 %s · 단계 → %s · 구간 %d/%d · 막힘 %d · 오류 %d · 불러오기 %d · %s" % [c[0], res["reason"], str(res["next"]), res["passed"], res["total"], res["stuck"], errs.size(), res["loads"], " ".join(cnt)])
		for e: String in errs.slice(0, 5):
			print("      오류: " + e)
		report.append("| %s | %d | %s %s | %s | %s | %d/%d | %d | %d | %s |" % [c[0], c[1], " ".join(PackedStringArray(c[2])), "" if int(c[3]) < 0 else "시드 %d" % c[3], res["reason"], str(res["next"]), res["passed"], res["total"], res["stuck"], errs.size(), " · ".join(cnt)])
		for e: String in errs.slice(0, 3):
			report.append("|  |  | 오류: %s |  |  |  |  |  |  |" % e.replace("|", "/"))
		(res["sim"] as Sim).close()
	report.append("")
	var k: Dictionary = res_by["kill"]
	_check(k["reason"] == "died" and int(k["next"]) == 1 and (k["errors"] as PackedStringArray).is_empty() and int((k["g"] as GameState).ends.get("died", 0)) == 1,
		"chaos kill@08:00 단계 1 → died · 단계 그대로 1 (RL3 — 죽으면 같은 단계를 다시) · 오류 0 (%s → %s)" % [k["reason"], str(k["next"])])
	var a: Dictionary = res_by["absent"]
	_check((a["errors"] as PackedStringArray).is_empty() and str(a["reason"]) in ["slept", "stayed_up", "passed_out"],
		"chaos absent:rita 단계 1 — 리타가 없어도 하루가 끝까지 감 (멈춤·오류 0 · 끝 %s · 구간 %d/%d · 막힘 %d · 단계 → %s)" % [a["reason"], a["passed"], a["total"], a["stuck"], str(a["next"])])
	var ar: Dictionary = res_by["absent_release"]
	_check((ar["errors"] as PackedStringArray).is_empty() and int(ar["stuck"]) >= 1 and int(ar["passed"]) > int(a["passed"]),
		"chaos absent:rita + 출시판(RL13 막히면 넘어감) — 막힌 구간을 넘어 더 나아감 (구간 %d/%d · 막힘 %d · 단계 → %s)" % [ar["passed"], ar["total"], ar["stuck"], str(ar["next"])])
	for name: String in ["rail_noise_1", "rail_noise_3", "free_1", "free_2", "free_3"]:
		var r: Dictionary = res_by[name]
		var n: int = 0
		for kk: String in (r["bot"] as RailBot).counts:
			n += int((r["bot"] as RailBot).counts[kk][0])
		_check((r["errors"] as PackedStringArray).is_empty() and str(r["reason"]) != "" and n >= 20,
			"chaos %s — 아무 입력 %d번에도 실행 오류·시간 멈춤 0 · 하루 끝 %s" % [name, n, r["reason"]])
	var again: Dictionary = _bot_day("chaos", 7, [], 1)
	(again["sim"] as Sim).close()
	_check(again["log"] == res_by["free_1"]["log"], "chaos 결정성 — 같은 시드(1)면 같은 하루")
	var l: Dictionary = res_by["free_load"]
	_check(int(l["loads"]) == 1 and int(l["rewound"]) == 1 and (l["notes"] as PackedStringArray).is_empty() and (l["errors"] as PackedStringArray).is_empty(),
		"chaos save@09:00·load@13:00 (자유 · 시드 4) — 되감기 재현이 아무 입력에서도 맞음 (불러오기 %d · 알림 %s)" % [l["loads"], " / ".join(l["notes"])])


## 디버그 바로 이동 (RL14-5) — 단계·시각을 골라 06:00부터 실제로 돌림 → 하루 통째 기록의 그 시각 구간과 같음 · 같은 이동 = 같은 세상
func _jump_sim(stage: int, until: int) -> Array:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = stage
	var sim: Sim = g.start_day("player")
	var bot: RailBot = RailBot.new("idle")
	sim.phil_bot = bot.act
	sim.talk_choose = bot.choose
	var why: String = RailBot.fast_forward(sim, until)
	return [sim, why, bot]


func _jump() -> void:
	var full: Dictionary = _bot_day("idle", 1)
	var want: String = ""
	var gate_at: int = -1
	var gate_who: String = ""
	for p: Dictionary in (full["sim"] as Sim).rail.passed:
		if int(p["enter"]) <= 540 and 540 < int(p["leave"]):
			want = "%s %d %s" % [p["rail"], p["step"], p["label"]]
		if gate_at < 0 and str(p["gate"]) != "" and int(p["leave"]) > int(p["enter"]) + 1:
			gate_at = int(p["enter"]) + 1
			gate_who = str(p["gate"]).split("@")[0]
	(full["sim"] as Sim).close()
	var a: Array = _jump_sim(1, 540)
	var b: Array = _jump_sim(1, 540)
	var sa: Sim = a[0]
	var sb: Sim = b[0]
	_check(a[1] == "" and sa.now == 540 and sa.rail.where() == want and sa.digest() == sb.digest() and sa.rail.stuck_in() == int(sa.rail.cur()["deadline"]) + Data.cfg_int("rail_stuck_min") - 540,
		"RL14-5 바로 이동 단계 1 · 09:00 — 하루 통째 기록의 그 시각 구간과 같음 (%s = %s) · 같은 이동 = 같은 세상 · 막힘까지 %d분" % [sa.rail.where(), want, sa.rail.stuck_in()])
	var ga: Array = _jump_sim(1, gate_at)
	var sg: Sim = ga[0]
	_check(gate_at > 0 and sg.rail.gate_now().begins_with(gate_who + "@"), "바로 이동 %s — 레일 줄 gate %s (지금 노드)" % [Sim.clock(gate_at), sg.rail.gate_now()])
	sg.close()
	sa.close()
	sb.close()
	var c: Array = _jump_sim(4, 20 * 60)
	var sc: Sim = c[0]
	_check(c[1] == "" and sc.now == 20 * 60 and int(sc.world.mem.get("rail_stage", 0)) == 4 and sc.rail.rail_id == "stage4",
		"바로 이동 단계 4 · 20:00 도착 (레일 %s)" % sc.rail.where())
	sc.close()
	var d: Array = _jump_sim(7, 30 * 60)
	_check(str(d[1]).begins_with("하루가 끝남"), "바로 이동이 하루 끝을 넘으면 멈춘 이유를 돌려줌 (%s)" % d[1])
	(d[0] as Sim).close()
