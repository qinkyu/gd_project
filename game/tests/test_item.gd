extends Node
## G6b 아이템 시험 — 세상의 아이템 (system 5.4 · 5.2 CB4):
##   Godot --headless --path game res://tests/test_item.tscn
## 1 처음 배치·조건식 · 2 최종 스탯 · 3 열쇠는 몸에 지닌 것 · 4 NPC 아이템 행동(가짜 루틴) · 5 필 조작 · 6 보관함
## 7 루프 넘기기(persist 금고) · 8 재현 · 9 책갈피 복제 방지(BM5) · 10 실제 하루 — 틀리면 종료 코드 1

const LOBBY: String = "lodg_lobby"

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_initial()
	_final_stats()
	_keys()
	_npc_actions()
	_phil_items()
	_boxes()
	_loops()
	_replay()
	_bookmark_keep()
	_real_day()
	print("아이템 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 1 ──

func _initial() -> void:
	var g: GameState = GameState.new()
	var s: Sim = g.start_day("player")
	var it: Items = s.items
	_check(it.is_worn("frank", "police_vest") and it.count("frank", "police_vest") == 1 and s.eval.test('equipped("frank", "police_vest")', "frank"),
		"IN3 처음 장착 — 프랭크 경찰 조끼 (equipped)")
	_check(s.eval.test('has("phil", "key_lodg_rm1") && key("phil", "lodg_rm1") && !has("phil", "pencil")', "phil")
		and it.slots_used("phil") == 1, "IN6 필은 방 열쇠만 (has · key)")
	_check(it.on_ground("lodg_rm1").has("pencil") and not it.on_ground("lodg_rm1").has("glasses") and it.count("box_cash_truck_cargo", "cash_bag") == 1
		and s.eval.test('has("box_hospital_cabinet", "medicine", 3) && !has("box_hospital_cabinet", "medicine", 4)', ""),
		"IN1 바닥·보관함 내용물 · IN5 안경은 loop ≥ 3부터 · has(보관함, 아이템, N)")
	_check(str(s.world.doors.get("box_hospital_cabinet", "")) == "locked" and str(s.world.doors.get("box_piano_acad_lesson_shelf", "")) == "open"
		and s.eval.test('v("box_hospital_cabinet", "state") == "locked"', ""), "BX2·BX11 보관함 잠금 상태 (box_x.state)")
	s.close()
	g.loop = 3
	s = g.start_day("player")
	_check(s.items.on_ground("lodg_rm1").has("glasses"), "IN5 루프 3 — 안경이 방에")
	s.close()


# ── 2 ──

func _final_stats() -> void:
	var s: Sim = GameState.new().start_day("player")
	var base_def: int = int(s.world.stats["frank"]["defense"])
	_check(s.stat("frank", "defense") == mini(100, base_def + 20) and s.eval.run('v("frank", "defense")', "frank") == s.stat("frank", "defense"),
		"CB4 장착 보너스 — 프랭크 방어 %d → %d (조건식도 최종값)" % [base_def, s.stat("frank", "defense")])
	var sp: int = int(s.world.stats["phil"]["speech"])
	s.world.stats["phil"]["drunk"] = 90
	var drunk_sp: int = s.stat("phil", "speech")
	s.world.stats["phil"]["speech"] = 5
	var clamped: int = s.stat("phil", "speech")
	_check(drunk_sp == maxi(0, sp - 20) and clamped == 0 and int(s.world.stats["phil"]["speech"]) == 5,
		"CB4 상태 보정 취함 — 화술 %d → %d · 기본 5 → 최종 0으로 자름 (기본값은 그대로)" % [sp, drunk_sp])
	_check(s.eval.test('v(me, "speech") == 0 && me == "phil"', "phil") and s.eval.errors.is_empty(),
		"식 안의 식(상태 보정 조건) 뒤에도 같은 식이 맞게 끝남 · 오류 0 %s" % str(s.eval.errors))
	s.close()


# ── 3 ──

func _keys() -> void:
	var s: Sim = GameState.new().start_day("player")
	var had: bool = s.world.has_key("phil", "lodg_rm1")
	s.items.remove("phil", "key_lodg_rm1")
	var lost: bool = s.world.has_key("phil", "lodg_rm1")
	s.items.add("box_lodg_rm1_safe", "key_lodg_rm1")
	var in_box: bool = s.world.has_key("phil", "lodg_rm1")
	s.items.add("phil", "key_hospital")
	_check(had and not lost and not in_box and s.eval.test('key("phil", "hospital") && key("phil", "box_hospital_cabinet")', "phil"),
		"KY4 열쇠는 지금 지닌 것 — 잃으면 못 엶 · 보관함 속 열쇠는 안 쳐 줌 · 훔친 병원 열쇠로 병원·약장 (BX5)")
	s.close()


# ── 4 ──

func _npc_actions() -> void:
	# 바닥 줍기 — 끝나는 순간 옮김 (IA10) · 같은 분에 필이 먼저 (IA11)
	var s: Sim = _sim({"n1": [_row("take", {"param": "whiskey"}), _row("take", {"param": "coffee", "fail": 3}), _row("end"), _row("bark", {"param": "lost"}), _row("end")]})
	s.items.put_ground(LOBBY, "whiskey")
	s.items.put_ground(LOBBY, "coffee")
	s.step()
	var mid: bool = s.items.count("n1", "whiskey") == 0 and s.items.on_ground(LOBBY).has("whiskey")
	s.step()
	var took: bool = s.items.count("n1", "whiskey") == 1 and not s.items.on_ground(LOBBY).has("whiskey")
	var r: String = s.phil_pickup("coffee")
	_drive(s, 6 * 60 + 10)
	_check(mid and took and r == "" and s.items.count("phil", "coffee") == 1 and s.items.count("n1", "coffee") == 0 and s.actor("n1").fail == "no_item",
		"IA10 1분 뒤에 옮김 · IA11 필이 먼저 주우면 NPC는 no_item (fail %s · 필 %s)" % [s.actor("n1").fail, r])
	s.close()
	# give — 필에게 · 필이 가득 차면 발밑 (IA5) · 장착·해제 · use (효과 · 시간)
	s = _sim({"n1": [_row("give", {"target": "phil", "param": "whiskey"}), _row("give", {"target": "phil", "param": "coffee"}),
		_row("equip", {"param": "baseball_bat"}), _row("use", {"param": "whiskey"}), _row("drop", {"param": "toaster", "fail": 6}), _row("end"), _row("end")]})
	s.items.add("n1", "whiskey", 2)
	s.items.add("n1", "coffee")
	s.items.add("n1", "baseball_bat")
	for i: int in Data.cfg_int("phil_slots") - 1:
		s.items.add("phil", "wallet")  # 방 열쇠 1칸 + 지갑 11칸 = 가득 (wallet stack 1)
	var atk: int = s.stat("n1", "attack")
	var drunk0: int = int(s.world.stats["n1"]["drunk"])
	_drive(s, 6 * 60 + 2)
	var full_whiskey: bool = s.items.count("phil", "whiskey") == 0 and s.items.on_ground(LOBBY).has("whiskey")  # 위스키 칸이 없음 → 발밑
	_drive(s, 6 * 60 + 10)
	_check(full_whiskey and s.items.on_ground(LOBBY).has("coffee"), "IA5 give — 필이 가득 차면 필의 발밑에")
	_check(s.items.is_worn("n1", "baseball_bat") and s.items.bonus("n1", "attack") == 15 and s.stat("n1", "attack") > atk and int(s.world.stats["n1"]["drunk"]) == drunk0 + 30
		and s.items.count("n1", "whiskey") == 0 and s.actor("n1").fail == "no_item",
		"NPC equip(공격 %d → %d) · use 위스키(취기 +30 · 소모) · 없는 것 drop = no_item (%s)" % [atk, s.stat("n1", "attack"), s.actor("n1").fail])
	s.close()
	# 보관함 — 잠김 · 같은 장소(far) · 열쇠로 unlock 뒤 꺼내기 · persist 금지 (PB8)
	s = _sim({"n1": [_row("take", {"target": "box_hospital_cabinet", "param": "medicine", "fail": 1}),
		_row("unlock", {"target": "box_hospital_cabinet"}), _row("take", {"target": "box_hospital_cabinet", "param": "medicine"}), _row("end")]}, "hospital")
	s.items.add("n1", "key_hospital")
	_drive(s, 6 * 60 + 5)
	var log_all: String = "\n".join(s.log_lines)
	_check(log_all.contains("fail locked") or log_all.contains("locked"), "BX 잠긴 보관함 take = locked")
	_check(s.items.count("n1", "medicine") == 1 and s.items.count("box_hospital_cabinet", "medicine") == 2 and s.world.doors["box_hospital_cabinet"] == "open",
		"BX10 열쇠로 unlock → take (약 %d · 약장 %d)" % [s.items.count("n1", "medicine"), s.items.count("box_hospital_cabinet", "medicine")])
	s.close()
	s = _sim({"n1": [_row("take", {"target": "box_hospital_cabinet", "param": "medicine"}), _row("end")]}, LOBBY)
	_drive(s, 6 * 60 + 3)
	_check(s.actor("n1").fail == "far", "BX6 다른 장소의 보관함 = far")
	s.errors.clear()
	s.close()
	s = _sim({"n1": [_row("take", {"target": "box_lodg_rm1_safe", "param": "stopped_watch"}), _row("end")]}, "lodg_rm1")
	s.world.doors["box_lodg_rm1_safe"] = "open"
	_drive(s, 6 * 60 + 3)
	_check(str(s.errors).contains("PB8") and s.items.count("box_lodg_rm1_safe", "stopped_watch") == 1, "PB8 NPC가 persist 금고를 쓰면 오류 · 안 옮김")
	s.close()


# ── 5 ──

func _phil_items() -> void:
	var s: Sim = GameState.new().start_day("player")
	var r1: String = s.phil_pickup("pencil")
	var targets: PackedStringArray = s.phil_act_targets("break_pencil")
	s.items.add("phil", "glasses")
	var per: int = s.stat("phil", "perception")
	var r2: String = s.phil_equip("glasses")
	var per2: int = s.stat("phil", "perception")
	var slots_worn: int = s.items.slots_used("phil")
	var r3: String = s.phil_drop("glasses")
	_check(r1 == "" and s.items.count("phil", "pencil") == 1 and not s.items.on_ground("lodg_rm1").has("pencil") and targets.has("pencil")
		and r2 == "" and per2 == mini(100, per + 15) and slots_worn == 2 and r3 == "" and s.items.on_ground("lodg_rm1").has("glasses") and not s.items.is_worn("phil", "glasses"),
		"PI1 줍기 · 든 연필도 행동 대상 · 장착(관찰 %d → %d · 칸 안 차지) · PI4 장착품 버리기 = 풀어서 발밑" % [per, per2])
	s.items.add("phil", "coffee")
	s.world.stats["phil"]["fatigue"] = 50
	var r4: String = s.phil_use("coffee")
	var busy: String = s.phil_block()
	s.items.add("phil", "poem_book")
	_drive(s, s.now + 2)
	var r5: String = s.phil_use("poem_book")
	_check(r4 == "" and int(s.world.stats["phil"]["fatigue"]) == 30 and busy == "행동 중" and r5 == "" and bool(s.world.mem.get("read_poems", false))
		and s.phil_use("pencil") == "사용할 수 없음", "PI3 사용 — 커피 피로 50 → 30 · 1분 행동 중 · 시집 mem.read_poems · 효과 없는 것은 못 씀")
	_drive(s, s.now + 31)
	for i: int in Data.cfg_int("phil_slots"):
		s.items.add("phil", "wallet")
	s.items.put_ground(s.phil.place, "toaster")
	_check(s.phil_pickup("toaster") == "가방이 가득 참" and s.items.on_ground(s.phil.place).has("toaster"), "소지 한도 phil_slots — 가득 차면 줍지 않음")
	s.close()
	# 필요 아이템이 있어야 보이는 행동 (PA item 칸)
	s = GameState.new().start_day("player")
	s.phil.place = "park"
	s.world.mem["debbie_student"] = true
	s.world.begin_minute()
	s.phil.take_snapshot()
	var without: bool = _has_act(s, "practice_sculpt") or _has_act(s, "practice_sculpt_clumsy")
	s.items.add("phil", "chisel")
	var with_it: bool = _has_act(s, "practice_sculpt") or _has_act(s, "practice_sculpt_clumsy")
	_check(not without and with_it, "player_action item 칸 — 끌이 있어야 얼음 조각 연습이 보임")
	s.close()


func _has_act(s: Sim, id: String) -> bool:
	for a: Dictionary in s.phil_actions():
		if str(a["id"]) == id:
			return true
	return false


# ── 6 ──

func _boxes() -> void:
	var s: Sim = GameState.new().start_day("player")
	var box: String = "box_hospital_cabinet"
	s.phil.place = "hospital"
	var locked: String = s.box_block(box)
	var no_key: String = s.phil_box_unlock(box, "key")
	var weak: String = s.phil_box_unlock(box, "pick")
	s.world.stats["phil"]["dexterity"] = 45
	s.items.add("phil", "work_gloves")
	s.phil_equip("work_gloves")
	var picked: String = s.phil_box_unlock(box, "pick")
	var t0: int = s.now
	_check(locked == "잠김" and no_key == "열쇠 없음" and weak == "손재주 부족" and picked == "" and s.world.doors[box] == "open" and s.phil.busy_until == t0 + Data.cfg_int("pick_minutes"),
		"BX8 잠김 · 열쇠 없음 · 손재주 부족 → 장갑 +10으로 따기 (최종 손재주 %d ≥ 50 · %d분)" % [s.stat("phil", "dexterity"), Data.cfg_int("pick_minutes")])
	_drive(s, s.now + Data.cfg_int("pick_minutes") + 1)
	var mv: String = s.phil_box_move(box, {"medicine": 2}, {"work_gloves": 1})
	_check(mv == "" and s.items.count("phil", "medicine") == 2 and s.items.count(box, "medicine") == 1 and s.items.count(box, "work_gloves") == 1
		and not s.items.is_worn("phil", "work_gloves") and s.phil.busy_until == s.now + Data.cfg_int("box_minutes"),
		"BX7 꺼내기 2·넣기 1 (장착품은 풀어서 XC8) · box_minutes")
	_drive(s, s.now + 2)
	var fred: ActorState = s.actor("fred")
	fred.place = "hospital"
	fred.moving = false
	fred.road = ""
	fred.take_snapshot()
	_check(s.box_block(box) == "", "BX9 주인이 같은 곳에 있어도 열림 — 꺼내기·넣기가 훔치기 판정 (G6c · test_trade)")
	s.close()
	# 비밀번호 금고 (PB2) · 칸 수 (PB5)
	s = GameState.new().start_day("player")
	var safe: String = "box_lodg_rm1_safe"
	var no_code: String = s.phil_box_unlock(safe, "code")
	var no_pick: String = s.phil_box_unlock(safe, "pick")
	s.world.mem["safe_code"] = true
	s.world.begin_minute()
	var opened: String = s.phil_box_unlock(safe, "code")
	_drive(s, s.now + 2)
	s.items.add("phil", "pencil")
	s.items.add("phil", "toaster")
	s.items.add("phil", "chisel")
	var over: String = s.phil_box_move(safe, {}, {"pencil": 1, "toaster": 1, "chisel": 1})
	var ok: String = s.phil_box_move(safe, {"stopped_watch": 1}, {"pencil": 1, "toaster": 1})
	_check(no_code == "비밀번호를 모름" and no_pick == "딸 수 없음" and opened == "" and over == "보관함이 가득 참" and ok == ""
		and s.items.slots_used(safe) == 3 and int(s.items.from_keep.get("stopped_watch", 0)) == 1,
		"PB2 비밀번호(모름 → mem.safe_code) · 따기 불가 · PB5 4칸 넘치면 막힘 · 꺼낸 시계는 BM5용으로 기억")
	s.close()


# ── 7 ──

func _loops() -> void:
	var g: GameState = GameState.new()
	var s: Sim = g.start_day("player")
	s.world.mem["safe_code"] = true
	s.world.begin_minute()
	s.phil_box_unlock("box_lodg_rm1_safe", "code")
	_drive(s, s.now + 2)
	s.phil_pickup("pencil")
	s.phil_box_move("box_lodg_rm1_safe", {"stopped_watch": 1}, {"pencil": 1})
	s.items.add("phil", "chisel")
	g.finish_day(s, "died")
	s.close()
	s = g.start_day("player")
	var safe: Dictionary = s.items.bag.get("box_lodg_rm1_safe", {})
	_check(int(safe.get("pencil", 0)) == 1 and not safe.has("stopped_watch") and int(safe.get("old_ticket", 0)) == 1
		and s.items.on_ground("lodg_rm1").has("pencil") and s.items.count("phil", "chisel") == 0 and s.items.count("phil", "stopped_watch") == 0
		and s.world.doors["box_lodg_rm1_safe"] == "locked",
		"PB1 금고 내용물만 넘어감(died여도 PB10) · PB4 처음 내용물 다시 안 넣음 · PB9 책상 연필도 그대로 · 소지품·잠금은 초기화")
	var d: Dictionary = g.to_dict()
	var back: GameState = GameState.from_dict(JSON.to_native(JSON.from_native(d)))
	_check(back.boxes_seeded and int((back.boxes.get("box_lodg_rm1_safe", {}) as Dictionary).get("pencil", 0)) == 1, "LP5·PB11 금고 내용물이 ① 저장에")
	s.close()


# ── 8 ──

func _replay() -> void:
	var g: GameState = GameState.new()
	g.mem["safe_code"] = true
	g.mem["rail_stage"] = 7  # 자유 단계 — 레일이 필을 데려가지 않게
	var s: Sim = _quiet(g.start_day("player"))
	_drive_rec(s, 6 * 60 + 1)
	_in_step(s, func() -> String: return s.phil_pickup("pencil"))
	_in_step(s, func() -> String: return s.phil_box_unlock("box_lodg_rm1_safe", "code"))
	_drive_rec(s, s.now + 2)
	_in_step(s, func() -> String: return s.phil_box_move("box_lodg_rm1_safe", {"old_ticket": 1}, {}))
	_drive_rec(s, s.now + 2)
	_in_step(s, func() -> String: return s.phil_drop("pencil", 1.5, -2.0))
	_drive_rec(s, s.now + 3)
	var dg: String = s.digest()
	var log: Array = s.replay_log.duplicate(true)
	var steps: int = s.step_count
	var kinds: PackedStringArray = []
	for e: Dictionary in log:
		kinds.append(str(e["f"]))
	s.close()
	var s2: Sim = _quiet(g.start_day("player"))
	var note: String = s2.replay(JSON.to_native(JSON.from_native(log)), steps)
	_check(note == "" and s2.digest() == dg and s2.items.count("phil", "old_ticket") == 1 and (s2.items.ground["lodg_rm1"] as Array).any(func(e: Dictionary) -> bool: return e["item"] == "pencil" and is_equal_approx(float(e.get("x", 0)), 1.5)),
		"SV3 재현 — 아이템 입력 %s · 세상 요약 같음 (3D 버린 자리 포함) %s" % [",".join(kinds), note])
	s2.close()


## 화면처럼 분 처리 밖에서 입력 (기록됨) — 열린 대화·컷신은 먼저 닫음 · 입력이 거절되면 시험 실패
func _in_step(s: Sim, f: Callable) -> void:
	_settle(s)
	var r: Variant = f.call()
	if r is String and r != "":
		_check(false, "입력 거절 — %s" % r)


func _settle(s: Sim) -> void:
	while s.talk != null or s.cut != null:
		if s.talk != null:
			s.talk.run_through()
			s.finish_talk()
		else:
			s.cut.run_through()
			s.finish_cut()


func _drive_rec(s: Sim, until: int) -> void:
	var guard: int = 0
	while s.now < until and guard < 500:
		guard += 1
		if s.talk != null:
			s.talk.run_through()
			s.finish_talk()
		elif s.cut != null:
			s.cut.run_through()
			s.finish_cut()
		else:
			s.step()


# ── 9 ──

func _bookmark_keep() -> void:
	var g: GameState = GameState.new()
	g.mem["safe_code"] = true
	g.mem["rail_stage"] = 7  # 자유 단계 — 레일이 필을 데려가지 않게
	var s: Sim = _quiet(g.start_day("player"))
	_in_step(s, func() -> String: return s.phil_box_unlock("box_lodg_rm1_safe", "code"))
	_drive_rec(s, s.now + 2)
	_in_step(s, func() -> String: return s.phil_box_move("box_lodg_rm1_safe", {"stopped_watch": 1, "old_ticket": 1}, {}))
	var held: bool = s.items.count("phil", "stopped_watch") == 1 and s.items.count("phil", "old_ticket") == 1
	# 지금 루프(버린 루프)에서는 버스표만 다시 넣었다고 침 → 지금 금고 = 버스표
	var now_g: GameState = GameState.from_dict(g.to_dict())
	now_g.boxes = {"box_lodg_rm1_safe": {"old_ticket": 1}}
	s.rewind_to(now_g)
	var safe: Dictionary = s.items.bag.get("box_lodg_rm1_safe", {})
	_check(held and s.items.count("phil", "stopped_watch") == 0 and s.items.count("phil", "old_ticket") == 0 and safe == {"old_ticket": 1} and s.items.from_keep.is_empty(),
		"BM5 — 책갈피 순간 금고에서 꺼내 든 것은 불러오면 소지품에서 빠짐 · 금고 = 지금 값 (%s)" % str(safe))
	s.close()


# ── 10 ──

func _real_day() -> void:
	var s: Sim = GameState.new().start_day("idle")
	s.run_day()
	var lines: String = "\n".join(s.log_lines)
	var bruce_take: int = 0
	for l: String in s.log_lines:
		if l.contains(" bruce take cash_bag"):
			bruce_take += 1
	var errs: PackedStringArray = s.errors + s.eval.errors
	print("    [하루] 브루스 돈가방 take %d번 · 나중 단계 %d줄 · 오류 %s" % [bruce_take, lines.count("나중 단계"), str(errs.slice(0, 3))])
	for l: String in s.log_lines:
		if l.contains("rookie_card") or l.contains("no_item") or l.contains("cash_bag"):
			print("    [하루] " + l)
	_check(errs.is_empty() and bruce_take == 3 and s.items.count("box_cash_truck_cargo", "cash_bag") == 1 and not lines.contains("take — 나중 단계"),
		"실제 하루 (idle) — 브루스 돈가방 검사 3번 성공 · 아이템 행동이 '나중 단계'로 안 빠짐 · 오류 0")
	s.close()


# ── 도우미 ──

## NPC 없는 하루 — 아침 대화·데려가기로 필이 움직이지 않게 (재현 양쪽에 똑같이)
func _quiet(s: Sim) -> Sim:
	s.talk_auto = false
	s.actors.clear()
	s._by_id.clear()
	s._by_id["phil"] = s.phil
	return s


func _sim(routines: Dictionary, place: String = LOBBY) -> Sim:
	var sim: Sim = Sim.new()
	sim.setup(1, {}, place)
	sim.actors.clear()  # 실제 인물은 빼고 시험 인물만
	sim._by_id.clear()
	sim._by_id["phil"] = sim.phil
	for id: Variant in routines:
		var a: ActorState = ActorState.new()
		a.id = str(id)
		a.place = place
		a.home = place
		var rows: Array[Dictionary] = []
		var given: Array = routines[id]
		for i: int in given.size():
			var r: Dictionary = given[i]
			r["_line"] = i + 4
			for k: String in ["next", "else", "fail"]:
				if not r.has(k):
					r[k] = i + 1 if i + 1 < given.size() else -1
			rows.append(r)
		a.use_rows("test_" + a.id, rows)
		sim.triggers.use_trigs(a, [] as Array[Dictionary])
		sim.add_actor(a)
		sim.world.stats[a.id] = (sim.world.stats.get("bruce", {}) as Dictionary).duplicate()
	return sim


func _drive(sim: Sim, until: int) -> void:
	while sim.now < until:
		sim.step()


func _row(action: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"action": action}
	r.merge(extra)
	return r


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
		print("  ✓ " + label)
	else:
		_fails += 1
		print("  ✗ " + label)
