class_name RoutineRunner
extends RefCounted
## 루틴 행 실행 (system 4.7 · 4.8 · 4.9 · 4.11)
## 판정 순서: cond → 시간 사전 검사 FT1~FT4 → start까지 대기 → 행동 사전 검사 FA → 실행 → next / fail
## 행동은 이름이 아니라 action.csv의 base_time(고유 시간)·end(끝 시각의 뜻)·target(대상 종류)로 처리

const END_CHECKED: PackedStringArray = ["deadline", "general", "wait_limit"]  # FT2를 보는 end 뜻
const ITEM_ACTS: PackedStringArray = ["take", "drop", "give", "equip", "unequip", "use"]  # 아이템 행동 (5.4 · G6b)

var sim: Sim
var _actions: Dictionary[String, Dictionary] = {}


func _init(owner: Sim) -> void:
	sim = owner
	for r: Dictionary in Data.sheet("action"):
		_actions[str(r["id"])] = r


## 한 명의 이번 분 노드 실행 (TR13 단계 4) — 0분 노드는 이어서, 시간이 드는 노드에서 멈춤
func run(a: ActorState) -> void:
	if a.woke_until >= 0 and a.woke_until <= sim.now:
		a.woke_until = -1
		a.sleeping = a.action == "sleep" and a.phase != ActorState.Phase.DONE  # 깨워진 반응이 끝남 → 남은 잠으로 (WT11 · TR9)
	if a.talk_until > sim.now:
		return  # 필과 대화 중 (7.6) — 노드 정지
	a.talking = false
	if a.talk_fail != "" and not a.talk_wait and a.phase != ActorState.Phase.DONE:
		var code: String = a.talk_fail
		a.talk_fail = ""
		_fail(a, a.rows[a.pc], code)  # 말 걸기 대화가 ->fail (PT5 · FD1)
	if a.group_of == "":
		advance_move(a)  # 공동 구간 참여자는 주관자를 따름 (GroupRunner.sync)
	var limit: int = Data.cfg_int("zero_loop_max")
	for _guard: int in limit:
		if a.phase == ActorState.Phase.DONE:
			return
		if a.pc < 0 or a.pc >= a.rows.size():
			a.phase = ActorState.Phase.DONE
			a.action = "end"
			return
		var r: Dictionary = a.rows[a.pc]
		var go_on: bool = false
		match a.phase:
			ActorState.Phase.FRESH:
				go_on = _fresh(a, r)
			ActorState.Phase.WAITING:
				go_on = _begin(a, r) if sim.now >= a.wait_start else false
			ActorState.Phase.RUNNING:
				go_on = _tick(a, r)
		if not go_on:
			return
	sim.error("%s — 같은 분에 0분 노드가 %d번 반복되어 멈춤 (zero_loop_max · 4.8)" % [_where(a), limit])
	a.phase = ActorState.Phase.DONE


## 이동 진행 — 구간 끝 시각이 지났으면 다음 장소로
## FA1: 들어갈 곳이 잠김·봉인이면 (열쇠 소지자 제외 KY1) 들어가지 않고 그 앞에서 멈춤 → 노드가 locked 실패
func advance_move(a: ActorState) -> void:
	while a.moving and sim.now >= a.leg_end:
		var next_place: String = a.path[a.path_i + 1]
		if not _can_enter(a, next_place):
			a.moving = false
			a.blocked = next_place
			return
		a.path_i += 1
		a.place = a.path[a.path_i]
		sim.record_arrival(a)
		if a.path_i + 1 >= a.path.size():
			a.moving = false
		else:
			a.leg_start = a.leg_end
			a.leg_end += sim.travel.leg_minutes(a.path[a.path_i], a.path[a.path_i + 1])


