extends Node
## G3a 대사 실행기 시험 — 규칙별(7.7 흐름 · CH 숨김·회색 · 7.4 기억 · DC1 효과 · DT 시간) + 전체 대화 걸어 보기
##   Godot --headless --path game res://tests/test_dialogue.tscn [-- --dump]
## 전체 걸어 보기: 모든 대화를 두 상태(기본 / 기억·스탯 최대)에서 고를 수 있는 선택지 경로를 모두 따라감
##   → 실행 오류 0 · 끝나지 않는 고리 0 · 고를 것이 없는 메뉴 0. 틀리면 종료 코드 1

const MAX_PATHS: int = 400  # 대화 하나에서 따라갈 경로 수 한도
const MAX_MENUS: int = 14  # 경로 하나에서 고를 메뉴 수 한도 (->ask 되돌아가기 고리)

var _fails: int = 0
var _passes: int = 0
var sim: Sim


func _ready() -> void:
	sim = Sim.new()
	sim.setup()
	_nancy_first()
	_nancy_again()
	_nancy_rude()
	_nancy_gray()
	_time_column()
	_event_speaker()
	_ever_records()
	_walk_all()
	sim.close()
	print("대사 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 규칙별 ──

## 처음 만남: ? 그 외 갈래 → 메뉴 (praise 회색 · duty 보임) → duty: 고르는 즉시 chose · 듣는 순간 mem → ->ask에서 duty 숨김 (CH10) → 떠나기
func _nancy_first() -> void:
	_reset()
	var d: DialogueRunner = DialogueRunner.new(sim, "tk015_work")
	_check(d.me == "nancy", "대화 주인 = 시트 번호의 인물 (nancy)")
	var s: Dictionary = d.step()
	_check(str(s.get("text", "")).begins_with("어머, 처음"), "? 묶음 — talked 거짓이면 그 외 갈래 (7.7)")
	_check(str(d.step().get("text", "")) == "무슨 일이세요?", "-- 다음 공통 줄 (=ask)")
	var m: Dictionary = d.step()
	_check(str(m.get("kind", "")) == "menu", "메뉴가 나옴")
	var picks: PackedStringArray = _picks(d.menu)
	_check(picks.has("duty") and picks.has("praise") and picks.has("school"), "선택지 보임 %s" % str(picks))
	_check(bool(d.menu[_index(d, "praise")]["gray"]), "매력이 모자라면 praise 회색 (CH2)")
	d.choose(_index(d, "duty"))
	_check(sim.eval.chose("tk015_work", "duty"), "chose()는 고르는 즉시 참 (CH10)")
	d.step()
	var heard: Dictionary = d.step()
	_check(heard.get("text", "").contains("명치") and bool(sim.world.mem.get("heimlich_known", false)), "mem은 듣는 순간 (7.4)")
	_check(str(d.step().get("text", "")) == "무슨 일이세요?", "->ask 도착점으로 되돌아감")
	d.step()
	_check(not _picks(d.menu).has("duty"), "한 번 고른 duty는 숨김 (!chose · CH10)")
	d.choose(_index(d, ""))  # 그만 가볼게요
	var end: Dictionary = d.step()
	_check(str(end.get("kind", "")) == "end" and str(end.get("result", "")) == "end", "->end로 정상 종료")
	# 줄: 어머·무슨·duty·힘들죠·명치·무슨·그만 = 7줄 → 올림(7 / 2) = 4분 (DT1)
	_check(d.lines == 7 and int(end.get("minutes", 0)) == 4, "시간 = 줄 수 ÷ 2 올림 (7줄 → 4분, 실제 %d줄 %d분)" % [d.lines, int(end.get("minutes", 0))])
	_check(sim.eval.talked("tk015_work"), "끝나면 talked() 참")


## 두 번째: ? 첫 갈래 (talked)
func _nancy_again() -> void:
	var d: DialogueRunner = DialogueRunner.new(sim, "tk015_work")
	_check(str(d.step().get("text", "")).begins_with("또 왔어요"), "다시 말 걸면 talked 갈래 (PT6)")


## rude → ->fail:dlg_rejected — 효과는 끝날 때 적용 (->fail이어도)
func _nancy_rude() -> void:
	_reset()
	var start: int = sim.eval.rel("nancy", "phil", "affinity")  # relation.csv 처음 값
	var d: DialogueRunner = DialogueRunner.new(sim, "tk015_work")
	_until_menu(d)
	d.choose(_index(d, "rude"))
	var line: Dictionary = d.step()
	_check(str(line.get("text", "")).begins_with("뭐라고요"), "rude 대답")
	_check(sim.eval.rel("nancy", "phil", "affinity") == start, "효과는 대사 순간이 아니라 끝날 때 (DC1)")
	var end: Dictionary = d.step()
	_check(str(end.get("result", "")) == "fail" and str(end.get("code", "")) == "dlg_rejected", "->fail:코드 → 실패 종료 (FD1)")
	_check(sim.eval.rel("nancy", "phil", "affinity") == start - 20, "지나온 효과는 실패여도 적용 (7.7) — affinity %d → %d" % [start, sim.eval.rel("nancy", "phil", "affinity")])


## 회색: 누르면 속마음 bark만 · 시간·기록 없음 (CH5) / 매력을 올리면 열림 · 2단계 ** 숨김 (CH1)
func _nancy_gray() -> void:
	_reset()
	var d: DialogueRunner = DialogueRunner.new(sim, "tk015_work")
	_until_menu(d)
	var lines_before: int = d.lines
	var g: Dictionary = d.choose(_index(d, "praise"))
	_check(str(g.get("kind", "")) == "gray" and str(g.get("text", "")) != "", "회색 선택지 → 속마음 bark \"%s\"" % str(g.get("text", "")))
	_check(d.lines == lines_before and not sim.eval.chose("tk015_work", "praise"), "회색은 시간·기록 없음 (CH5)")
	d.choose(_index(d, "school"))
	d.step()
	d.step()
	_check(not _picks(d.menu).has("close") and d.menu.size() == 1, "호감이 낮으면 ** close 숨김 → 남은 선택지 하나 (CH1)")
	_reset()
	var mood: int = int(sim.world.stats["nancy"].get("mood", 0))
	sim.world.stats["phil"]["charm"] = 100
	var d2: DialogueRunner = DialogueRunner.new(sim, "tk015_work")
	_until_menu(d2)
	_check(not bool(d2.menu[_index(d2, "praise")]["gray"]), "매력이 넉넉하면 praise 열림")
	d2.choose(_index(d2, "praise"))
	var end: Dictionary = d2.run_through()
	_check(str(end.get("kind", "")) == "end" and int(sim.world.stats["nancy"].get("mood", 0)) == mood + 10, "praise 효과 nancy.mood +10 (끝날 때)")


## time 칸 = 그 줄의 분 (DT2) — 바니 tk008_alms *story의 "옛날엔……" 줄 time 30
func _time_column() -> void:
	_reset()
	var d: DialogueRunner = DialogueRunner.new(sim, "tk008_alms")
	var end: Dictionary = d.run_through(func(_m: Array) -> int: return _index(d, "story") if _index(d, "story") >= 0 else d.menu.size() - 1)
	_check(d.timed == 30 and int(end.get("minutes", 0)) == 30 + ceili(d.lines / 2.0), "time 칸 줄 = 그 분 (time %d + %d줄 → %d분)" % [d.timed, d.lines, int(end.get("minutes", 0))])


## 이벤트 대사: 주인 = 이벤트 · 말하는 사람은 줄마다 (DE3)
func _event_speaker() -> void:
	_reset()
	var id: String = ""
	for k: Variant in Data.sheet_info("dlg_e001").get("dialogues", {}):
		if str(k).begins_with("tk") and id == "":
			id = str(k)
	var d: DialogueRunner = DialogueRunner.new(sim, id)
	var s: Dictionary = d.step()
	_check(d.me == "ceremony" and str(s.get("who", "")) != "", "이벤트 대화 %s — 주인 %s · 첫 줄 말하는 사람 %s" % [id, d.me, str(s.get("who", ""))])


## 루프를 넘는 기록: chose·talked는 그 루프만 · ever_*는 필 기억으로 남음
func _ever_records() -> void:
	_reset()
	var d: DialogueRunner = DialogueRunner.new(sim, "tk015_work")
	_until_menu(d)
	d.choose(_index(d, "duty"))
	d.run_through(func(_m: Array) -> int: return _index(d, ""))
	sim.world.reset_loop(false)
	_check(not sim.eval.chose("tk015_work", "duty") and not sim.eval.talked("tk015_work"), "다음 루프: chose·talked 처음으로")
	_check(sim.eval.ever_chose("tk015_work", "duty") and sim.eval.ever_talked("tk015_work"), "다음 루프: ever_chose·ever_talked 남음")
	_check(bool(sim.world.mem.get("heimlich_known", false)), "다음 루프: 들은 기억 mem 남음")


# ── 전체 걸어 보기 ──

func _walk_all() -> void:
	var ids: PackedStringArray = []
	for name: String in Data.sheet_names():
		if name.begins_with("dlg_"):
			for k: Variant in Data.sheet_info(name).get("dialogues", {}):
				ids.append(str(k))
	ids.sort()
	var report: PackedStringArray = []
	for state: String in ["기본", "기억·스탯 최대"]:
		var paths: int = 0
		var lines: int = 0
		var capped: PackedStringArray = []
		var stuck: PackedStringArray = []
		var errs: PackedStringArray = []
		var fails: Dictionary[String, int] = {}
		var longest: Array = [0, ""]
		for id: String in ids:
			var r: Dictionary = _walk(id, state == "기본")
			paths += int(r["paths"])
			lines += int(r["lines"])
			if bool(r["capped"]):
				capped.append(id)
			for s: String in r["stuck"]:
				stuck.append(s)
			for e: String in r["errors"]:
				errs.append(e)
			for c: String in r["fails"]:
				fails[c] = fails.get(c, 0) + 1
			if int(r["max_min"]) > int(longest[0]):
				longest = [int(r["max_min"]), id]
		var head: String = "[%s] 대화 %d · 경로 %d · 지나간 줄 %d · 가장 긴 경로 %s %d분 · 경로 한도 %d · 실패 종료 %s" % [
			state, ids.size(), paths, lines, longest[1], longest[0], capped.size(), str(fails)]
		print("  " + head)
		report.append(head)
		_check(errs.is_empty(), "[%s] 실행 오류 0 %s" % [state, str(errs.slice(0, 6))])
		_check(stuck.is_empty(), "[%s] 고를 것이 없는 메뉴 0 %s" % [state, str(stuck.slice(0, 6))])
		if not capped.is_empty():
			report.append("  경로 한도에 걸린 대화: " + ", ".join(capped))
	_check(ids.size() >= 400, "대화 %d개 모두 걸어 봄" % ids.size())
	if OS.get_cmdline_user_args().has("--dump"):
		var f: FileAccess = FileAccess.open("user://dialogue_walk.txt", FileAccess.WRITE)
		f.store_string("\n".join(report) + "\n")


## 대화 하나의 선택지 경로를 모두 (깊이 우선 · 고른 것 목록을 처음부터 다시 따라감)
func _walk(id: String, plain: bool) -> Dictionary:
	var out: Dictionary = {"paths": 0, "lines": 0, "capped": false, "stuck": [], "errors": [], "fails": [], "max_min": 0}
	var todo: Array = [[]]
	while not todo.is_empty():
		if int(out["paths"]) >= MAX_PATHS:
			out["capped"] = true
			break
		var choices: Array = todo.pop_back()
		_reset()
		if not plain:
			_maximize()
		var before_e: int = sim.eval.errors.size()
		var before_s: int = sim.errors.size()
		var d: DialogueRunner = DialogueRunner.new(sim, id)
		var depth: int = 0
		while true:
			var s: Dictionary = d.step()
			var kind: String = str(s.get("kind", ""))
			if kind == "end":
				out["paths"] = int(out["paths"]) + 1
				out["lines"] = int(out["lines"]) + d.lines
				out["max_min"] = maxi(int(out["max_min"]), int(s["minutes"]))
				if str(s["result"]) == "fail":
					(out["fails"] as Array).append(str(s["code"]))
				break
			if kind != "menu":
				continue
			if depth < choices.size():
				d.choose(int(choices[depth]))
				depth += 1
				continue
			var open: Array[int] = []
			for i: int in d.menu.size():
				if not bool(d.menu[i]["gray"]):
					open.append(i)
			if open.is_empty():
				(out["stuck"] as Array).append("%s(메뉴 %d)" % [id, depth])
				out["paths"] = int(out["paths"]) + 1
				break
			if depth >= MAX_MENUS:  # 되돌아가기 고리 — 마지막 선택지(떠나기 자리)로 마무리
				d.choose(open[open.size() - 1])
				depth += 1
				continue
			for j: int in range(open.size() - 1, 0, -1):
				var more: Array = choices.duplicate()
				more.append(open[j])
				todo.append(more)
			choices.append(open[0])
			d.choose(open[0])
			depth += 1
		for e: String in sim.eval.errors.slice(before_e):
			(out["errors"] as Array).append(e)
		for e: String in sim.errors.slice(before_s):
			(out["errors"] as Array).append(e)
	return out


# ── 도우미 ──

func _reset() -> void:
	sim.world.reset_loop(true)
	sim.world.begin_minute()


## 기억(bool)을 모두 참 · 필 스탯 100 · 필과의 관계 100 — 숨김·회색 선택지까지 걸어 보기
func _maximize() -> void:
	for r: Dictionary in Data.sheet("variable"):
		if str(r.get("scope", "")) == "mem" and str(r.get("type", "")) == "bool":
			sim.world.mem[str(r["id"])] = true
	for k: Variant in sim.world.stats["phil"]:
		sim.world.stats["phil"][k] = 100
	sim.world.stats["phil"]["money"] = 9999
	for c: Dictionary in Data.sheet("character"):
		var key: String = "%s>phil" % str(c["id"])
		sim.world.rels[key] = {"affinity": 100, "love": 100, "trust": 100}
	sim.world.begin_minute()


func _until_menu(d: DialogueRunner) -> void:
	for i: int in 20:
		if str(d.step().get("kind", "")) != "line":
			return


func _picks(menu: Array[Dictionary]) -> PackedStringArray:
	var out: PackedStringArray = []
	for o: Dictionary in menu:
		out.append(str(o["pick"]))
	return out


func _index(d: DialogueRunner, pick: String) -> int:
	for i: int in d.menu.size():
		if str(d.menu[i]["pick"]) == pick:
			return i
	return -1


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("  실패: %s" % label)
