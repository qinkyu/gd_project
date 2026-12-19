extends Node
## G6c 거래·훔치기 시험 — 교환·목격자·내장 반응·성장 한도 (system 5.4 XC·TD·SH·ST·BX9 · 5.5 WT · 5.2 GR):
##   Godot --headless --path game res://tests/test_trade.tscn
## 1 상점 · 2 거래(사기·팔기·개인·장착품) · 3 선물·신뢰 거절 · 4 협상 · 5 훔치기 경계 게이지 · 6 목격자
## 7 보관함 주인 앞(BX9)·자물쇠 따기 목격 · 8 주인 있는 바닥 아이템 · 9 내장 반응 woken · 10 성장 한도
## 11 재현 · 12 실제 돈가방 털기 — 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_shops()
	_trades()
	_gifts()
	_negotiate()
	_steal()
	_witness()
	_boxes()
	_ground()
	_woken()
	_growth()
	_replay()
	_rob_day()
	print("거래 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ── 1 ──

func _shops() -> void:
	var s: Sim = _day()
	_gather(s, "general_store", ["olive"])
	s.now = 8 * 60
	var early: Dictionary = s.trade.shops_of("olive")[0]
	s.now = 10 * 60
	var sh: Dictionary = s.trade.shops_of("olive")[0]
	var names: PackedStringArray = []
	for g: Dictionary in sh["goods"]:
		names.append(str(g["item"]))
	_check(not bool(early["open"]) and bool(sh["open"]) and names.has("suit") and names.has("chisel") and not names.has("rookie_card"),
		"SH4·SH5 잡화점 09:00 전 영업 종료 · 영업 중 상품 %s (야구 카드는 rookie_offered 날만)" % ",".join(names))
	s.world.vars["rookie_offered"] = true
	s.world.begin_minute()
	var card: bool = s.trade.goods("shop_general_store").any(func(g: Dictionary) -> bool: return g["item"] == "rookie_card")
	s.actor("olive").place = "park"
	_check(card and not s.trade.shop_open("shop_general_store"), "SH5 상품 cond(rookie_offered) · SH4 판매자가 가게에 없으면 영업 안 함")
	s.close()


# ── 2 ──

func _trades() -> void:
	var s: Sim = _day()
	_gather(s, "general_store", ["olive"])
	s.now = 10 * 60
	var shop: String = "shop_general_store"
	var no_money: String = s.phil_trade("olive", [{"item": "suit", "n": 1, "dir": "buy", "shop": shop}])
	var ok: String = s.phil_trade("olive", [{"item": "chisel", "n": 1, "dir": "buy", "shop": shop}])
	_check(no_money == "돈이 모자람" and ok == "" and s.items.count("phil", "chisel") == 1 and s.trade.money("phil") == 5
		and int(s.trade.stock["%s|chisel" % shop]) == 0 and s.phil.busy_until == s.now + Data.cfg_int("trade_minutes")
		and s.eval.test('acted("trade", "olive")', "phil") and s.actor("olive").talk_until == s.now + Data.cfg_int("trade_minutes"),
		"TD2·TD4 정장 150 > 20 거절 · 조각칼 15 사기 → 돈 5 · 재고 0 · trade_minutes · acted(trade) · 판매자 묶임(XC6)")
	_free(s)
	var gone: String = s.phil_trade("olive", [{"item": "chisel", "n": 1, "dir": "buy", "shop": shop}])
	var back: String = s.phil_trade("olive", [{"item": "chisel", "n": 1, "dir": "sell", "shop": shop}])
	_free(s)
	var pencil: String = s.phil_trade("olive", [{"item": "pencil", "n": 1, "dir": "sell", "shop": shop}])
	_check(gone == "재고 없음" and back == "" and s.trade.money("phil") == 5 + 15 * Data.cfg_int("sell_pct") / 100 and pencil != "",
		"SH7 재고 없음 · TD2 팔기 = 기준 가격 × sell_pct%% (버림) · 가격 없는 연필은 못 팖 (%s)" % pencil)
	# 개인 소지품 — 장착품은 가격 × equip_price_pct% · 판매자 돈이 바뀜 (TD5)
	_free(s)
	s.world.stats["phil"]["money"] = 200
	s.items.add("olive", "glasses")
	s.items.equip("olive", "glasses")
	var olive_money: int = s.trade.money("olive")
	var worn_price: int = s.trade.buy_price("olive", "glasses")
	var r: String = s.phil_trade("olive", [{"item": "glasses", "n": 1, "dir": "buy"}])
	_check(r == "" and worn_price == 40 * Data.cfg_int("equip_price_pct") / 100 and s.trade.money("olive") == olive_money + worn_price
		and not s.items.is_worn("olive", "glasses") and s.items.count("phil", "glasses") == 1,
		"XC4 장착품 사기 %d (× equip_price_pct%%) · 판매자 돈 +%d · 슬롯이 빔" % [worn_price, worn_price])
	_free(s)
	var vest: String = s.phil_trade("olive", [{"item": "police_vest", "n": 1, "dir": "buy"}])
	s.world.stats["olive"]["money"] = 0
	s.items.add("phil", "wallet")
	var broke: String = s.phil_trade("olive", [{"item": "wallet", "n": 1, "dir": "sell"}])
	_check(vest == "상대에게 없음" or vest == "팔지 않음", "TD3 없는·가격 없는 물건은 못 삼 (%s)" % vest)
	_check(broke == "상대의 돈이 모자람", "TD4 NPC도 돈이 있어야 삼")
	s.close()


# ── 3 ──

func _gifts() -> void:
	var s: Sim = _day()
	_gather(s, "general_store", ["olive"])
	s.items.add("phil", "whiskey")
	s.items.add("phil", "poem_book")
	var m0: int = s.trade.money("phil")
	var r: String = s.phil_trade("olive", [{"item": "whiskey", "n": 1, "dir": "gift"}])
	_free(s)
	var no: String = s.phil_trade("olive", [{"item": "poem_book", "n": 1, "dir": "gift"}])
	_check(r == "" and s.items.count("olive", "whiskey") == 1 and s.trade.money("phil") == m0 and s.eval.test('gifted("whiskey", "olive") && !gifted("whiskey", "ned")', "phil")
		and not s.eval.test('acted("trade", "olive")', "phil") and no == "선물할 수 없음",
		"PI5 선물 — 돈 없이 · gifted(아이템, 대상) · 거래 기록 아님 · no_sell(시집)은 선물 불가 → 몰래 넣기만")
	_free(s)
	var trust0: int = s.world.rel_get("olive", "phil", "trust")
	s.world.rel_add("olive", "phil", "trust", -15)
	var refused: String = s.trade_open("olive")
	_check(trust0 == 20 and s.eval.run('rel("olive", "phil", "trust")', "phil") == 5 and refused != "",
		"관계 기본값(신뢰 20 — relation.csv에 없는 쌍) · TD6 신뢰 5 < %d → 거래 거절 (%s)" % [Data.cfg_int("trade_trust_min"), refused])
	s.close()


# ── 4 ──

func _negotiate() -> void:
	var s: Sim = _day()
	_gather(s, "hospital", ["fred"])
	s.now = 19 * 60
	var sh: Dictionary = s.trade.shops_of("fred")[0]
	_check(not bool(sh["open"]) and str(sh["closed_talk"]) == "tk012_after_hours", "SH9 영업 외 — 상점 칸 자리에 영업 종료 + 협상 대화 tk012_after_hours")
	s.talk_auto = true
	var r: String = s.phil_negotiate("fred", "shop_hospital")
	var n: Dictionary = s.trade.negotiated
	_check(r == "" and not n.is_empty() and s.trade.negotiating.is_empty() and (bool(n["ok"]) or s.eval.test('acted("trade_closed", "fred")', "phil")),
		"SH10·SH14 협상 대화 → 결과 %s (실패면 acted(trade_closed))" % str(n))
	s.world.vars["hospital_late_open"] = true
	s.world.begin_minute()  # 식은 분 시작 값을 읽음 (TR13)
	_free(s)
	var med: Dictionary = {}
	for g: Dictionary in s.trade.shops_of("fred")[0]["goods"]:
		med = g
	_check(s.trade.shop_open("shop_hospital") and str(med.get("item", "")) == "medicine" and int(med["price"]) == 8 * 150 / 100,
		"SH11·SH13 협상 성공(그날 변수) → 영업 · 가격 × 150%% = %d" % int(med.get("price", 0)))
	s.close()


# ── 5 ──

func _steal() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["ned"])
	s.items.add("ned", "wallet")
	var pv: Dictionary = s.trade.preview("ned", {"wallet": 1}, {})
	var r: String = s.phil_steal("ned", {"wallet": 1}, {})
	var trust: int = s.world.rel_get("ned", "phil", "trust")
	_check(r == "" and int(pv["ability"]) == 30 and int(pv["alert_new"]) == 50 and bool(pv["caught"]) and s.items.count("phil", "wallet") == 1
		and int(s.world.stats["ned"]["alert"]) == Data.cfg_int("caught_alert") and trust == 40 + Data.cfg_int("caught_trust")
		and s.eval.test('acted("steal_caught", "ned") && acted("steal", "ned")', "phil") and _reacted(s, "ned caught"),
		"ST2·ST5·ST7·ST8 능력 30 < 예상 경계 50 → 지갑은 옮겨지고 들킴 · 경계 100 · 신뢰 40→%d · acted(steal_caught) · bark" % trust)
	s.close()
	s = _day()
	_gather(s, "church", ["ned"])
	s.items.add("ned", "wallet")
	s.world.stats["phil"]["dexterity"] = 70
	s.world.stats["phil"]["stealth"] = 50
	r = s.phil_steal("ned", {"wallet": 1}, {})
	_free(s)
	var alert1: int = int(s.world.stats["ned"]["alert"])
	s.items.add("phil", "poem_book")
	var pv2: Dictionary = s.trade.preview("ned", {}, {"poem_book": 1})
	var r2: String = s.phil_steal("ned", {}, {"poem_book": 1})
	_check(r == "" and alert1 == 50 and not s.eval.test('acted("steal_caught", "ned")', "phil") and int(pv2["alert_new"]) == 60 and not bool(pv2["caught"])
		and r2 == "" and s.items.count("ned", "poem_book") == 1 and s.eval.test('has("ned", "poem_book") && acted("slip", "ned")', "phil")
		and s.phil.busy_until == s.now + Data.cfg_int("steal_minutes"),
		"ST6 능력 60 ≥ 50 → 안 들킴 · 경계는 50으로 남음(안 내려감) → 몰래 넣기(시집 10) 예상 60 ≤ 60 · ST9 has(ned, poem_book) · acted(slip)")
	s.close()
	# 자는 피해자 (WT9)
	s = _day()
	_gather(s, "church", ["ned"])
	s.items.add("ned", "wallet")
	var ned: ActorState = s.actor("ned")
	ned.sleeping = true
	ned.take_snapshot()
	var pv3: Dictionary = s.trade.preview("ned", {"wallet": 1}, {})
	var refuse: String = s.trade_open("ned")
	_check(int(pv3["alert_eff"]) == 50 * Data.cfg_int("asleep_alert_pct") / 100 and not bool(pv3["caught"]) and refuse == "자는 중"
		and s.phil_steal("ned", {"wallet": 1}, {}) == "", "WT9 자는 피해자 경계 × %d%% = %d ≤ 30 → 훔침 · 자는 사람과 거래는 안 됨" % [Data.cfg_int("asleep_alert_pct"), int(pv3["alert_eff"])])
	s.close()