func _fresh(a: ActorState, r: Dictionary) -> bool:
	var act: String = str(r.get("action", ""))
	var resumed: bool = a.skip_pre  # 복귀 continue — cond·FT1 없이 이어감 (TR9)
	var forced: bool = a.skip_late  # 강제 시작 — 늦어도 late 아님 (4.7 · TR11-4)
	a.skip_pre = false
	a.skip_late = false
	# 1. cond (wait_until의 cond는 기다리는 조건 — NC1)
	if not resumed and act != "wait_until" and not sim.eval.test(str(r.get("cond_x", "")), a.id, _target(r), _where(a)):
		return _jump(a, r, "else")
	# 2. 시간 사전 검사
	var start: int = int(r.get("start", -1))
	var end: int = int(r.get("end", -1))
	var dur: int = int(r.get("duration", -1))
	var end_kind: String = str(_actions.get(act, {}).get("end", "forbid"))
	if start >= 0 and sim.now > start and not resumed and not forced:
		return _fail(a, r, "late")  # FT1
	if end >= 0 and END_CHECKED.has(end_kind) and sim.now > end:
		return _fail(a, r, "expired")  # FT2
	if dur >= 0 and end >= 0 and maxi(sim.now, start) + dur > end:
		return _fail(a, r, "overtime")  # FT3
	# 3. start까지 대기 (앞 노드의 연장 · TR8-6)
	if start > sim.now and not resumed:
		a.phase = ActorState.Phase.WAITING
		a.wait_start = start
		return false
	return _begin(a, r)


func _begin(a: ActorState, r: Dictionary) -> bool:
	var act: String = str(r.get("action", ""))
	var info: Dictionary = _actions.get(act, {})
	a.forced_done[a.pc] = true
	a.began = sim.now
	sim.visited["%s:%s" % [a.sheet, str(r.get("_line", "?"))]] = true
	a.action = act
	a.phase = ActorState.Phase.RUNNING
	a.busy_until = -1
	a.chase = ""
	a.ov = null  # 끊긴 NPC끼리 대화는 버림 (DC2)
	var own: Variant = r.get("interruptible", null)  # 비우면 action.csv 기본값 (TR8-1)
	a.cur_int = bool(own) if own != null else bool(info.get("interruptible", true))
	if info.is_empty():
		sim.error("%s 없는 행동 %s" % [_where(a), act])
		return _success(a, r)
	# 이벤트 수행자 — 실행 순간 참여자로 같은 장소에 있어야 함 (ET4-4)
	var actor: String = str(r.get("actor", ""))
	if a.is_event and actor != "" and act in ["interrupt", "command", "bark", "lock", "unlock", "seal"]:
		if not sim.groups.actor_ready(a, actor):
			return _fail(a, r, "absent", actor)
	if str(info.get("target", "")) == "phil":
		return _begin_player(a, r, act)
	match act:
		"gather":
			return sim.groups.begin_gather(a, r)
		"release":
			sim.groups.release(a, r)
			return _success(a, r)
		"talk":
			return sim.groups.begin_talk(a, r)
	match str(info.get("base_time", "zero")):
		"travel":
			return _begin_travel(a, r, act)
		"time":
			return _begin_time(a, r, act)
		"zero":
			return _do_zero(a, r, act)
		"forever":
			a.phase = ActorState.Phase.DONE  # end — 그 자리에 머묾
			return false
		"leader":
			return sim.groups.begin_join(a, r)
		"item_act", "item_use":
			return _begin_item(a, r, act)
		_:
			sim.log_event(a, "%s — 나중 단계에서 구현 (0분 성공)" % act)
			return _success(a, r)


