extends Node
## G6d 전투·죽음 시험 (system 5.2 CB1~CB10 · PA4~PA8 · 6.1 LE3·SD):
##   Godot --headless --path game res://tests/test_combat.tscn
## 1 맞은 반응(도망·웅크림·쓰러짐) · 2 맞섬 → 필이 짐(기절) · 3 필이 이김(NPC 쓰러짐) · 4 항복 · 5 회피·방어 · 6 벗어남(fled)
## 7 같은 입력 → 같은 결과(재현) · 8 전투 중 제약·fighting() · 9 프랭크 앞 폭행 → 체포 · 10 스스로 죽음·사고 사망 — 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_reactions()
	_phil_loses()
	_phil_wins()
	_surrender()
	_guard_dodge()
	_fled()
	_replay()
	_limits()
	_arrest()
	_death()
	print("전투 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 1 ──

func _reactions() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["ned", "barney"])
	var hp0: int = s.combat.health("ned")
	var r: String = s.phil_strike("punch", "ned")
	var ned: ActorState = s.actor("ned")
	var dmg: int = maxi(1, s.stat("phil", "attack") - s.stat("ned", "defense") / 2)
	_check(r == "" and s.combat.health("ned") == hp0 - dmg and ned.handler == "_react_flee" and ned.node() == "on__flee"
		and s.eval.test('acted("punch", "ned")', "phil") and s.eval.test('saw("barney", "punch", "ned")', "barney"),
		"CB1 네드 호전성 35(≥ 30) → 도망 · CB5 피해 %d · acted(punch) · 그 자리 바니가 봄 (WT8)" % dmg)
	_drive(s, s.now + 3)
	_check(ned.moving or ned.place != "church", "도망 = 다른 장소로 걸어감 (%s)" % ned.place)
	var barney: ActorState = s.actor("barney")
	r = s.phil_strike("shove", "barney")
	var cower: bool = barney.node() == "on__cower" and s.combat.health("barney") == 20
	_drive(s, s.now + 1)
	r = s.phil_strike("punch", "barney")
	_check(cower and r == "" and barney.node() == "on__ko" and barney.sleeping == false and s.combat.health("barney") == Data.cfg_int("ko_wake_health"),
		"바니 호전성 10 → 밀치기에 웅크림(피해 없음) · 주먹 → 건강 0 → 쓰러짐(on__ko · 깨어날 건강 %d)" % Data.cfg_int("ko_wake_health"))
	_drive(s, s.now + 1)
	_drive(s, s.now + 1)  # 조건식은 분 시작 기록을 읽음
	_check(barney.sleeping and s.eval.test('asleep("barney")', "phil"), "쓰러진 NPC는 누워 있음 (sleep 노드 · asleep)")
	_drive(s, s.now + Data.cfg_int("npc_knockout_minutes") + 2)
	_check(not barney.handler.begins_with("_react_") and not barney.sleeping, "쓰러짐 %d분 뒤 원래 루틴으로 (return · TR9) — %s" % [Data.cfg_int("npc_knockout_minutes"), barney.node()])
	_errors(s, "반응")
	s.close()


# ── 2 ──

func _phil_loses() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["frank"])
	var frank: ActorState = s.actor("frank")
	s.phil_strike("punch", "frank")
	var react: bool = frank.node() == "on__fight"
	_drive(s, s.now + 1)
	var started: bool = s.combat.foe == "frank" and s.eval.test('fighting("phil")', "phil") and frank.fighting == "phil"
	_drive(s, s.now + 2)
	_check(react and started and s.combat.foe == "" and s.phil.action == "execute" and s.combat.health("phil") == Data.cfg_int("ko_wake_health")
		and _has_line(s, "필 기절") and frank.node() != "on__fight",
		"CB1 프랭크 호전성 65 → 맞섬 · fight 노드 → 필이 가만히 → 필 건강 0 → punched 기절(깨어날 건강 %d) · 프랭크 노드 next → 복귀" % Data.cfg_int("ko_wake_health"))
	_errors(s, "필이 짐")
	s.close()


# ── 3 ──