# ── 6 ──

func _witness() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["ned", "lucy", "claire", "radio"])
	s.items.add("ned", "wallet")
	s.world.stats["phil"]["dexterity"] = 80
	s.world.stats["phil"]["stealth"] = 40
	var claire: ActorState = s.actor("claire")
	claire.sleeping = true
	claire.take_snapshot()
	var lucy: ActorState = s.actor("lucy")
	var pv: Dictionary = s.trade.preview("ned", {"wallet": 1}, {})
	var ids: PackedStringArray = []
	for w: Dictionary in pv["witnesses"]:
		ids.append("%s %d %s" % [w["id"], int(w["value"]), w["sees"]])
	var lucy_w: Dictionary = (pv["witnesses"] as Array).filter(func(w: Dictionary) -> bool: return w["id"] == "lucy")[0]
	_check(ids.size() == 1 and int(lucy_w["value"]) == 30 + 20 * 50 / 100 and not bool(lucy_w["sees"]),
		"WT1 목격자 = 깨어 있는 NPC만 (피해자·자는 클레어·라디오 제외) · WT3 루시 30 + 20×50%% = 40 ≤ 은신 40 → 못 봄 %s" % str(ids))
	s.world.stats["phil"]["stealth"] = 35
	var pv2: Dictionary = s.trade.preview("ned", {"wallet": 1}, {})
	lucy.talking = true
	var pv3: Dictionary = s.trade.preview("ned", {"wallet": 1}, {})
	lucy.talking = false
	var r: String = s.phil_steal("ned", {"wallet": 1}, {})
	_check(bool(pv2["witnesses"][0]["sees"]) and not bool(pv3["witnesses"][0]["sees"]) and r == ""
		and s.eval.test('saw("lucy", "steal", "ned") && saw("lucy", "steal")', "lucy") and s.world.rel_get("lucy", "phil", "trust") == 20 + Data.cfg_int("saw_trust")
		and _reacted(s, "lucy saw") and not s.eval.test('acted("steal_caught", "ned")', "phil"),
		"WT5 은신 35 < 40 → 루시 봄 · WT4 대화 중이면 −30 → 못 봄 · WT7 본 결과: 훔치기는 성공 · saw(lucy, steal, ned) · 신뢰 %d · bark" % s.world.rel_get("lucy", "phil", "trust"))
	s.close()