## 이번 분: 실행 중인 노드가 끝났는지
func _tick(a: ActorState, r: Dictionary) -> bool:
	if a.talk_wait:
		return _after_talk(a, r)
	if a.action in ITEM_ACTS:
		return _finish_item(a, r) if sim.now >= a.busy_until else false
	match a.action:
		"fight":
			var res: String = sim.combat.result if sim.combat.foe == a.id else "fled"
			if res != "" or sim.now >= a.busy_until:
				sim.combat.stop()
				match res:
					"won":
						return _success(a, r)  # 필 기절 → next (CB6)
					"lost", "fled":
						return _fail(a, r, res)
				return _fail(a, r, "timeout")
			return false
		"return_move":
			return tick_return(a)
		"gather":
			return sim.groups.tick_gather(a, r)
		"join":
			return sim.groups.tick_join(a, r)
		"wait_until":
			if sim.eval.test(str(r.get("cond_x", "")), a.id, _target(r), _where(a)):
				return _success(a, r)
			if sim.now >= a.busy_until:
				return _fail(a, r, "timeout")  # FA5
			return false
		"move", "seek":
			if a.blocked != "":
				sim.log_event(a, "%s 앞에서 막힘" % a.blocked)
				a.blocked = ""
				if sim.groups.is_open(a.id):
					sim.groups.cancel(a, "구간 안 move 잠김 GC6")
				return _fail(a, r, "locked")  # FA1
			if a.action == "seek":
				if sim.near(a.id, a.chase, a.id):
					a.moving = false
					return _success(a, r)
				_chase_step(a)
				var end: int = int(r.get("end", -1))
				if end >= 0 and sim.now > end:
					return _fail(a, r, "overtime")
				return false
			return false if a.moving else _success(a, r)
		"follow":
			_chase_step(a)
		"escort":
			if sim.phil.mirror_of != a.id:  # 가만히 있는 필 — 따르지 않음
				return _fail(a, r, "refused") if sim.now >= a.busy_until else false
			if a.blocked != "":
				a.blocked = ""
				sim.phil.mirror_of = ""
				return _fail(a, r, "locked")
			if a.moving:
				return false
			sim.groups.mirror(sim.phil, a)  # 마지막 걸음까지 맞춘 뒤 놓음
			sim.phil.mirror_of = ""
			return _success(a, r)
		"command":
			var dest: String = str(r.get("param", ""))
			if _phil_heading(dest):
				return _success(a, r)
			return _fail(a, r, "refused") if sim.now >= a.busy_until else false
	if a.busy_until >= 0 and sim.now >= a.busy_until:
		return _success(a, r)
	return false


func _begin_travel(a: ActorState, r: Dictionary, act: String) -> bool:
	var dest: String = str(r.get("target", ""))
	if act == "seek":
		a.chase = dest
		var t: ActorState = sim.actor(dest)
		if t == null:
			sim.error("%s seek 대상 %s 없음" % [_where(a), dest])
			return _fail(a, r, "absent")
		dest = str(t.snap.get("place", t.place))
	if dest == a.place:
		return _tick(a, r) if act == "seek" else _success(a, r)
	var p: PackedStringArray = sim.travel.path(a.place, dest)
	if p.is_empty():
		sim.error("%s 길 없음 %s → %s" % [_where(a), a.place, dest])
		return _fail(a, r, "locked")
	# FA1 — 지금 장소가 봉인이면 출발 못 함 (목적지·지나는 곳의 잠김은 들어갈 때 advance_move에서)
	if sim.world.read_door(a.place, a.id) == "sealed":
		return _fail(a, r, "locked")
	# FT4 — 도착 예정이 마감을 넘음
	var end: int = int(r.get("end", -1))
	if end >= 0 and sim.now + sim.travel.minutes(a.place, dest) > end:
		return _fail(a, r, "overtime")
	start_path(a, p)
	return false


func _can_enter(a: ActorState, p: String) -> bool:
	var door: String = sim.world.read_door(p, a.id)
	return door != "sealed" and (door != "locked" or sim.world.has_key(a.id, p))


func start_path(a: ActorState, p: PackedStringArray) -> void:
	a.blocked = ""
	a.road = ""
	a.path = p
	a.path_i = 0
	a.moving = true
	a.leg_start = sim.now
	a.leg_end = sim.now + sim.travel.leg_minutes(p[0], p[1])


