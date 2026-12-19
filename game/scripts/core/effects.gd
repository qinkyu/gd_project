class_name Effects
extends RefCounted
## 효과 한 항목 적용 — 대사 effect(7.7) · 레일 effect(RL2) · 필 행동 effect(5.1)가 함께 씀
## 항목 = {k: var|mem|stat|rel|door, who, to, name, op: = + -, x: 값 식} (변환기가 구조화)
## me = 쓰는 사람(조건식 self) · target = 행동 대상(이름 target · 문 이름 target)


static func apply(sim: Sim, e: Dictionary, me: String, target: String, where: String) -> void:
	var value: Variant = sim.eval.run(str(e["x"]), me, target, where)
	var name: String = str(e["name"])
	match str(e["k"]):
		"var":
			_warn(sim, where, sim.world.write("var", name, combine(e, sim.world.vars.get(name, 0), value), me))
		"mem":
			_warn(sim, where, sim.world.write("mem", name, combine(e, sim.world.mem.get(name, 0), value), me))
		"door":
			_warn(sim, where, sim.world.write("door", target if name == "target" else name, str(value), me))
		"stat":
			var who: String = _who(str(e["who"]), me, target)
			if name == "place":
				_teleport(sim, who, str(value), where)  # 인물.place = 장소 — 순간 이동 (arrest 등)
				return
			if not sim.world.stats.has(who):
				sim.world.stats[who] = {}
			var st: Dictionary = sim.world.stats[who]
			var old: int = int(st.get(name, 0))
			var new: Variant = combine(e, old, value)
			if who == sim.phil.id and sim.trade != null and int(new) > old:
				sim.trade.grow(name, int(new) - old, where)  # 성장 한도 (GR1~GR3 · G6c)
			else:
				st[name] = new
		"rel":
			var a: String = _who(str(e["who"]), me, target)
			var b: String = _who(str(e["to"]), me, target)
			var key: String = "%s>%s" % [a, b]
			if not sim.world.rels.has(key):
				sim.world.rels[key] = {}
			sim.world.rels[key][name] = combine(e, sim.world.rel_get(a, b, name), value)  # 없으면 기본값부터 (G6c)


## 순간 이동 — 걸음·길 위 상태를 지우고 도착 기록
static func _teleport(sim: Sim, who: String, place: String, where: String) -> void:
	var a: ActorState = sim.actor(who)
	if a == null or Data.row("place", place).is_empty():
		sim.error("%s: 순간 이동 %s → %s (없는 인물·장소)" % [where, who, place])
		return
	a.moving = false
	a.road = ""
	a.place = place
	sim.record_arrival(a)
	sim.log_event(a, "순간 이동 → %s (%s)" % [place, where])


static func apply_all(sim: Sim, items: Array, me: String, target: String, where: String) -> void:
	for e: Variant in items:
		apply(sim, e, me, target, where)


static func combine(e: Dictionary, current: Variant, value: Variant) -> Variant:
	match str(e["op"]):
		"+":
			return int(current) + int(value)
		"-":
			return int(current) - int(value)
	return value


static func _who(name: String, me: String, target: String) -> String:
	return {"self": me, "target": target}.get(name, name)


static func _warn(sim: Sim, where: String, msg: String) -> void:
	if msg != "":
		sim.warn("%s: %s" % [where, msg])