# ── 7 ──

func _boxes() -> void:
	var s: Sim = _day()
	var box: String = "box_piano_acad_lesson_shelf"
	_gather(s, "piano_acad_lesson", ["maria"])
	var poem: int = s.items.count(box, "poem_book")
	var r: String = s.phil_box_move(box, {"poem_book": 1}, {})
	_check(poem == 1 and r == "" and s.items.count("phil", "poem_book") == 1 and s.eval.test('acted("box_take", "box_piano_acad_lesson_shelf") && acted("steal_caught", "maria")', "phil")
		and int(s.world.stats["maria"]["alert"]) == Data.cfg_int("caught_alert"),
		"BX9 주인(마리아)이 보는 앞에서 꺼내기 = 경계 게이지 30 + 10 > 능력 30 → 들킴 · acted(box_take, 보관함)")
	s.close()
	s = _day()
	_gather(s, "piano_acad_lesson", ["lucy"])
	r = s.phil_box_move(box, {"poem_book": 1}, {})
	_check(r == "" and s.eval.test('saw("lucy", "box_take", "box_piano_acad_lesson_shelf")', "lucy") and not s.eval.test('acted("steal_caught", "maria")', "phil"),
		"BX9 주인이 없어도 다른 목격자 판정 — 루시 30 + 5 > 30 → saw(lucy, box_take)")
	s.close()
	s = _day()
	_gather(s, "hospital", ["lucy"])
	s.world.stats["phil"]["dexterity"] = 50
	var picked: String = s.phil_box_unlock("box_hospital_cabinet", "pick")
	_check(picked == "" and s.eval.test('saw("lucy", "pick_lock", "box_hospital_cabinet")', "lucy"),
		"WT3 자물쇠 따기 목격 — 루시 30 + 20×50%% = 40 > 은신 30 → saw(lucy, pick_lock)")
	s.close()