## follow·seek — 서 있을 때 대상이 다른 곳이면 그쪽으로 다시 걸어감
func _chase_step(a: ActorState) -> void:
	if a.moving or a.chase == "":
		return
	var t: ActorState = sim.actor(a.chase)
	if t == null:
		return
	var goal: String = str(t.snap.get("dest", t.place))  # 상대가 걷는 중이면 그 목적지로
	if goal != a.place:
		var p: PackedStringArray = sim.travel.path(a.place, goal)
		if p.size() >= 2:
			start_path(a, p)


func begin_time(a: ActorState, r: Dictionary, act: String) -> bool:
	return _begin_time(a, r, act)


func succeed(a: ActorState, r: Dictionary) -> bool:
	return _success(a, r)


func _begin_time(a: ActorState, r: Dictionary, act: String) -> bool:
	var dur: int = int(r.get("duration", -1))
	var end: int = int(r.get("end", -1))
	if dur >= 0:
		a.busy_until = sim.now + dur
	elif end >= 0:
		a.busy_until = end
	elif act in ["sleep", "wait_until", "follow"]:
		a.busy_until = sim.day_end  # 시간 칸 없음 = day_end까지 (6.1 · 제한 없는 기다림·따라가기)
	else:
		return _success(a, r)  # 시간 칸이 없는 상태 노드 = 0분
	if act == "sleep":
		a.sleeping = true
	if act == "follow":
		a.chase = str(r.get("target", ""))
		if not sim.near(a.id, a.chase, a.id):
			return _fail(a, r, "absent")  # follow 사전 실패
	return _tick(a, r)


## 필이 대상인 행동 — 곁에 없으면 absent (FA2) · escort·command는 필 대역 모드대로 (FA4) · 나머지는 받아 준 것으로
## 이벤트는 actor가 필 곁에 있어야 함 (ET4)
func _begin_player(a: ActorState, r: Dictionary, act: String) -> bool:
	a.jn_seen = "%d|%d" % [a.pc, a.began]  # 필이 직접 참여한 노드는 늘 일지 (JN1)
	var who: String = a.id
	if a.is_event and str(r.get("actor", "")) != "":
		who = str(r.get("actor", ""))
	if not sim.near(who, "phil", a.id):
		return _fail(a, r, "absent", "phil")  # FA2
	if act in ["interrupt", "command", "escort"] and sim.phil_mode == "player" and sim.rail.focus_active():
		a.phase = ActorState.Phase.FRESH  # 집중 모드 — 난입 보류, 풀린 뒤 cond부터 다시 (FO4 · FO7)
		a.skip_late = true
		a.action = ""
		return false
	var dlg: String = str(r.get("talk_id", ""))
	if dlg != "" and Data.has_dialogue(dlg) and act in ["interrupt", "command", "escort"]:
		if sim.phil_busy():
			a.phase = ActorState.Phase.FRESH  # 필이 다른 대화 중 — 다음 분에 cond부터 다시 판정 (RL12-6)
			a.skip_late = true
			a.action = ""
			return false
		var frozen: PackedStringArray = [a.id]
		if who != a.id:
			frozen.append(who)  # 이벤트 수행자도 함께
		sim.request_talk(a, dlg, act, "block", frozen)
		a.talk_wait = true
		return false  # 대화가 끝나면 _after_talk
	return _player_act(a, r, act)


## 대화(talk_id) 뒤 행동 — interrupt는 성공 · command·escort는 그때 시작 · 대화가 ->fail이면 노드 fail (PT5)
func _after_talk(a: ActorState, r: Dictionary) -> bool:
	a.talk_wait = false
	if a.talk_fail != "":
		var code: String = a.talk_fail
		a.talk_fail = ""
		return _fail(a, r, code)
	return _player_act(a, r, a.action)


