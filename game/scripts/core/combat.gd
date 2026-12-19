class_name Combat
extends RefCounted
## 전투 (system 5.2 CB1~CB10 · PA4~PA8 · G6d) — 타격 · 맞은 반응(fight·flee·cower) · 실시간 전투 · 기절
## 전투는 "합" 단위 (G6d ⭐2 · CB3): 한 합 = cfg.ai_attack_sec초 → 1분 = 60 ÷ ai_attack_sec합
##   필 입력(phil_combat)이 한 합씩 진행 · 분 처리(fill_minute)가 이번 분의 남은 합을 "가만히"로 채움 → 화면·봇·재현이 같은 결과
##   NPC는 매 합 공격하거나 방어(ai_guard_pct% + 민첩 차 ÷ 2) — 확률은 루프·인물·합 번호로 정한 고정 시드 (같은 입력 → 같은 결과)
## 맞은 반응은 NPC마다 덧붙인 내장 행(react_rows)으로 call (priority react_priority · 끝나면 return으로 복귀 TR9)

const CHOICES: PackedStringArray = ["attack", "guard", "dodge", "idle", "flee"]  # 공격 · 방어 · 회피(구르기) · 가만히 · 벗어남(3D flee_distance)
const WORDS: Dictionary = {"attack": "공격", "guard": "방어", "dodge": "피하기", "idle": "가만히"}
const REACTS: PackedStringArray = ["fight", "flee", "cower", "return", "ko"]  # 내장 행 순서 (react_rows)

var sim: Sim
var foe: String = ""  # 지금 필과 싸우는 NPC ("" = 전투 없음)
var result: String = ""  # foe의 fight 노드가 읽음: "" 진행 · won(필 기절) · lost(NPC 짐) · fled(필이 벗어남)
var round_in_min: int = 0  # 이번 분에 지난 합 수
var rounds: int = 0  # 이 전투의 합 번호 (시드)
var hit_minute: int = -1  # 이 분에 타격 효과를 이미 적용함 (PA6 — 연타는 피해만, 효과·acted는 분마다 한 번)
var lines: PackedStringArray = []  # 합 기록 "HH:MM 합 n — …" (시험·화면)


func _init(owner: Sim) -> void:
	sim = owner


func reset() -> void:
	foe = ""
	result = ""
	round_in_min = 0
	rounds = 0
	hit_minute = -1
	lines.clear()


func to_dict() -> Dictionary:
	return {"foe": foe, "result": result, "r": round_in_min, "n": rounds, "hm": hit_minute}


static func rounds_per_min() -> int:
	return maxi(1, 60 / maxi(1, Data.cfg_int("ai_attack_sec")))


# ── 내장 반응 행 (CB1) ──

## NPC 루틴 끝에 덧붙이는 행 — on__fight · on__flee · on__cower · return · on__ko (행 번호는 base부터)
static func react_rows(base: int, home: String) -> Array[Dictionary]:
	var back: int = base + 3
	var common: Dictionary = {"next": back, "else": back, "fail": back}
	var out: Array[Dictionary] = []
	var fight: Dictionary = {"label": "on__fight", "action": "fight", "target": "phil", "duration": Data.cfg_int("fight_minutes"), "_line": "내장 fight"}
	var flee: Dictionary = {"label": "on__flee", "action": "move", "target": home, "_line": "내장 flee"}
	var cower: Dictionary = {"label": "on__cower", "action": "stay", "duration": Data.cfg_int("cower_minutes"), "anim": "cower", "_line": "내장 cower"}
	var ret: Dictionary = {"action": "return", "_line": "내장 return"}
	var ko: Dictionary = {"label": "on__ko", "action": "sleep", "duration": Data.cfg_int("npc_knockout_minutes"), "interruptible": false, "anim": "knocked_down", "_line": "내장 ko"}
	for r: Dictionary in [fight, flee, cower, ret, ko]:
		r.merge(common)
		out.append(r)
	ret["next"] = back + 1
	return out


## 내장 반응을 엶 — call · priority react_priority (쓰러짐은 그보다 1 높게 — 반응 중에도 쓰러짐)
## 더 높은 처리 구간 중이거나 끊김 막기면 열지 못함 → false
func react(a: ActorState, kind: String) -> bool:
	var base: int = a.rows.size() - REACTS.size()
	if base < 0 or str(a.rows[base].get("label", "")) != "on__fight":
		return false  # 내장 행이 없는 인물 (시험용 가짜 루틴)
	var row: int = base + REACTS.find(kind)
	if kind == "flee":
		var dest: String = a.home
		if dest == a.place or dest == "":
			var nb: PackedStringArray = sim.travel.neighbors(a.place)
			dest = nb[0] if not nb.is_empty() else a.place
		a.rows[row]["target"] = dest  # 도망 = 다른 장소로 (임시로 home · CB1)
	var prio: int = Data.cfg_int("react_priority") + (1 if kind == "ko" else 0)
	var t: Dictionary = {"id": "_react_" + kind, "mode": "call", "row": row, "priority": prio, "label": "on__" + kind, "force": kind == "ko"}
	if not sim.triggers._can_cut(a, t):
		sim.log_event(a, "내장 반응 %s 못 엶 (더 높은 처리 구간·끊김 막기)" % kind)
		return false
	if foe == a.id:
		stop()  # 싸우던 상대가 쓰러짐 — fight 노드를 떠남
	sim.triggers._fire(a, t)
	a.trig_used.erase(str(t["id"]))  # 내장 반응은 몇 번이든
	return true