# ── 8 ──

func _ground() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["bruce", "frank"])
	s.items.put_ground("church", "cash_bag", 1, "", NAN, NAN, "bruce")
	s.actor("bruce").talking = true  # 주인은 대화 중 (30 − 30 + 30 = 30 ≤ 30)
	var r: String = s.phil_pickup("cash_bag")
	_check(r == "" and s.eval.test('acted("steal", "bruce") && acted("pickup", "cash_bag")', "phil") and s.eval.test('saw("frank", "steal", "bruce")', "frank")
		and _reacted(s, "frank saw") and not _reacted(s, "bruce caught") and int(s.world.stats["phil"]["stealth"]) == 33
		and s.phil.busy_until == s.now + Data.cfg_int("steal_minutes"),
		"주인 있는 바닥 아이템 줍기 = 훔치기 (판단 G6c) — 대화 중인 주인 브루스 못 봄 · 프랭크 60+30 > 30 봄 · 은신 +3 (rob_stealth_gain) %s" % str(s.trade.reacts))
	s.close()
	s = _day()
	_gather(s, "church", ["bruce"])
	s.items.put_ground("church", "cash_bag", 1, "", NAN, NAN, "bruce")
	s.phil_pickup("cash_bag")
	_check(_reacted(s, "bruce caught") and s.eval.test('acted("steal_caught", "bruce")', "phil"), "주인이 보면 들킴 (ST8) — 브루스 30 + 30 > 30")
	s.close()