func _player_act(a: ActorState, r: Dictionary, act: String) -> bool:
	match act:
		"escort":
			return _begin_escort(a, r)
		"command":
			return _begin_command(a, r)
		"fight":
			var dur: int = int(r.get("duration", -1))
			a.busy_until = sim.now + dur if dur >= 0 else sim.day_end  # duration = 최대 전투 시간 (CB2)
			sim.combat.start(a.id)
			return false
	if act == "execute":
		sim.phil_execute(str(r.get("param", "")))  # 필의 상황 행동 (G4a)
	elif str(r.get("talk_id", "")) == "":
		sim.log_event(a, "%s → 필 (대사 없음)" % act)
	return _success(a, r)


## escort — 따르는 필·플레이어(대화를 받아들이면 끌려감 RL12-6): 데려가는 사람과 같은 길로 (KY2) / 가만히 있는 필: end까지 기다리다 refused (FA4)
func _begin_escort(a: ActorState, r: Dictionary) -> bool:
	var dest: String = str(r.get("param", ""))
	var end: int = int(r.get("end", -1))
	a.busy_until = end if end >= 0 else sim.now
	if sim.phil_mode == "idle":
		sim.log_event(a, "escort → 필이 따르지 않음 (가만히 있는 필)")
		return _tick(a, r)
	if dest == a.place:
		return _success(a, r)
	var p: PackedStringArray = sim.travel.path(a.place, dest)
	if p.size() < 2 or sim.world.read_door(a.place, a.id) == "sealed":
		return _fail(a, r, "locked")
	start_path(a, p)
	sim.phil.mirror_of = a.id
	sim.log_event(a, "escort → 필을 %s로 데려감" % dest)
	return false


## command — 따르는 필: 시킨 장소로 스스로 걸어감 (필의 열쇠) — 출발하면 성공 · 도착은 기다리지 않음 / 마감까지 안 가면 refused (FA4)
func _begin_command(a: ActorState, r: Dictionary) -> bool:
	var dest: String = str(r.get("param", ""))
	var dur: int = int(r.get("duration", -1))
	var end: int = int(r.get("end", -1))
	a.busy_until = sim.now + dur if dur >= 0 else (end if end >= 0 else sim.now)
	var ph: ActorState = sim.phil
	if sim.phil_mode == "follow" and ph.place != dest and not ph.moving:
		var p: PackedStringArray = sim.travel.path(ph.place, dest)
		if p.size() >= 2:
			start_path(ph, p)
			sim.log_event(a, "command → 필이 %s로 감" % dest)
	return _tick(a, r)


## 필이 시킨 곳에 있거나 그쪽으로 걷는 중이면 따른 것 (FA4)
func _phil_heading(dest: String) -> bool:
	var ph: ActorState = sim.phil
	if ph.place == dest and not ph.moving:
		return true
	return ph.moving and ph.path.size() > 0 and ph.path[ph.path.size() - 1] == dest


func _do_zero(a: ActorState, r: Dictionary, act: String) -> bool:
	match act:
		"set":
			_do_set(a, r)
		"lock", "unlock", "seal":
			var why: String = _lock(a, r, act)
			if why != "":
				return _fail(a, r, why)
		"bark":
			var speaker: String = str(r.get("actor", ""))
			sim.log_event(a, "bark %s%s" % [str(r.get("param", "")), "" if speaker == "" else " (%s)" % speaker])
		"show":
			a.shown = true
		"hide":
			a.shown = false
		"goto", "branch":
			pass
		"return":
			return sim.triggers.do_return(a)
		_:
			sim.log_event(a, "%s — 나중 단계에서 구현 (0분 성공)" % act)
	return _success(a, r)


