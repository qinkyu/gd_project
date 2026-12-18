class_name RailBot
extends RefCounted
## 레일 봇 시험의 필 역할 (system RL14-3) — 매분 Sim.phil_bot으로 불려 플레이어와 같은 입력 함수(phil_*)를 씀
## idle  = 아무것도 안 함 · 집중 모드에서는 허용 버튼만 누름 (합격 기준: 이 봇으로 모든 단계가 끝까지 감)
## ideal = 목표를 바로 이룸 — 걸어갈 곳이면 걸어가고 · 기다릴 수 있으면 기다리고 · 잘 구간이면 침대로 가서 잠
## wander = 계속 레일 밖으로 나가려 함 (10분마다 레일 밖 이웃 장소로 걸음 → turn_back 확인) · 그 밖은 idle과 같음 (G4b)
## (chaos = G6)

var kind: String = "idle"
var log: PackedStringArray = []  # 봇이 한 입력 "HH:MM 입력 → 결과"
var turn_backs: int = 0  # wander — 돌아선 횟수
var _next_try: int = -1


func _init(bot_kind: String = "idle") -> void:
	kind = bot_kind


func act(sim: Sim) -> void:
	if sim.phil_block() != "" and not sim.phil.sleeping:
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