func _phil_wins() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["ned"])
	s.world.stats["ned"]["aggression"] = 80
	s.world.stats["phil"]["attack"] = 200
	s.phil_strike("punch", "ned")
	_drive(s, s.now + 1)
	var ned: ActorState = s.actor("ned")
	var guard: int = 0
	while s.combat.active() and guard < 10:
		guard += 1
		s.phil_combat("attack")
	_drive(s, s.now + 1)
	_check(ned.node() == "on__ko" and bool(s.world.vars.get("ned_knocked_out", false)) and s.combat.foe == "" and not s.eval.test('fighting("phil")', "phil"),
		"필이 이김 — 네드 건강 0 → 쓰러짐 · ned_knocked_out = 참 · 전투 끝 (%d합)" % guard)
	_errors(s, "필이 이김")
	s.close()


# ── 4 ──

func _surrender() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["lucy"])
	s.world.stats["lucy"]["aggression"] = 70
	s.world.stats["phil"]["attack"] = 40
	s.world.stats["phil"]["defense"] = 200
	s.phil_strike("punch", "lucy")
	_drive(s, s.now + 1)
	var guard: int = 0
	while s.combat.active() and guard < 30:
		guard += 1
		s.phil_combat("attack")
	var lucy: ActorState = s.actor("lucy")
	var hp: int = s.combat.health("lucy")
	_drive(s, s.now + 1)
	_check(_has_line(s, "lucy 항복") and hp <= Data.cfg_int("surrender_health") and hp > 0 and lucy.node() != "on__ko" and s.combat.foe == "",
		"CB6 항복 — 루시 건강 %d ≤ %d · 용기 %d < %d → lost (쓰러지지 않음)" % [hp, Data.cfg_int("surrender_health"), s.stat("lucy", "courage"), Data.cfg_int("surrender_courage")])
	s.close()


# ── 5 ──

func _guard_dodge() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["frank"])
	s.phil_strike("punch", "frank")
	_drive(s, s.now + 1)
	var c: Combat = s.combat
	var idx: int = c.rounds
	while c.npc_guards(idx):
		s.phil_combat("guard")
		idx = c.rounds
	var hp: int = c.health("phil")
	s.phil_combat("dodge")
	var after_dodge: int = c.health("phil")
	while c.npc_guards(c.rounds):
		s.phil_combat("dodge")
	var hp2: int = c.health("phil")
	s.phil_combat("guard")
	var full: int = c.damage("frank", "phil", false)
	_check(after_dodge == hp and hp2 - c.health("phil") == full / Data.cfg_int("guard_div"),
		"CB3·CB5 회피 = 피해 0 · 방어 = 피해 %d ÷ %d = %d" % [full, Data.cfg_int("guard_div"), full / Data.cfg_int("guard_div")])
	_check(s.phil_combat("idle") == "" or c.round_in_min <= Combat.rounds_per_min(), "한 분 = %d합 (ai_attack_sec %d초)" % [Combat.rounds_per_min(), Data.cfg_int("ai_attack_sec")])
	s.close()


# ── 6 ──

func _fled() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["frank"])
	s.world.stats["phil"]["defense"] = 300
	s.phil_strike("punch", "frank")
	_drive(s, s.now + 1)
	var started: bool = s.combat.active()
	var dest: String = s.travel.neighbors("church")[0]
	var go: String = s.phil_go(dest)
	_drive(s, s.now + 1)
	_check(started and go == "" and s.combat.foe == "" and _has_line(s, "fled") and s.actor("frank").node() != "on__fight",
		"CB6 필이 장소를 벗어남 → fled → 프랭크 노드 fail → 복귀")
	s.close()


# ── 7 ──

func _replay() -> void:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = _day_of(g)
	_in(s, s.phil_strike("punch", "ned"))
	_drive(s, s.now + 1)
	for ch: String in ["attack", "guard", "dodge", "attack", "idle", "attack"]:
		s.phil_combat(ch)
	_drive(s, s.now + 2)
	var dg: String = s.digest()
	var lines: PackedStringArray = s.combat.lines.duplicate()
	var log: Array = s.replay_log.duplicate(true)
	var steps: int = s.step_count
	s.close()
	var s2: Sim = _day_of(g)
	var note: String = s2.replay(JSON.to_native(JSON.from_native(log)), steps)
	_check(note == "" and s2.digest() == dg and s2.combat.lines == lines and lines.size() > 6,
		"CB3 같은 입력 → 같은 결과 (고정 시드 · 합 %d줄 · 재현 세상 요약 같음) %s" % [lines.size(), note])
	s2.close()


# ── 8 ──