## 맞았을 때 기본 반응 (CB1 ①) — 최종 호전성 fight_min 이상 맞섬 · flee_min 이상 도망 · 미만 웅크림
func hit_reaction(a: ActorState) -> String:
	var ag: int = sim.stat(a.id, "aggression")
	if ag >= Data.cfg_int("fight_min"):
		return "fight"
	if ag >= Data.cfg_int("flee_min"):
		return "flee"
	return "cower"


# ── 피해 (CB5) ──

func damage(attacker: String, defender: String, guarded: bool) -> int:
	var d: int = maxi(1, sim.stat(attacker, "attack") - sim.stat(defender, "defense") / maxi(1, Data.cfg_int("def_div")))
	if guarded:
		d /= maxi(1, Data.cfg_int("guard_div"))
	return d


func health(who: String) -> int:
	return sim.stat(who, "health")


func _hurt(who: String, d: int) -> void:
	var st: Dictionary = sim.world.stats[who]
	st["health"] = maxi(0, int(st.get("health", 0)) - d)


# ── 전투 (CB2·CB3·CB6) ──

## fight 노드 시작 — RoutineRunner가 부름
func start(npc: String) -> void:
	if foe != "" and foe != npc:
		stop()
	foe = npc
	result = ""
	rounds = 0
	sim.actor(npc).fighting = "phil"
	sim.phil.fighting = npc
	sim.log_event(sim.actor(npc), "전투 시작 — 필 (건강 %d / 필 %d)" % [health(npc), health(sim.phil.id)])


## fight 노드가 끝남 (결과를 읽은 뒤 · 끊김)
func stop() -> void:
	if foe == "":
		return
	var a: ActorState = sim.actor(foe)
	if a != null:
		a.fighting = ""
	sim.phil.fighting = ""
	foe = ""
	result = ""


func active() -> bool:
	return foe != "" and result == ""


## NPC가 이번 합에 방어하는가 — 고정 시드 (CB3)
func npc_guards(idx: int) -> bool:
	var pct: int = clampi(Data.cfg_int("ai_guard_pct") + (sim.stat(foe, "agility") - sim.stat(sim.phil.id, "agility")) / 2, 0, 90)
	var roll: int = absi(("%d|%s|%d" % [sim.loop, foe, idx]).hash()) % 100
	return roll < pct


## 필의 한 합 (입력) — "" = 됨 · 그 분의 합을 다 쓰면 "이번 분 끝" (분 처리를 기다림)
func phil_round(choice: String) -> String:
	if not active():
		return "싸우는 중이 아님"
	if not CHOICES.has(choice):
		return "모르는 동작"
	if choice == "flee":
		result = "fled"  # 3D — 상대에게서 flee_distance m 넘게 떨어짐 (CB6)
		_line("필이 %dm 넘게 벗어남 → fled" % Data.cfg_int("flee_distance"))
		return ""
	if round_in_min >= rounds_per_min():
		return "이번 분 끝"
	_round(choice)
	return ""


## 분 처리 (TR13 단계 4 앞) — 이번 분의 남은 합을 "가만히"로 · 필이 장소를 벗어나면 fled (CB6)
func fill_minute() -> void:
	if active():
		var a: ActorState = sim.actor(foe)
		if a == null or sim.phil.moving or sim.phil.place != a.place:
			result = "fled"
			_line("필이 벗어남 → fled")
		else:
			while active() and round_in_min < rounds_per_min():
				_round("idle")
	round_in_min = 0


func _round(choice: String) -> void:
	var me: String = sim.phil.id
	var guard: bool = npc_guards(rounds)
	var dealt: int = 0
	var taken: int = 0
	if choice == "attack":
		dealt = damage(me, foe, guard)
		_hurt(foe, dealt)
		_hit_effects(foe, "punch")
	if not guard and health(foe) > 0:
		taken = 0 if choice == "dodge" else damage(foe, me, choice == "guard")
		_hurt(me, taken)
	rounds += 1
	round_in_min += 1
	_line("합 %d — 필 %s%s · %s %s%s · 건강 필 %d / %s %d" % [rounds, WORDS[choice], "" if dealt == 0 else " −%d" % dealt, foe,
		"방어" if guard else "공격", "" if guard else " −%d" % taken, health(me), foe, health(foe)])
	_check_end()