## 아이템 행동 시작 (5.4 IA) — 사전 실패(fail_pre) 검사 → item_act_minutes · use_minutes 뒤 _finish_item에서 옮김 (IA10)
func _begin_item(a: ActorState, r: Dictionary, act: String) -> bool:
	var item: String = str(r.get("param", ""))
	var tgt: String = _target(r)
	if Items.info(item).is_empty():
		sim.error("%s %s — 없는 아이템 %s" % [_where(a), act, item])
		return _fail(a, r, "no_item")
	if tgt != "" and Items.is_box(tgt) and Items.is_persist(tgt):
		sim.error("%s NPC가 persist 보관함 %s를 씀 (PB8)" % [_where(a), tgt])
		return _fail(a, r, "far")
	match act:
		"take", "drop":
			if act == "drop" and sim.items.count(a.id, item) < 1:
				return _fail(a, r, "no_item")
			if tgt != "":
				if not sim.box_near(tgt, a.place, a.id):
					return _fail(a, r, "far")
				if sim.world.read_door(tgt, a.id) != "open":
					return _fail(a, r, "locked")
		"give":
			if sim.items.count(a.id, item) < 1:
				return _fail(a, r, "no_item")
			if not sim.near(a.id, _self(a, tgt), a.id):
				return _fail(a, r, "absent", _self(a, tgt))
		"equip", "use":
			if sim.items.count(a.id, item) < 1:
				return _fail(a, r, "no_item")
		"unequip":
			if not sim.items.is_worn(a.id, item):
				return _fail(a, r, "no_item")
	if act == "use":
		for e: Variant in Items.info(item).get("use_effect_x", []):
			if str((e as Dictionary)["k"]) == "mem":
				sim.error("%s NPC use %s가 mem을 바꿈 (IA6)" % [_where(a), item])
	var m: int = int(Items.info(item).get("use_minutes", 0)) if act == "use" else Data.cfg_int("item_act_minutes")
	a.busy_until = sim.now + m
	return _finish_item(a, r) if m <= 0 else false


## 아이템 행동 끝 — 이 순간 옮김 (IA10) · 그사이 필이 먼저 가져갔으면 no_item (IA11) · 보관함이 차면 full
func _finish_item(a: ActorState, r: Dictionary) -> bool:
	var act: String = a.action
	var item: String = str(r.get("param", ""))
	var tgt: String = _target(r)
	var it: Items = sim.items
	match act:
		"take":
			if tgt == "":
				if not it.take_ground(a.place, item):
					return _fail(a, r, "no_item")  # 나비효과 (IA3)
			elif not it.remove(tgt, item, 1):
				return _fail(a, r, "no_item")
			it.add(a.id, item)
		"drop":
			if it.count(a.id, item) < 1:
				return _fail(a, r, "no_item")
			if tgt != "":
				if not it.fits(tgt, {item: 1}):
					return _fail(a, r, "full")
				it.remove(a.id, item, 1)
				it.add(tgt, item)
			else:
				it.remove(a.id, item, 1)
				var spot: String = str(r.get("spot", ""))
				it.put_ground(a.place, item, 1, spot, NAN, NAN, a.id)  # i_ spot · 아니면 i_entry (SP8) · 주인을 남김 (G6c — 필이 주우면 훔치기)
		"give":
			var to: String = _self(a, tgt)
			if not sim.near(a.id, to, a.id):
				return _fail(a, r, "absent", to)
			if not it.remove(a.id, item, 1):
				return _fail(a, r, "no_item")
			if to == sim.phil.id and not it.fits(to, {item: 1}):
				it.put_ground(sim.phil.place, item)  # 필이 가득 차면 발밑 (IA5)
			else:
				it.add(to, item)
		"equip":
			var why: String = it.equip(a.id, item)
			if why != "":
				return _fail(a, r, "no_item")
		"unequip":
			if it.unequip(a.id, item) != "":
				return _fail(a, r, "no_item")
		"use":
			if not it.remove(a.id, item, 1):
				return _fail(a, r, "no_item")
			Effects.apply_all(sim, Items.info(item).get("use_effect_x", []), a.id, "", "%s use %s" % [_where(a), item])
	sim.log_event(a, "%s %s%s" % [act, item, "" if tgt == "" else " → " + tgt])
	return _success(a, r)


