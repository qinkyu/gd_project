class_name Trade
extends RefCounted
## 거래·상점·훔치기·목격자·내장 반응·성장 한도 (system 5.4 XC·TD·SH·ST·BX9 · 5.5 WT · 5.2 GR · G6c)
## 판정은 모두 문턱 — 주사위 없음 (5.2) · 목격자는 확정한 분의 시작 상태로 (WT5 · TR13)
## 필 입력은 분 처리 사이에 오므로 "확정한 분의 시작 상태" = 지금 상태(public_state) — snap은 지난 분 시작이라 쓰지 않음
## 필 입력 함수(재실행 기록)는 Sim에 있음 — 여기는 규칙과 상태만

const CRIME_ITEM: String = "cash_bag"  # 돈가방 털기 — 훔치는 순간 은신 +cfg.rob_stealth_gain (plan 8.3)

var sim: Sim
var stock: Dictionary = {}  # "상점|아이템" → 남은 개수 (SH7 — 재고 칸이 있는 상품만 · 매 루프)
var grown: Dictionary = {}  # 스탯 → 이 루프에 오른 양 (GR2)
var gifted: Dictionary = {}  # "아이템|대상" → true (PI5 · 루프마다)
var reacts: PackedStringArray = []  # 내장 반응 기록 "HH:MM 인물 반응 — 대사" (시험·화면)
var notes: PackedStringArray = []  # 성장이 막힌 기록 "HH:MM 스탯 — 문구" (GR2·GR4 힌트)
var negotiating: Dictionary = {}  # 협상 대화 중 {npc, shop} (SH9)
var negotiated: Dictionary = {}  # 마지막 협상 결과 {npc, shop, ok} — 화면이 교환 화면을 다시 엶 (SH10)


func _init(owner: Sim) -> void:
	sim = owner


## 루프 시작 — 재고·성장량·선물 기록을 되돌림 (SH7 · GR2)
func reset() -> void:
	stock.clear()
	grown.clear()
	gifted.clear()
	reacts.clear()
	notes.clear()
	negotiating = {}
	negotiated = {}
	for r: Dictionary in Data.sheet("shop_item"):
		if r.has("stock"):
			stock["%s|%s" % [r["shop"], r["item"]]] = int(r["stock"])


func to_dict() -> Dictionary:
	return {"stock": stock, "grown": grown, "gifted": gifted}


# ── 상점 (SH · XC5) ──

## 영업 중인가 — 판매자가 한 명이라도 그 장소에 있음 (SH4) 그리고 상점 cond (SH5)
func shop_open(shop: String) -> bool:
	var s: Dictionary = Data.row("shop", shop)
	if s.is_empty():
		return false
	var here: bool = false
	for id: Variant in s.get("seller", []):
		var a: ActorState = sim.actor(str(id))
		if a != null and a.shown and not a.moving and a.place == str(s["place"]):
			here = true
	return here and sim.eval.test(str(s.get("cond_x", "")), "", "", "shop:%s cond" % shop)