## 끝 판정 (CB6) — NPC 건강 0 → 쓰러짐(lost) · 항복(lost) · 필 건강 0 → 필 기절(won)
func _check_end() -> void:
	var a: ActorState = sim.actor(foe)
	if health(foe) <= 0:
		result = "lost"
		_line("%s 쓰러짐" % foe)
		knock_out(a)
	elif health(foe) <= Data.cfg_int("surrender_health") and sim.stat(foe, "courage") < Data.cfg_int("surrender_courage"):
		result = "lost"
		_line("%s 항복" % foe)
	elif health(sim.phil.id) <= 0:
		result = "won"
		_line("필 기절")
		phil_knocked()


## 필 기절 (CB6 · LE4) — execute punched · 깨어나면 건강 ko_wake_health
func phil_knocked() -> void:
	sim.world.stats[sim.phil.id]["health"] = Data.cfg_int("ko_wake_health")
	sim.phil.moving = false
	sim.phil_execute("punched")


## NPC 쓰러짐 (CB6) — 내장 반응 ko(누워 있음) · {id}_knocked_out 변수가 있으면 참 · 깨어날 건강
## **판단 G6d**: 건강은 쓰러지는 순간 ko_wake_health로 (누워 있는 동안 다시 맞아도 또 쓰러지지 않게)
func knock_out(a: ActorState) -> void:
	if a == null:
		return
	var v: String = "%s_knocked_out" % a.id
	if not Data.row("variable", v).is_empty():
		sim.world.write("var", v, true, a.id)
	sim.world.stats[a.id]["health"] = Data.cfg_int("ko_wake_health")
	sim.log_event(a, "쓰러짐 (건강 0 · CB6)")
	react(a, "ko")


## 타격 효과 — 행 effect·acted·saw(always) · 분마다 한 번 (PA6)
func _hit_effects(target: String, act: String) -> void:
	if hit_minute == sim.now:
		return
	hit_minute = sim.now
	var row: Dictionary = Data.row("player_action", act)
	Effects.apply_all(sim, row.get("effect_x", []), sim.phil.id, target, "타격 %s" % act)
	for key: String in ["%s|%s" % [act, target], "%s|" % act]:
		sim.world.acted_today[key] = true
	sim.journal_add(sim.now, sim.phil.id, sim.journal_text(str(row.get("journal", "")), target), "act|%s|%s" % [act, target])  # PA8
	sim.saw_always(act, target)


func _line(text: String) -> void:
	lines.append("%s %s" % [Sim.clock(sim.now), text])
	if foe != "" and sim.actor(foe) != null:
		sim.log_event(sim.actor(foe), "전투 " + text)


# ── 전투 밖 타격 (PA4 · CB1) ──

## 필의 strike (punch·shove) — 맞혔을 때 효과 · damage면 피해 · 그다음 맞은 반응 (이미 싸우는 상대면 공격 한 합)
func strike(id: String, target: String) -> String:
	var row: Dictionary = Data.row("player_action", id)
	if row.is_empty() or str(row.get("kind", "")) != "strike":
		return "없는 타격"
	var a: ActorState = sim.actor(target)
	if a == null or a.is_event or str(Data.row("character", target).get("kind", "")) not in ["npc", "animal"]:
		return "칠 수 없음"
	if not sim.near(target, sim.phil.id, sim.phil.id):
		return "곁에 없음"
	if not sim.eval.test(str(row.get("cond_x", "")), "phil", target, "player_action:%s cond" % id):
		return "효과 없음"
	if foe == target and active():
		return phil_round("attack") if id == "punch" else "싸우는 중"
	var was_asleep: bool = a.sleeping
	hit_minute = -1
	_hit_effects(target, id)
	var dealt: int = 0
	if bool(row.get("damage", false)):
		dealt = damage(sim.phil.id, target, false)
		_hurt(target, dealt)
	sim.log_event(sim.phil, "타격 %s → %s%s (건강 %d)" % [id, target, "" if dealt == 0 else " −%d" % dealt, health(target)])
	if was_asleep:
		sim.trade.react(target, "woken")  # SL8 — 공격받으면 깸
	if id == "punch":
		sim.trade.react(target, "hit")  # PA8 내장 반응 bark bk{번호}_hit
	if health(target) <= 0:
		knock_out(a)
		return ""
	var kind: String = hit_reaction(a)
	if a.handler.begins_with("_react_"):
		return ""  # 이미 반응 중 (도망·웅크림) — 그대로
	react(a, kind)
	return ""