# ── 9 ──

func _woken() -> void:
	var s: Sim = _day()
	_gather(s, "church", ["ned"])
	var ned: ActorState = s.actor("ned")
	ned.sleeping = true
	ned.action = "sleep"
	ned.take_snapshot()
	var anger: int = int(s.world.stats["ned"]["anger"])
	var r: String = s.phil_act("wake_npc", "ned")
	_check(r == "" and not ned.sleeping and int(s.world.stats["ned"]["anger"]) == anger + Data.cfg_int("woken_anger") and _reacted(s, "ned woken"),
		"WT11 깨우기 — 분노 +%d · bark · 잠깐 깸 (%s)" % [Data.cfg_int("woken_anger"), r])
	s.close()


# ── 10 ──

func _growth() -> void:
	var s: Sim = _day()
	var ex: Array = Data.row("player_action", "exercise").get("effect_x", [])
	var str0: int = int(s.world.stats["phil"]["strength"])
	for _i: int in 4:
		Effects.apply_all(s, ex, "phil", "", "시험 운동")
	var fat: int = int(s.world.stats["phil"]["fatigue"])
	_check(int(s.world.stats["phil"]["strength"]) == str0 + Data.cfg_int("grow_cap_per_loop") and fat == 80 and s.trade.notes.size() == 1
		and s.trade.notes[0].contains("오늘은 더 늘지 않는다"),
		"GR1·GR2 운동 4번 → 힘 +%d까지 (루프당 한도) · 피로(body)는 한도 없음 %d · 힌트 %s" % [Data.cfg_int("grow_cap_per_loop"), fat, str(s.trade.notes)])
	var p: int = s.trade.grow("piano", 5)
	s.world.mem["maria_student"] = true
	s.world.begin_minute()  # 분 시작 기록에 넣음 (식은 분 시작 값을 읽음 TR13)
	var p2: int = s.trade.grow("piano", 5)
	s.world.stats["phil"]["speech"] = 59
	var sp: int = s.trade.grow("speech", 3)
	_check(p == 0 and s.trade.notes[1].contains("가르쳐") and p2 == 3 and s.trade.cap("piano") == 100 and sp == 1 and int(s.world.stats["phil"]["speech"]) == 60,
		"GR3 피아노 상한 0 → 마리아 제자면 100 (레슨 +5는 루프당 3에 잘림) · 화술 59 + 3 → 상한 60")
	s.close()
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	s = g.start_day("player")
	_check(s.trade.grown.is_empty(), "GR5 새 루프는 성장량을 다시 셈")
	s.close()


# ── 11 ──

func _replay() -> void:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = _day_of(g)
	_in_step(s, func() -> String: return s.phil_trade("ned", [{"item": "coffee", "n": 1, "dir": "gift"}]))
	_drive(s, s.now + Data.cfg_int("trade_minutes") + 1)
	var near: PackedStringArray = s.people_near()
	_in_step(s, func() -> String: return s.phil_steal("ned", {"coffee": 1}, {}))
	_drive(s, s.now + 3)
	var dg: String = s.digest()
	var log: Array = s.replay_log.duplicate(true)
	var steps: int = s.step_count
	s.close()
	var s2: Sim = _day_of(g)
	var note: String = s2.replay(JSON.to_native(JSON.from_native(log)), steps)
	_check(note == "" and s2.digest() == dg and s2.eval.test('gifted("coffee", "ned") && acted("steal", "ned")', "phil") and s2.items.count("phil", "coffee") == 1,
		"SV3 재현 — 선물·훔치기 입력 · 세상 요약 같음 (재고·성장·관계 포함) · 곁 %s %s" % [str(near), note])
	s2.close()


