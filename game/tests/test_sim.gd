extends Node
## G2 시뮬레이션 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_sim.tscn
## 가만히 있는 필로 하루(06:00~30:00)를 두 번 돌려 오류·결정성을 봄. 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	# 1. 다시 쓴 조건식이 모두 Godot Expression 문법에 맞는가
	var probe: Sim = Sim.new()
	var bad: PackedStringArray = []
	var total: int = 0
	for name: String in Data.sheet_names():
		for r: Dictionary in Data.sheet(name):
			for k: Variant in r:
				if str(k).ends_with("_x"):
					total += 1
					var err: String = probe.eval.parse_error(str(r[k]))
					if err != "":
						bad.append("%s:%s %s — %s" % [name, r["_line"], r[k], err])
	_check(total > 500 and bad.is_empty(), "다시 쓴 조건식 %d칸 모두 파싱 (문제 %d) %s" % [total, bad.size(), str(bad.slice(0, 5))])

	# 2. 하루 실행
	var t0: int = Time.get_ticks_msec()
	var sim: Sim = Sim.new()
	sim.setup()
	sim.run_day()
	var ms: int = Time.get_ticks_msec() - t0
	_check(sim.now == sim.day_end, "하루 끝까지 (%s · %dms)" % [Sim.clock(sim.now), ms])
	var all_errors: PackedStringArray = sim.errors + sim.eval.errors
	print("  기록 %d줄 · 도착 %d번 · 오류 %d · 경고 %d" % [sim.log_lines.size(), sim.arrivals.size(), all_errors.size(), sim.warnings.size()])
	for w: String in sim.warnings.slice(0, 20):
		print("    경고: " + w)
	for e: String in all_errors.slice(0, 40):
		print("    오류: " + e)
	_check(all_errors.is_empty(), "실행 오류 없음")
	_check(sim.arrivals.size() > 100, "NPC가 움직임 (도착 %d번)" % sim.arrivals.size())

	# 3. 결정성 — 같은 설정으로 다시 돌리면 기록이 똑같은가
	var again: Sim = Sim.new()
	again.setup()
	again.run_day()
	var h1: int = ("\n".join(sim.log_lines) + "\n".join(sim.arrivals)).hash()
	var h2: int = ("\n".join(again.log_lines) + "\n".join(again.arrivals)).hash()
	_check(h1 == h2, "두 번 돌린 기록이 같음 (결정성)")

	# 4. 하루 끝 위치 (보고)
	var ends: PackedStringArray = []
	for a: ActorState in sim.actors:
		ends.append("%s@%s" % [a.id, a.place])
	print("  하루 끝: " + ", ".join(ends))
	if OS.get_cmdline_user_args().has("--dump"):
		var f: FileAccess = FileAccess.open("user://sim_day.txt", FileAccess.WRITE)
		f.store_string("\n".join(sim.log_lines) + "\n\n# 도착\n" + "\n".join(sim.arrivals) + "\n")
		print("  기록 파일: " + ProjectSettings.globalize_path("user://sim_day.txt"))

	# 5. 트리거 call → return (G2b) — 필을 로비에 두면 아서·마사의 lobby call이 걸리고 끊긴 노드로 돌아옴
	var lobby: Sim = Sim.new()
	lobby.setup(1, {}, "lodg_lobby")
	lobby.run_day()
	var lobby_errors: PackedStringArray = lobby.errors + lobby.eval.errors
	_check(lobby_errors.is_empty(), "로비 필 하루 — 실행 오류 없음 %s" % str(lobby_errors.slice(0, 5)))
	var trig_lines: PackedStringArray = []
	for line: String in lobby.log_lines:
		if line.contains("트리거") or line.contains("return") or line.contains("처리 구간") or line.contains("보류"):
			trig_lines.append(line)
	print("  로비 필 트리거 기록:\n    " + "\n    ".join(trig_lines.slice(0, 40)))
	_check(_has(trig_lines, "arthur 트리거 lobby → call"), "아서 lobby call 발동")
	_check(_has(trig_lines, "arthur return →"), "아서 return으로 끊긴 노드 복귀")
	if OS.get_cmdline_user_args().has("--dump"):
		var f2: FileAccess = FileAccess.open("user://sim_lobby.txt", FileAccess.WRITE)
		f2.store_string("\n".join(lobby.log_lines) + "\n\n# 도착\n" + "\n".join(lobby.arrivals) + "\n")

	# 6. 따르는 필 (G2c) — NPC가 데려가거나(escort) 시키면(command) 따름 · 식당에서 시작 (리타 08:40 command)
	var follow: Sim = Sim.new()
	follow.setup(1, {}, "restaurant", "follow")
	follow.run_day()
	var follow_errors: PackedStringArray = follow.errors + follow.eval.errors
	_check(follow_errors.is_empty(), "따르는 필 하루 — 실행 오류 없음 %s" % str(follow_errors.slice(0, 5)))
	var phil_lines: PackedStringArray = []
	for line: String in follow.log_lines:
		if line.contains("escort") or line.contains("command") or line.contains("필"):
			phil_lines.append(line)
	print("  따르는 필 기록:\n    " + "\n    ".join(phil_lines.slice(0, 30)))
	var phil_moves: int = 0
	for line: String in follow.arrivals:
		if line.split(" ")[1] == "phil":
			phil_moves += 1
	_check(phil_moves > 0, "따르는 필이 움직임 (도착 %d번)" % phil_moves)
	print("  따르는 필 대화:\n    " + "\n    ".join(follow.talks))
	var talk_text: String = "\n".join(follow.talks)
	_check(talk_text.contains("08:40 대화 끝 tk003_breakfast") and follow.talk == null, "따르는 필 하루 — 리타가 말을 건 대화가 열리고 끝남 (G3b)")
	_check(not talk_text.contains("tk003_dinner"), "아침 식당에서는 저녁 대화 dinner_talk가 나오지 않음 (rita.node == dinner)")
	var follow2: Sim = Sim.new()
	follow2.setup(1, {}, "restaurant", "follow")
	follow2.run_day()
	_check(("\n".join(follow.log_lines) + "\n".join(follow.arrivals)).hash() == ("\n".join(follow2.log_lines) + "\n".join(follow2.arrivals)).hash(), "따르는 필 결정성")
	if OS.get_cmdline_user_args().has("--dump"):
		for pair: Array in [["idle", sim], ["follow", follow]]:
			var fa: FileAccess = FileAccess.open("user://arrivals_%s.txt" % pair[0], FileAccess.WRITE)
			fa.store_string("\n".join((pair[1] as Sim).arrivals) + "\n")
			var fv: FileAccess = FileAccess.open("user://visited_%s.txt" % pair[0], FileAccess.WRITE)
			fv.store_string("\n".join(PackedStringArray((pair[1] as Sim).visited.keys())) + "\n")
		var ff: FileAccess = FileAccess.open("user://sim_follow.txt", FileAccess.WRITE)
		ff.store_string("\n".join(follow.log_lines) + "\n")

	probe.close()
	sim.close()
	again.close()
	lobby.close()
	follow.close()
	follow2.close()
	print("시뮬레이션 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _has(lines: PackedStringArray, part: String) -> bool:
	for line: String in lines:
		if line.contains(part):
			return true
	return false


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("  실패: %s" % label)