## 상점 칸 — 그 NPC가 판매자인 상점마다 {id, name, open, closed_talk, goods} (XC5 · SH9)
## open = 영업 중 · 필과 판매자가 그 가게에 있음 · goods = [{item, price, left(-1 = 무한)}]
func shops_of(npc: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a: ActorState = sim.actor(npc)
	if a == null:
		return out
	for s: Dictionary in Data.sheet("shop"):
		if not (s.get("seller", []) as Array).has(npc):
			continue
		var id: String = str(s["id"])
		var open: bool = shop_open(id) and a.place == str(s["place"]) and sim.phil.place == str(s["place"])
		out.append({"id": id, "name": str(s.get("name", id)), "open": open,
			"closed_talk": "" if open else str(s.get("closed_talk", "")), "goods": goods(id) if open else []})
	return out


## 보이는 상품 (SH5 — 상품 cond까지)
func goods(shop: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in Data.sheet("shop_item"):
		if str(r["shop"]) != shop:
			continue
		if not sim.eval.test(str(r.get("cond_x", "")), "", "", "shop_item:%s cond" % str(r.get("_line", ""))):
			continue
		var key: String = "%s|%s" % [shop, r["item"]]
		out.append({"item": str(r["item"]), "price": shop_price(shop, str(r["item"])), "left": int(stock.get(key, -1))})
	return out


## 상점 가격 = (상품 price · 비면 기준 가격) × price_pct% (SH7·SH13 — 버림)
func shop_price(shop: String, item: String) -> int:
	var base: int = int(Items.info(item).get("price", 0))
	for r: Dictionary in Data.sheet("shop_item"):
		if str(r["shop"]) == shop and str(r["item"]) == item and r.has("price"):
			base = int(r["price"])
	var pct: Dictionary = Data.row("shop", shop).get("price_pct_x", {})
	var p: int = 100
	if not pct.is_empty():
		var on: bool = str(pct["cond_x"]) == "" or sim.eval.test(str(pct["cond_x"]), "", "", "shop:%s price_pct" % shop)
		p = int(pct["a"]) if on else int(pct["b"])
	return base * p / 100


## 상점이 사들이는가 — 그 상점이 파는 아이템뿐 (TD5)
func shop_buys(shop: String, item: String) -> bool:
	for r: Dictionary in Data.sheet("shop_item"):
		if str(r["shop"]) == shop and str(r["item"]) == item:
			return true
	return false


# ── 개인 거래 가격 (TD2·TD3·XC4) ──

## NPC 소지품을 사는 가격 — 기준 가격 · 장착품이면 × equip_price_pct% · 가격이 없으면 -1 (못 삼)
func buy_price(npc: String, item: String) -> int:
	var info: Dictionary = Items.info(item)
	if not info.has("price"):
		return -1
	var p: int = int(info["price"])
	if sim.items.is_worn(npc, item) and sim.items.count(npc, item) <= 1:
		p = p * Data.cfg_int("equip_price_pct") / 100
	return p


## 파는 가격 — 기준 가격 × sell_pct% (버림) · no_sell·가격 없음이면 -1 (TD3)
func sell_price(item: String) -> int:
	var info: Dictionary = Items.info(item)
	if bool(info.get("no_sell", false)) or not info.has("price"):
		return -1
	return int(info["price"]) * Data.cfg_int("sell_pct") / 100


func money(who: String) -> int:
	return int((sim.world.stats.get(who, {}) as Dictionary).get("money", 0))


func _add_money(who: String, n: int) -> void:
	sim.world.stats[who]["money"] = money(who) + n


# ── 대상 NPC (XC6 — 말 걸기 규칙) ──

## 대상 노드의 주관자와 player_talk 방식 (absorb · pause · block)
func _owner_mode(a: ActorState) -> Array:
	var owner: ActorState = a
	if a.group_of != "" and sim.actor(a.group_of) != null:
		owner = sim.actor(a.group_of)
	var r: Dictionary = owner.rows[owner.pc] if owner.pc >= 0 and owner.pc < owner.rows.size() else {}
	return [owner, str(Data.row("action", str(r.get("action", "end"))).get("player_talk", "absorb"))]


## 거래·훔치기를 열 수 있는가 — "" = 됨 · steal이면 자는 사람도 됨 (WT9)
func target_block(npc: String, steal: bool) -> String:
	var a: ActorState = sim.actor(npc)
	if a == null or a.is_event or str(Data.row("character", npc).get("kind", "")) != "npc":
		return "없는 인물"
	var why: String = sim.phil_block()
	if why != "":
		return why
	if sim.phil.moving:
		return "걷는 중"
	if sim.phil_busy() or a.talk_until > sim.now:
		return "대화 중"
	if sim.combat != null and sim.combat.active():
		return "싸우는 중"
	if not sim.near(npc, sim.phil.id, sim.phil.id):
		return "곁에 없음"
	if a.sleeping and not steal:
		return "자는 중"
	if str(_owner_mode(a)[1]) == "block":
		return "지금은 안 됨"
	return ""


## 거래 거절 (TD6) — 신뢰가 cfg.trade_trust_min 미만
func trade_refused(npc: String) -> bool:
	return sim.world.rel_get(npc, sim.phil.id, "trust") < Data.cfg_int("trade_trust_min")


## 확정 뒤 대상이 묶임 — 말 걸기와 같게 (absorb = 노드 시간에 포함 · pause = 그만큼 미룸 · XC6)
func hold(npc: String, m: int) -> void:
	var a: ActorState = sim.actor(npc)
	if a == null or m <= 0:
		return
	var om: Array = _owner_mode(a)
	var owner: ActorState = om[0]
	var ids: Array = [owner.id]
	if sim.groups.is_open(owner.id):
		ids.append_array((sim.groups.groups[owner.id]["members"] as Dictionary).keys())
	for id: Variant in ids:
		var b: ActorState = sim.actor(str(id))
		if b == null:
			continue
		b.talk_until = sim.now + m
		b.talking = true
		if b.moving and str(om[1]) == "pause":
			b.leg_start += m
			b.leg_end += m
	if str(om[1]) == "pause" and owner.busy_until >= 0:
		owner.busy_until += m


# ── 거래 확정 (TD · XC · PI5) ──

## moves = [{item, n, dir: buy | sell | gift, shop: ""}] · "" = 됨
## buy = NPC(또는 상점)에게서 삼 · sell = NPC(또는 상점)에게 팖 · gift = 돈 없이 줌 (PI5)
func do_trade(npc: String, moves: Array) -> String:
	if moves.is_empty():
		return "옮길 것 없음"
	var shops: Dictionary = {}
	for s: Dictionary in shops_of(npc):
		if bool(s["open"]):
			shops[s["id"]] = s
	var phil_id: String = sim.phil.id
	var phil_pay: int = 0  # 필이 내는 돈 (음수 = 받음)
	var npc_pay: int = 0  # NPC가 개인 돈으로 내는 돈 (음수 = 받음 · 상점은 돈 무한 TD5)
	var d_phil: Dictionary = {}
	var need_npc: Dictionary = {}
	var need_phil: Dictionary = {}
	var need_stock: Dictionary = {}
	for mv: Variant in moves:
		var m: Dictionary = mv
		var item: String = str(m.get("item", ""))
		var n: int = maxi(1, int(m.get("n", 1)))
		var shop: String = str(m.get("shop", ""))
		match str(m.get("dir", "")):
			"buy":
				if shop != "":
					if not shops.has(shop):
						return "영업 종료"
					var g: Dictionary = {}
					for x: Dictionary in shops[shop]["goods"]:
						if str(x["item"]) == item:
							g = x
					if g.is_empty():
						return "파는 물건이 아님"
					var key: String = "%s|%s" % [shop, item]
					need_stock[key] = int(need_stock.get(key, 0)) + n
					if int(g["left"]) >= 0 and int(need_stock[key]) > int(g["left"]):
						return "재고 없음"
					phil_pay += int(g["price"]) * n
				else:
					var p: int = buy_price(npc, item)
					if p < 0:
						return "팔지 않음"
					need_npc[item] = int(need_npc.get(item, 0)) + n
					phil_pay += p * n
					npc_pay -= p * n
				d_phil[item] = int(d_phil.get(item, 0)) + n
			"sell":
				var sp: int = sell_price(item)
				if sp < 0:
					return "팔 수 없음"
				if shop != "":
					if not shops.has(shop) or not shop_buys(shop, item):
						return "사지 않음"
				else:
					npc_pay += sp * n
				need_phil[item] = int(need_phil.get(item, 0)) + n
				phil_pay -= sp * n
				d_phil[item] = int(d_phil.get(item, 0)) - n
			"gift":
				if bool(Items.info(item).get("no_sell", false)):
					return "선물할 수 없음"
				need_phil[item] = int(need_phil.get(item, 0)) + n
				d_phil[item] = int(d_phil.get(item, 0)) - n
			_:
				return "모르는 이동"
	for item: Variant in need_npc:
		if sim.items.count(npc, str(item)) < int(need_npc[item]):
			return "상대에게 없음"
	for item: Variant in need_phil:
		if sim.items.count(phil_id, str(item)) < int(need_phil[item]):
			return "소지품에 없음"
	if phil_pay > money(phil_id):
		return "돈이 모자람"  # TD4
	if npc_pay > money(npc):
		return "상대의 돈이 모자람"
	if not sim.items.fits(phil_id, d_phil):
		return "가방이 가득 참"
	var traded: bool = false
	for mv: Variant in moves:
		var m: Dictionary = mv
		var item: String = str(m["item"])
		var n: int = maxi(1, int(m.get("n", 1)))
		var shop: String = str(m.get("shop", ""))
		match str(m["dir"]):
			"buy":
				if shop == "":
					sim.items.remove(npc, item, n)  # 장착품이면 슬롯이 빔 (XC4)
				sim.items.add(phil_id, item, n)
				traded = true
			"sell":
				sim.items.remove(phil_id, item, n)  # 필 장착품은 자동 해제 (XC8)
				if shop == "":
					sim.items.add(npc, item, n)
				traded = true
			"gift":
				sim.items.remove(phil_id, item, n)
				sim.items.add(npc, item, n)
				gifted["%s|%s" % [item, npc]] = true
				gifted["%s|" % item] = true
	for key: Variant in need_stock:
		if stock.has(key):
			stock[key] = int(stock[key]) - int(need_stock[key])
	_add_money(phil_id, -phil_pay)
	_add_money(npc, -npc_pay)
	if traded:
		_acted("trade", npc)
	var m_t: int = Data.cfg_int("trade_minutes")
	sim.log_event(sim.phil, "거래 %s — %s · 필 돈 %+d · %d분" % [npc, str(moves), -phil_pay, m_t])
	_busy(m_t)
	hold(npc, m_t)
	return ""


# ── 훔치기·몰래 넣기 (ST · XC4) ──

## 경계에 더하는 값 — 담은 아이템 alert_cost 합 · NPC 장착품은 × equip_alert_pct% (ST4)
func alert_cost(victim: String, take: Dictionary, slip: Dictionary) -> int:
	var c: int = 0
	for item: Variant in take:
		var one: int = int(Items.info(str(item)).get("alert_cost", 0))
		var n: int = int(take[item])
		var worn: int = 1 if victim != "" and sim.items.is_worn(victim, str(item)) and int((sim.items.bag.get(victim, {}) as Dictionary).get(item, 0)) < n else 0
		c += one * (n - worn) + one * worn * Data.cfg_int("equip_alert_pct") / 100
	for item: Variant in slip:
		c += int(Items.info(str(item)).get("alert_cost", 0)) * int(slip[item])
	return c


## 목격 수치에 쓰는 아이템 값 — alert_cost 합 그대로 (WT3)
static func item_cost(take: Dictionary, slip: Dictionary) -> int:
	var c: int = 0
	for d: Dictionary in [take, slip]:
		for item: Variant in d:
			c += int(Items.info(str(item)).get("alert_cost", 0)) * int(d[item])
	return c


## 필의 소매치기 능력 = (최종 손재주 + 최종 은신) ÷ 2 (ST2)
func ability() -> int:
	return (sim.stat(sim.phil.id, "dexterity") + sim.stat(sim.phil.id, "stealth")) / 2


## 미리 보기 (ST5·WT6) — victim = 경계 게이지를 쓰는 사람("" = 없음 · 바닥·주인 없는 보관함)
## {alert_now, alert_new, alert_eff, ability, caught, witnesses: [{id, value, sees}], stealth}
func preview(victim: String, take: Dictionary, slip: Dictionary, wit_cost: int = -1) -> Dictionary:
	var now_a: int = sim.stat(victim, "alert") if victim != "" else 0
	var new_a: int = now_a + alert_cost(victim, take, slip)
	var eff: int = new_a
	if victim != "" and sim.actor(victim).sleeping:
		eff = new_a * Data.cfg_int("asleep_alert_pct") / 100  # WT9
	var ab: int = ability()
	return {"alert_now": now_a, "alert_new": new_a, "alert_eff": eff, "ability": ab,
		"caught": victim != "" and eff > ab, "stealth": sim.stat(sim.phil.id, "stealth"),
		"witnesses": witnesses(item_cost(take, slip) if wit_cost < 0 else wit_cost, victim)}


## 목격자 (WT1~WT5) — 필과 같은 공간 · 보이는 · 깨어 있는 NPC · 피해자 제외
## 목격 수치 = 최종 관찰력 + 값 × witness_cost_pct% − (대화 중 witness_talk_pen) · > 필 최종 은신이면 봄
func witnesses(cost: int, victim: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var stealth: int = sim.stat(sim.phil.id, "stealth")
	var here: String = sim._spot(sim.phil.public_state())
	for a: ActorState in sim.actors:
		var id: String = a.id
		if a.is_event or not a.shown or id == victim or str(Data.row("character", id).get("kind", "")) != "npc":
			continue
		if a.sleeping or sim._spot(a.public_state()) != here:
			continue  # 같은 공간(RM9)의 깨어 있는 사람만
		var v: int = sim.stat(id, "perception") + cost * Data.cfg_int("witness_cost_pct") / 100
		if talking(a):
			v -= Data.cfg_int("witness_talk_pen")  # WT4 산만함
		out.append({"id": id, "value": v, "sees": v > stealth})
	return out


## 대화 중인가 (WT4) — 필과의 대화 · NPC끼리 talk 노드(주관자·참여자)
func talking(a: ActorState) -> bool:
	if a.talking or a.action == "talk":
		return true
	var head: ActorState = sim.actor(a.group_of)
	return head != null and head.action == "talk"


## 훔치기·몰래 넣기 확정 (ST1·ST6~ST9) — take = 훔칠 것 · slip = 몰래 넣을 것
func do_steal(victim: String, take: Dictionary, slip: Dictionary) -> String:
	if take.is_empty() and slip.is_empty():
		return "옮길 것 없음"
	var phil_id: String = sim.phil.id
	var d_phil: Dictionary = {}
	for item: Variant in take:
		if sim.items.count(victim, str(item)) < int(take[item]):
			return "상대에게 없음"
		d_phil[item] = int(d_phil.get(item, 0)) + int(take[item])
	for item: Variant in slip:
		if sim.items.count(phil_id, str(item)) < int(slip[item]):
			return "소지품에 없음"
		d_phil[item] = int(d_phil.get(item, 0)) - int(slip[item])
	if not sim.items.fits(phil_id, d_phil):
		return "가방이 가득 참"
	var pv: Dictionary = preview(victim, take, slip)
	var cost: int = alert_cost(victim, take, slip)
	for item: Variant in take:
		sim.items.remove(victim, str(item), int(take[item]))
		sim.items.add(phil_id, str(item), int(take[item]))
	for item: Variant in slip:
		sim.items.remove(phil_id, str(item), int(slip[item]))  # 몰래 넣은 것은 NPC가 모름 (ST9)
		sim.items.add(victim, str(item), int(slip[item]))
	sim.world.stats[victim]["alert"] = int(sim.world.stats[victim].get("alert", 0)) + cost  # ST6 — 루프 끝까지 안 내려감
	var acts: PackedStringArray = []
	if not take.is_empty():
		acts.append("steal")
	if not slip.is_empty():
		acts.append("slip")
	_judged(acts, victim, pv)
	if bool(pv["caught"]):
		react(victim, "caught")  # ST7·ST8 — 아이템은 이미 옮겨짐
	if take.has(CRIME_ITEM):
		grow("stealth", Data.cfg_int("rob_stealth_gain"), "돈가방 털기")
	var m: int = Data.cfg_int("steal_minutes")
	sim.log_event(sim.phil, "%s %s — 훔침 %s · 넣음 %s · 경계 %d→%d / 능력 %d%s · %d분" % ["·".join(acts), victim,
		str(take), str(slip), int(pv["alert_now"]), int(pv["alert_eff"]), int(pv["ability"]), " 들킴" if bool(pv["caught"]) else "", m])
	_busy(m)
	hold(victim, m)
	return ""


## 주인 있는 바닥 아이템을 줍기 = 훔치기 (**판단 G6c** · PI1 — 돈가방 털기 plan 8.3)
## 주인 손에 없으니 경계 게이지는 없음 · 주인도 목격자로 셈 → 주인이 보면 들킴(ST8) · 다른 사람이 보면 saw
func steal_ground(owner: String, item: String) -> void:
	var cost: int = item_cost({item: 1}, {})
	var wit: Array[Dictionary] = witnesses(cost, "")
	_acted("steal", owner)
	_acted("steal", item)
	for w: Dictionary in wit:
		if not bool(w["sees"]):
			continue
		_saw(str(w["id"]), "steal", owner)
		react(str(w["id"]), "caught" if str(w["id"]) == owner else "saw")
	if item == CRIME_ITEM:
		grow("stealth", Data.cfg_int("rob_stealth_gain"), "돈가방 털기")
	var seen: PackedStringArray = []
	for w: Dictionary in wit:
		seen.append("%s %d%s" % [w["id"], int(w["value"]), "🔴" if bool(w["sees"]) else "🟢"])
	sim.log_event(sim.phil, "훔치기(바닥) %s의 %s — 은신 %d · 목격 [%s]" % [owner, item, sim.stat(sim.phil.id, "stealth"), ", ".join(seen)])
	_busy(Data.cfg_int("steal_minutes"))


## 보관함 꺼내기·넣기 판정 (BX9) — 주인이 같은 공간이면 꺼내기 = 경계 게이지 · 넣기 = 몰래 넣기 · 다른 목격자는 늘
## 주인이 없거나 필 것이면 판정 없음 (**판단 G6c**: 주인 없는 보관함은 범행이 아님)
func box_judge(box: String, take: Dictionary, put: Dictionary) -> void:
	var owner: String = str(Data.row("container", box).get("owner", ""))
	if owner == "" or owner == sim.phil.id:
		return
	var o: ActorState = sim.actor(owner)
	var victim: String = owner if o != null and o.shown and not o.sleeping and sim._spot(o.public_state()) == sim._spot(sim.phil.public_state()) else ""
	var pv: Dictionary = preview(victim, take, put)
	if victim != "":
		sim.world.stats[victim]["alert"] = int(sim.world.stats[victim].get("alert", 0)) + alert_cost(victim, take, put)
	var acts: PackedStringArray = []
	if not take.is_empty():
		acts.append("box_take")
	if not put.is_empty():
		acts.append("box_put")
	for act: String in acts:
		_acted(act, box)
	for w: Dictionary in pv["witnesses"]:
		if bool(w["sees"]):
			for act: String in acts:
				_saw(str(w["id"]), act, box)
			react(str(w["id"]), "saw")
	if bool(pv["caught"]):
		react(victim, "caught")
	if take.has(CRIME_ITEM):
		grow("stealth", Data.cfg_int("rob_stealth_gain"), "돈가방 털기")


## 몰래 하는 행동(witness stealth)·자물쇠 따기의 목격 판정 (WT3 — 아이템 대신 pick_witness_cost)
## **판단 G6c**: player_action의 stealth 행동은 모두 pick_witness_cost를 씀 (break_van 포함)
func act_judge(act: String, target: String) -> void:
	for w: Dictionary in witnesses(Data.cfg_int("pick_witness_cost"), ""):
		if bool(w["sees"]):
			_saw(str(w["id"]), act, target)
			react(str(w["id"]), "saw")


## 판정 결과 기록 — acted · 본 사람마다 saw + 반응 saw_crime (WT7·WT8)
func _judged(acts: PackedStringArray, victim: String, pv: Dictionary) -> void:
	for act: String in acts:
		_acted(act, victim)
	for w: Dictionary in pv["witnesses"]:
		if bool(w["sees"]):
			for act: String in acts:
				_saw(str(w["id"]), act, victim)
			react(str(w["id"]), "saw")


func _acted(act: String, target: String) -> void:
	sim.world.acted_today["%s|%s" % [act, target]] = true
	sim.world.acted_today["%s|" % act] = true


func _saw(who: String, act: String, target: String) -> void:
	sim.world.saw_today["%s|%s|%s" % [who, act, target]] = true
	sim.world.saw_today["%s|%s|" % [who, act]] = true


func _busy(m: int) -> void:
	if m > 0:
		sim.phil.action = "act"
		sim.phil.busy_until = sim.now + m


# ── 내장 반응 (ST8 · WT7 · WT11 · ID5) ──

## caught = 훔치다 들킴 · saw = 범행을 봄(saw_crime) · woken = 깨워짐 — 효과 + bark bk{번호}_{이름}
## **판단 G6c**: 효과·bark는 바로 · 그다음(신고·체포·되찾기)은 이 기록(acted·saw)을 읽는 트리거가 맡음
## woken은 call처럼 1분 깨어 있다가 남은 잠으로 돌아감 (TR9)
func react(who: String, kind: String) -> void:
	var a: ActorState = sim.actor(who)
	if a == null:
		return
	var st: Dictionary = sim.world.stats[who]
	match kind:
		"caught":
			sim.world.rel_add(who, sim.phil.id, "trust", Data.cfg_int("caught_trust"))
			st["anger"] = int(st.get("anger", 0)) + Data.cfg_int("caught_anger")
			st["alert"] = Data.cfg_int("caught_alert")
			_acted("steal_caught", who)
		"saw":
			sim.world.rel_add(who, sim.phil.id, "trust", Data.cfg_int("saw_trust"))
		"hit", "noticed":
			pass  # 맞음 · 엿듣기를 알아챔 — 효과는 부른 쪽에서 (bark만 · OH6)
		"woken":
			st["anger"] = int(st.get("anger", 0)) + Data.cfg_int("woken_anger")
			a.sleeping = false
			a.woke_until = sim.now + 1
	var bark: String = "bk%03d_%s" % [int(Data.row("character", who).get("sheet_num", 0)), kind]
	var text: String = sim.dialogue_text(bark)
	reacts.append("%s %s %s — %s" % [Sim.clock(sim.now), who, kind, text if text != "" else "(%s 없음)" % bark])
	sim.log_event(a, "내장 반응 %s — bark %s" % [kind, bark])


# ── 성장 한도 (GR1~GR3) ──

## 상한 phil_cap — 참인 것 중 가장 큰 값 · 비우면 max (GR3)
func cap(name: String) -> int:
	var s: Dictionary = Data.row("stat", name)
	var caps: Array = s.get("phil_cap_x", [])
	if caps.is_empty():
		return int(s.get("max", 100))
	var best: int = -1
	for c: Variant in caps:
		if str(c["cond_x"]) == "" or sim.eval.test(str(c["cond_x"]), "phil", "", "stat:%s phil_cap" % name):
			best = maxi(best, int(c["n"]))
	return best


## 필 기본값을 올림 — combat·skill만 한도 적용 (GR1) · 루프당 grow_cap_per_loop (GR2) · 상한 (GR3)
## 돌려줌: 실제로 오른 양
func grow(name: String, delta: int, why: String = "") -> int:
	var st: Dictionary = sim.world.stats[sim.phil.id]
	var base: int = int(st.get(name, 0))
	var group: String = str(Data.row("stat", name).get("group", ""))
	if delta <= 0 or group not in ["combat", "skill"]:
		st[name] = base + delta
		return delta
	var room_loop: int = Data.cfg_int("grow_cap_per_loop") - int(grown.get(name, 0))
	var room_cap: int = cap(name) - base
	var add: int = clampi(mini(delta, mini(room_loop, room_cap)), 0, delta)
	st[name] = base + add
	grown[name] = int(grown.get(name, 0)) + add
	if add < delta:
		var msg: String = "오늘은 더 늘지 않는다" if room_loop <= room_cap else "더 배우려면 누군가 가르쳐 줘야 할 것 같다"
		notes.append("%s %s — %s" % [Sim.clock(sim.now), name, msg])
		sim.log_event(sim.phil, "성장 막힘 %s +%d → +%d (%s%s)" % [name, delta, add, msg, "" if why == "" else " · " + why])
	return add