## lock·unlock·seal — FA7 지금 장소 또는 바로 붙은 장소 · FA6 열쇠 (3.1)
## 이벤트: actor의 위치·열쇠로 (ET6-2) · actor가 없으면 세계 차원 잠금 — 검사 없음 (ET6-3)
func _lock(a: ActorState, r: Dictionary, act: String) -> String:
	var p: String = str(r.get("target", ""))
	var who: ActorState = a
	if a.is_event:
		who = sim.actor(str(r.get("actor", "")))
	if who != null:
		var here: Dictionary = Data.row("place", who.place)
		var there: Dictionary = Data.row("place", p)
		if Items.is_box(p):
			if act == "seal":
				sim.error("%s 보관함 %s에 seal (BX6)" % [_where(a), p])
			if not sim.box_near(p, who.place, who.id):
				return "far"  # 보관함은 같은 장소 (BX6 · 차 안 보관함은 열린 차 문 앞에서도)
		elif p != who.place and str(there.get("parent", "")) != who.place and str(here.get("parent", "")) != p:
			return "far"
		if not sim.world.has_key(who.id, p):
			return "no_key"
	var state: String = {"lock": "locked", "unlock": "open", "seal": "sealed"}[act]
	_warn(sim.world.write("door", p, state, a.id))
	sim.log_event(a, "%s %s → %s" % [act, p, state])
	var end: int = int(r.get("end", -1))
	if act == "seal" and end >= 0:
		sim.schedule_door(end, p, "open")  # DL1 자동 해제
	if act == "seal":
		sim.on_seal(p, true)  # 필이 안에 있으면 차 컷신 (VH4)
	return ""


## set — 변수 · mem.x · id.스탯 · rel(a, b, 종류) / 값 TRUE·FALSE·정수·+N·-N·±cfg.x (4.17 · 4.18)
func _do_set(a: ActorState, r: Dictionary) -> void:
	var target: String = str(r.get("target", "")).replace(" ", "")
	var raw: String = str(r.get("param", ""))
	if target.begins_with("rel("):
		var args: PackedStringArray = target.trim_prefix("rel(").trim_suffix(")").split(",")
		var key: String = "%s>%s" % [_self(a, args[0]), _self(a, args[1])]
		if not sim.world.rels.has(key):
			sim.world.rels[key] = {}
		var rel: Dictionary = sim.world.rels[key]
		rel[args[2]] = _value(raw, int(rel.get(args[2], 0)))
		sim.log_event(a, "set rel %s %s = %s" % [key, args[2], str(rel[args[2]])])
		return
	if target.begins_with("mem."):
		var name: String = target.trim_prefix("mem.")
		_warn(sim.world.write("mem", name, _value(raw, sim.world.mem.get(name, 0)), a.id))
		sim.error("%s NPC set이 mem.%s를 바꿈 (4.18 — NPC는 mem을 쓰지 않음)" % [_where(a), name])
		return
	if target.contains("."):
		var parts: PackedStringArray = target.split(".")
		var who: String = _self(a, parts[0])
		if not sim.world.stats.has(who):
			sim.world.stats[who] = {}
		var st: Dictionary = sim.world.stats[who]
		st[parts[1]] = _value(raw, int(st.get(parts[1], 0)))
		sim.log_event(a, "set %s.%s = %s" % [who, parts[1], str(st[parts[1]])])
		return
	_warn(sim.world.write("var", target, _value(raw, sim.world.vars.get(target, 0)), a.id))
	sim.log_event(a, "set %s = %s" % [target, str(sim.world.vars[target])])


func _value(raw: String, current: Variant) -> Variant:
	var s: String = raw.strip_edges()
	if s.to_upper() == "TRUE":
		return true
	if s.to_upper() == "FALSE":
		return false
	var sgn: int = 0
	if s.begins_with("+"):
		sgn = 1
	elif s.begins_with("-"):
		sgn = -1
	var body: String = s.substr(1) if sgn != 0 else s
	var n: int = int(body) if body.is_valid_int() else int(Data.row("config", body.trim_prefix("cfg.")).get("value", 0))
	return int(current) + sgn * n if sgn != 0 else n