func _limits() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["frank", "ned"])
	s.world.stats["phil"]["defense"] = 300
	s.phil_strike("punch", "frank")
	_drive(s, s.now + 1)
	var talk: String = s.phil_talk("ned")
	var bag: String = s._item_block()
	var trade: String = s.trade_open("ned")
	var wait: String = s.phil_wait(s.now + 10)
	var sleep_ok: bool = s.eval.test(str(Data.row("player_action", "sleep").get("cond_x", "")), "phil")
	_check(talk == "싸우는 중" and bag == "싸우는 중" and trade != "" and wait == "싸우는 중" and not sleep_ok,
		"전투 중 말 걸기·소지품·거래·기다리기·잠 막힘 (PI2·SL2) — 거래 %s" % trade)
	s.close()


# ── 9 ──

func _arrest() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["frank", "ned"])
	s.phil_strike("punch", "ned")
	_drive(s, s.now + 2)
	var frank: ActorState = s.actor("frank")
	var saw: bool = s.eval.test('saw("frank", "punch")', "frank")
	var stop: bool = frank.handler == "stop_fight"
	_drive(s, s.now + 20)
	_check(saw and stop and (s.phil.place == "police_station_cell" or _logged(s, "arrest")),
		"CB9 프랭크 앞에서 네드를 때림 → saw(frank, punch) → 트리거 stop_fight → 연행 (필 %s)" % s.phil.place)
	s.close()


# ── 10 ──

func _death() -> void:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	_drive(s, s.now + 3)
	var none: bool = s.phil_end_options().is_empty()
	s.items.add("phil", "medicine", 3)
	var opts: Array[Dictionary] = s.phil_end_options()
	var r: String = s.phil_end("overdose")
	var t: int = s.now
	var stepped: bool = s.step()
	var end: Dictionary = g.finish_day(s)
	_check(none and opts.size() == 1 and str(opts[0]["id"]) == "overdose" and r == "" and not stepped and str(end["reason"]) == "suicide"
		and int(end["time"]) == t and int(g.ends.get("suicide", 0)) == 1 and s.eval.test('ends("suicide") == 1', "phil"),
		"SD1·SD3·LE3 약 3개가 있을 때만 [약을 한꺼번에 삼키기] → 그 자리에서 끝 (남은 시간 진행 없음) · end.reason suicide · ends(suicide) 1")
	s.close()
	s = g.start_day("player")
	s.phil_execute("fall_death")
	var end2: Dictionary = g.finish_day(s)
	_check(str(end2["reason"]) == "died" and int(g.ends.get("died", 0)) == 1, "LE3 사고 사망 situation(fall_death) → died")
	s.close()


# ── 도우미 ──

func _day() -> Sim:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	return s


func _day_of(g: GameState) -> Sim:
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	_gather(s, "church", ["ned"])
	s.world.stats["ned"]["aggression"] = 80
	return s


## 필과 ids를 그 장소에 · 그 장소의 다른 사람은 숨김 · ids의 루틴은 오래 머무는 노드로 묶어 둠 (시험 동안 떠나지 않게)
func _gather(s: Sim, place: String, ids: Array) -> void:
	s.phil.place = place
	for a: ActorState in s.actors:
		if ids.has(a.id):
			a.place = place
			a.moving = false
			a.road = ""
			a.shown = true
			a.sleeping = false
			a.phase = ActorState.Phase.DONE  # 본 루틴은 멈춤 — 반응(call)이 끝나면 여기로 돌아옴
			a.action = "end"
			a.pc = a.rows.size()  # 끝난 루틴 — 반응이 끝나면 return이 여기(끝)로 돌아옴
		elif a.place == place or a.moving:
			a.shown = false
		a.take_snapshot()
	s.phil.take_snapshot()


func _in(s: Sim, r: String) -> void:
	if r != "":
		_check(false, "입력 거절 — %s" % r)


func _has_line(s: Sim, part: String) -> bool:
	for l: String in s.combat.lines:
		if l.contains(part):
			return true
	return false


func _logged(s: Sim, part: String) -> bool:
	for l: String in s.log_lines:
		if l.contains(part):
			return true
	return false


func _errors(s: Sim, what: String) -> void:
	var errs: PackedStringArray = s.errors + s.eval.errors
	_check(errs.is_empty(), "%s — 오류 0 %s" % [what, str(errs.slice(0, 3))])


func _drive(s: Sim, until: int) -> void:
	var guard: int = 0
	while s.now < until and guard < 2000:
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
