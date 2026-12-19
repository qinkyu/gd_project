class_name ExprEval
extends RefCounted
## 조건식 실행 (system 4.5) — 변환기가 다시 쓴 '칸_x' 식을 Godot Expression으로 실행
## 입력 이름: time · loop · me(루틴 주인) · tgt(행동 대상). 나머지 이름은 아래 메서드
## 읽는 값은 분 시작 기록 — 자기 자신과 자기가 이번 분에 쓴 값만 바로 보임 (TR13-1·TR13-2)

const INPUTS: PackedStringArray = ["time", "loop", "me", "tgt"]

var sim: Sim
var errors: PackedStringArray = []
var _cache: Dictionary[String, Expression] = {}
var _me: String = ""


func _init(owner: Sim) -> void:
	sim = owner


## 식이 문법상 맞는지 (시험용)
func parse_error(text: String) -> String:
	var e: Expression = Expression.new()
	return "" if e.parse(text, INPUTS) == OK else e.get_error_text()


## 식을 실행해 참·거짓. 빈 식 = 참. 실행 오류는 errors에 쌓고 거짓
func test(text: String, me: String, tgt: String = "", where: String = "") -> bool:
	if text == "":
		return true
	return _truthy(run(text, me, tgt, where))


func run(text: String, me: String, tgt: String = "", where: String = "") -> Variant:
	var e: Expression = _cache.get(text)
	if e == null:
		e = Expression.new()
		if e.parse(text, INPUTS) != OK:
			_error("%s 식 문법: %s — %s" % [where, text, e.get_error_text()])
			return null
		_cache[text] = e
	var prev: String = _me  # 식 안에서 식을 부를 수 있음 (최종 스탯의 상태 보정 조건 CB4) — 끝나면 되돌림
	_me = me
	var result: Variant = e.execute([sim.now, sim.loop, me, tgt], self, false)
	_me = prev
	if e.has_execute_failed():
		_error("%s 식 실행: %s — %s" % [where, text, e.get_error_text()])
		return null
	return result


func _truthy(v: Variant) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String:
		return v != ""
	return true


func _error(msg: String) -> void:
	if not errors.has(msg):
		errors.append(msg)


# ── 식 안에서 부르는 이름 ──

## id.속성 — 상태값(4.5) 또는 스탯(4.17)
func v(id: String, attr: String) -> Variant:
	var a: ActorState = sim.actor(id)
	if a != null:
		var state: Dictionary = a.public_state() if id == _me else a.snap
		if state.has(attr):
			return state[attr]
	if attr == "state":
		return sim.world.read_door(id, _me)
	var st: Dictionary = sim.world.stats.get(id, {})
	if st.has(attr):
		return sim.stat(id, attr)  # 읽으면 최종값 (CB4 — 기본값 + 장착 + 상태 보정)
	_error("없는 상태값 %s.%s" % [id, attr])
	return null


## who.place == p — 이동 중이면 출발지·도착지 모두 참 (4.5)
func at(who: String, p: String) -> bool:
	var a: ActorState = sim.actor(who)
	if a == null:
		return false
	var s: Dictionary = a.public_state() if who == _me else a.snap
	if bool(s["moving"]):
		return s["from"] == p or s["to"] == p
	return s["place"] == p


func day(name: String) -> Variant:
	return sim.world.read_var(name, _me)


func mem(name: String) -> Variant:
	return sim.world.read_mem(name, _me)


func cfg(name: String) -> Variant:
	var row: Dictionary = Data.row("config", name)
	return row.get("value", 0)


## 지난 루프 결과 end.값 (4.17) — GameState가 넘겨줌 (첫 루프 = none)
func endv(name: String) -> Variant:
	return sim.last_end.get(name, {"reason": "none", "ending": ""}.get(name, 0))


## 같은 장소(이동 중이면 같은 길)에 있는가
func near(a: String, b: String) -> bool:
	return sim.near(a, b, _me)


func met(a: String, b: String) -> bool:
	var pair: String = "%s|%s" % ([a, b] if a < b else [b, a])
	return sim.world.met_today.has(pair)


func talked(dlg: String) -> bool:
	return sim.world.talked_today.has(dlg)


func ever_talked(dlg: String) -> bool:
	return sim.world.talked_ever.has(dlg) or talked(dlg)


## 이 루프에 그 선택지를 골랐는가 — 고르는 즉시 참 (CH10)
func chose(dlg: String, option: String) -> bool:
	return sim.world.chosen_today.has("%s|%s" % [dlg, option])


func ever_chose(dlg: String, option: String) -> bool:
	return sim.world.chosen_ever.has("%s|%s" % [dlg, option]) or chose(dlg, option)


## 아래는 행동·아이템 단계(G6)에서 채움 — 지금은 거짓·0 (acted·saw는 G4a 일부)


## 필이 이 루프에 그 행동을 했는가 (대상을 비우면 아무 대상)
func acted(act: String, target: String = "") -> bool:
	return sim.world.acted_today.has("%s|%s" % [act, target])


## 그 사람이 필의 그 행동을 봤는가 — witness always(그 자리 깨어 있는 모두) · stealth 판정에서 봄 (5.5 WT8 · G6c)
func saw(who: String, act: String, target: String = "") -> bool:
	return sim.world.saw_today.has("%s|%s|%s" % [who, act, target])


## 필이 이 루프에 그 아이템을 그 사람에게 선물했는가 (PI5 · 대상을 비우면 아무에게)
func gifted(item: String, target: String = "") -> bool:
	return sim.trade.gifted.has("%s|%s" % [item, target])


## 지금 싸우는 중인가 (CB2·CB9) — 필이면 상대가 있음 · NPC면 필과
func fighting(who: String) -> bool:
	var a: ActorState = sim.actor(who)
	return a != null and str((a.public_state() if who == _me else a.snap).get("fighting", "")) != ""


func asleep(who: String) -> bool:
	var a: ActorState = sim.actor(who)
	return a != null and bool((a.public_state() if who == _me else a.snap).get("sleeping", false))


## has(a, 아이템[, N]) — 사람·보관함이 N개 이상 (소지품 + 장착품 · 4.5)
func has(who: String, item: String, n: int = 1) -> bool:
	return sim.items.count(who, item) >= n


## equipped(a, 아이템) (IA8)
func equipped(who: String, item: String) -> bool:
	return sim.items.is_worn(who, item)


func key(who: String, place: String) -> bool:
	return sim.world.has_key(who, place)


## 끝난 방식 횟수 (LP4) — 지난 루프까지
func ends(reason: String) -> int:
	return int(sim.game.ends.get(reason, 0)) if sim.game != null else 0


func tie(a: String, b: String) -> String:
	var r: Dictionary = sim.world.rels.get("%s>%s" % [a, b], {})
	return str(r.get("tie", ""))


func rel(a: String, b: String, kind: String) -> int:
	return sim.world.rel_get(a, b, kind)


func count(c1: bool = false, c2: bool = false, c3: bool = false, c4: bool = false,
		c5: bool = false, c6: bool = false, c7: bool = false, c8: bool = false) -> int:
	var n: int = 0
	for c: bool in [c1, c2, c3, c4, c5, c6, c7, c8]:
		if c:
			n += 1
	return n