func _self(a: ActorState, who: String) -> String:
	return a.id if who == "self" else who


func _success(a: ActorState, r: Dictionary) -> bool:
	_journal_node(a, r)
	if str(r.get("action", "")) == "talk":
		if a.ov != null and a.ov_pc == a.pc:
			a.ov.commit()  # NPC끼리 대화 효과 — talk 노드가 끝날 때 (DC1)
			sim.log_event(a, "대화 %s 끝 — 효과 적용" % a.ov.id)
		a.ov = null
		sim.groups.end_talk(a)
	if bool(_actions.get(str(r.get("action", "")), {}).get("clears_fail", false)):
		a.fail = ""
		a.fail_node = ""
		a.fail_time = -1
		a.fail_who = ""
	return _jump(a, r, "next")


func _fail(a: ActorState, r: Dictionary, code: String, who: String = "") -> bool:
	if str(r.get("action", "")) == "talk":
		a.ov = null
		sim.groups.end_talk(a)
	a.fail = code
	a.fail_node = a.node()
	a.fail_time = sim.now
	a.fail_who = who
	a.moving = false
	sim.log_event(a, "실패 %s (%s)%s" % [code, str(r.get("action", "")), "" if who == "" else " — " + who])
	return _jump(a, r, "fail")


func _jump(a: ActorState, r: Dictionary, key: String) -> bool:
	var from_pc: int = a.pc
	a.pc = int(r.get(key, a.pc + 1))
	a.phase = ActorState.Phase.FRESH
	a.busy_until = -1
	a.sleeping = false
	sim.triggers.on_jump(a, from_pc)
	return true


## 자동 복귀 이동 (TR9-6) — 도착하면 remain은 남은 시간, restart는 처음부터
func tick_return(a: ActorState) -> bool:
	var row: Dictionary = a.rows[a.pc]
	if a.blocked != "":
		a.blocked = ""
		a.returning = {}
		return _fail(a, row, "locked")
	if a.moving:
		return false
	var info: Dictionary = a.returning
	a.returning = {}
	if str(info.get("mode", "")) == "restart":
		a.phase = ActorState.Phase.FRESH
		return true
	var act: String = str(row.get("action", ""))
	a.action = act
	if act == "end":
		a.phase = ActorState.Phase.DONE
		return false
	a.busy_until = int(info.get("busy", -1))
	a.sleeping = act == "sleep"
	if act == "follow":
		a.chase = str(row.get("target", ""))
	if a.busy_until < 0:
		return _success(a, row)
	return _tick(a, row)


## 노드 일지 (JN1·JN4·JN6) — 성공 + 노드 동안 한 번이라도 필과 같은 공간 · 공동 구간 참여자 join은 쓰지 않음 (주관자 것만)
func _journal_node(a: ActorState, r: Dictionary) -> void:
	var text: String = str(r.get("journal", ""))
	if text == "" or str(r.get("action", "")) == "join":
		return
	if a.jn_seen == "%d|%d" % [a.pc, a.began] or sim.same_space(a.id):
		sim.journal_add(a.began, a.id, text, "node|%s:%s" % [a.sheet, str(r.get("_line", a.pc))])


func fail_at(a: ActorState, r: Dictionary, code: String, who: String = "") -> bool:
	return _fail(a, r, code, who)


func _target(r: Dictionary) -> String:
	return str(r.get("target", ""))


func _where(a: ActorState) -> String:
	var line: String = str(a.rows[a.pc].get("_line", "?")) if a.pc >= 0 and a.pc < a.rows.size() else "?"
	return "%s:%s" % [a.sheet, line]


func _warn(msg: String) -> void:
	if msg != "":
		sim.warn(msg + " (TR13-3)")