## 재현 시험용 하루 — 06:00 기록 밖에서 네드를 필 방에 데려다 놓음 (두 하루가 같게)
func _day_of(g: GameState) -> Sim:
	var s: Sim = g.start_day("player")
	s.talk_auto = false
	_gather(s, "lodg_rm1", ["ned"])
	s.items.add("phil", "coffee")
	return s


# ── 12 ──

func _rob_day() -> void:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = g.start_day("player")
	s.talk_auto = true
	_drive(s, 11 * 60 + 30)
	s.phil.place = "piano_acad_front"
	s.phil.moving = false
	s.phil.action = ""
	s.phil.busy_until = -1
	s.items.add("phil", "rookie_card")
	_drive(s, 11 * 60 + 43)
	var drop: String = s.phil_drop("rookie_card")
	_drive(s, 11 * 60 + 46)  # 11:45 분을 처리한 뒤 = 11:46 분의 시작 — 브루스가 토미와 말하는 중 (분 처리 사이 입력)
	var frank: ActorState = s.actor("frank")
	var bruce: ActorState = s.actor("bruce")
	var near: PackedStringArray = s.people_near()
	var pv: Array[Dictionary] = s.trade.witnesses(60, "")
	var seen: PackedStringArray = []
	for w: Dictionary in pv:
		seen.append("%s %d%s" % [w["id"], int(w["value"]), "🔴" if bool(w["sees"]) else "🟢"])
	print("    [털기] 11:46 곁 %s · frank node %s · bruce %s · 목격 %s · 바닥 %s" % [str(near), frank.node(), bruce.action, ", ".join(seen), str(s.items.on_ground("piano_acad_front"))])
	var r: String = s.phil_pickup("cash_bag")
	_drive(s, 12 * 60 + 5)
	var robbed: bool = bool(s.world.vars.get("truck_robbed", false))
	for l: String in s.log_lines:
		if l.contains("cash_bag") or l.contains("훔치기") or l.contains("on_card") or l.contains("b_lost") or (l.contains("bruce") and l.contains("실패")):
			print("    [털기] " + l)
	_check(drop == "" and r == "" and seen.size() > 0 and not seen.has("🔴") and s.items.count("phil", "cash_bag") == 1
		and int(s.world.stats["phil"]["stealth"]) == 33 and robbed and s.trade.reacts.is_empty(),
		"plan 8.3 돈가방 털기 — 11:43 카드 떨어뜨림 → 프랭크 넋 놓음 · 11:45~46 토미 틈에 줍기 → 목격 0 · 은신 30→33 · 12:00 truck_robbed (%s)" % ", ".join(seen))
	var errs: PackedStringArray = s.errors + s.eval.errors
	_check(errs.is_empty(), "털기 하루 오류 0 %s" % str(errs.slice(0, 3)))
	s.close()


# ── 도우미 ──

## 자유 단계 하루 (레일이 필을 데려가지 않게)
func _day() -> Sim:
	var g: GameState = GameState.new()
	g.mem["rail_stage"] = 7
	var s: Sim = g.start_day("player")
	s.talk_auto = false
	return s


## 필과 ids를 그 장소에 모음 · 그 장소의 다른 사람은 숨김 · 분 시작 기록도 맞춤 (목격자 판정은 snap)
func _gather(s: Sim, place: String, ids: Array) -> void:
	s.phil.place = place
	for a: ActorState in s.actors:
		if ids.has(a.id):
			a.place = place
			a.moving = false
			a.road = ""
			a.shown = true
			a.sleeping = false
		elif a.place == place or a.moving:
			a.shown = false
		a.take_snapshot()
	s.phil.take_snapshot()


## 확정 뒤 묶임을 풂 (같은 분에 여러 번 시험)
func _free(s: Sim) -> void:
	s.phil.action = ""
	s.phil.busy_until = -1
	for a: ActorState in s.actors:
		a.talk_until = -1


func _reacted(s: Sim, key: String) -> bool:
	for l: String in s.trade.reacts:
		if l.contains(key):
			return true
	return false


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


func _drive(s: Sim, until: int) -> void:
	var guard: int = 0
	while s.now < until and guard < 2000:
		guard += 1
		if s.talk != null or s.cut != null:
			_settle(s)
		else:
			s.step()


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
		print("  ✓ " + label)
	else:
		_fails += 1
		print("  ✗ " + label)
