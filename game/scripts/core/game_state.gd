class_name GameState
extends RefCounted
## 루프를 넘어 남는 것 (system 6.2) — 필의 기억(mem) · 지난 루프 기록(ever_*·ends) · 필 스탯 기본값 · loop
## 06:00마다 start_day()가 새 Sim을 만들어 이어받게 하고, 하루가 끝나면 finish_day()가 LE6 순서로 정리
## 저장 = ① 루프를 넘는 데이터 (6.4) — to_dict()·from_dict() → SaveStore가 프로필 파일에 씀 (G6a)

var loop: int = 1
var mem: Dictionary[String, Variant] = {}  # 빈 사전 = 첫 루프 (variable.csv 처음 값)
var talked_ever: Dictionary[String, bool] = {}
var chosen_ever: Dictionary[String, bool] = {}
var ends: Dictionary[String, int] = {}  # end.reason → 횟수 (ends() · LP4)
var last_end: Dictionary = {}  # 지난 루프 end.값 (4.17 — 빈 사전 = 첫 루프)
var phil_stats: Dictionary = {}  # 필 스탯 기본값 (빈 사전 = stat.csv default)
var endings_seen: PackedStringArray = []  # 본 엔딩 (ED5 — 엔딩 목록)
var history: PackedStringArray = []  # "루프 N — reason · 단계 a → b · 엔딩" (보고·화면)
var boxes: Dictionary = {}  # persist 보관함 → {아이템: 개수} (PB1 · LP5)
var journal: Array[Dictionary] = []  # 필의 일지 — 끝난 루프들 {loop, time, place, who, text} (4.13 JN7 · 지우지 않음)
var boxes_seeded: bool = false  # persist 보관함 처음 내용물을 이미 넣었나 (PB4 — 게임 시작 때 한 번만)


## 새 하루 — mode = player(플레이어·봇) · idle · follow (G2 필 대역)
func start_day(mode: String = "player") -> Sim:
	var sim: Sim = Sim.new()
	sim.setup_game(self, mode)
	return sim


## 하루 끝 (LE6): end.값 확정 → 엔딩 판정(6.5 — 기록만, 연출은 G6) → phil_wake(4.17) → 다음 루프로 넘길 것 모음
## reason을 주면 그 값(died·suicide·rewound), 비우면 자는 중 = slept · 그 밖 = stayed_up (passed_out은 G6)
func finish_day(sim: Sim, reason: String = "") -> Dictionary:
	var stage_before: Variant = sim.stage_at_start
	if reason == "" and sim.end_reason != "":
		reason = sim.end_reason  # 사망·스스로 죽음 (LE3 · G6d)
	if reason == "" and sim.phil.action == "execute" and not sim.phil.sleeping:
		reason = "passed_out"  # day_end에 기절·상황 행동 중 (LE · 6.1 · G6f)
	if reason == "":
		reason = "slept" if sim.phil.sleeping else "stayed_up"
	var end: Dictionary = {"reason": reason, "time": mini(sim.now, sim.day_end), "sleep": sim.phil_sleep_total, "ending": ""}
	var final_stats: Dictionary = sim.world.stats.get("phil", {})  # 기본값 (phil_wake는 기본값에서)
	for k: Variant in final_stats:
		end[str(k)] = sim.stat("phil", str(k))  # end.스탯 = 끝난 순간의 최종값 (4.17 · CB4)
	# 엔딩 판정 — day_end에 끝난 날만 (6.5) · 조건식의 end.값은 이번 루프 값
	sim.last_end = end
	if reason in ["slept", "passed_out", "stayed_up"]:
		var rows: Array[Dictionary] = Data.sheet("ending").duplicate()
		rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.get("priority", 0)) > int(y.get("priority", 0)))
		for r: Dictionary in rows:
			if sim.eval.test(str(r.get("cond_x", "")), "phil", "", "ending:%s" % str(r.get("id", ""))):
				end["ending"] = str(r["id"])
				sim.log_lines.append("%s 엔딩 판정 %s (연출은 G6)" % [Sim.clock(sim.now), r["id"]])
				if not endings_seen.has(str(r["id"])):
					endings_seen.append(str(r["id"]))
				break
	# 필이 깨어날 때 (4.17 RS4 — 모든 행을 같은 end 값으로 판정 → 한꺼번에 적용)
	var next_stats: Dictionary = {}
	for s: Dictionary in Data.sheet("stat"):
		if str(s.get("kind", "stat")) != "stat":
			continue
		var id: String = str(s["id"])
		var base: int = int(final_stats.get(id, s.get("default", 0)))
		var dflt: int = int(s.get("default", 0))
		var delta: int = 0
		for it: Variant in s.get("phil_wake_x", []):
			var item: Dictionary = it
			if str(item["cond_x"]) != "" and not sim.eval.test(str(item["cond_x"]), "phil", "", "stat:%s phil_wake" % id):
				continue
			var n: int = int(item["n"])
			match str(item["op"]):
				"reset":
					base = dflt
				"+":
					delta += n
				"-":
					delta -= n
				"~":
					delta += clampi(dflt - base, -n, n)  # 기본값 쪽으로 N만큼 (넘지 않음 GR6)
		next_stats[id] = clampi(base + delta, int(s.get("min", -999999)), int(s.get("max", 999999)))
	# 다음 루프로 (6.2)
	boxes = sim.items.kept_boxes()  # 사망으로 끝나도 남음 (PB10)
	boxes_seeded = true
	mem = sim.world.mem.duplicate()
	talked_ever = sim.world.talked_ever.duplicate()
	chosen_ever = sim.world.chosen_ever.duplicate()
	ends[reason] = int(ends.get(reason, 0)) + 1
	last_end = end
	phil_stats = next_stats
	for j: Dictionary in Sim.journal_sorted(sim.journal_today):
		var e: Dictionary = j.duplicate()
		e["loop"] = loop
		journal.append(e)  # JN7 — 루프가 바뀌어도 지우지 않음
	history.append("루프 %d — %s · 단계 %s → %s%s" % [loop, reason, str(stage_before), str(mem.get("rail_stage", "?")),
		"" if str(end["ending"]) == "" else " · 엔딩 " + str(end["ending"])])
	loop += 1
	return end


# ── 저장 ① (6.4 — 루프를 넘는 데이터 · G6a) ──

func to_dict() -> Dictionary:
	return {"loop": loop, "mem": mem.duplicate(true), "talked_ever": talked_ever.duplicate(), "chosen_ever": chosen_ever.duplicate(),
		"ends": ends.duplicate(), "last_end": last_end.duplicate(true), "phil_stats": phil_stats.duplicate(true),
		"endings_seen": endings_seen.duplicate(), "history": history.duplicate(), "boxes": boxes.duplicate(true), "boxes_seeded": boxes_seeded,
		"journal": journal.duplicate(true)}


## same_data = 데이터 해시가 같은가 — 다르면 없어진 기억 변수는 버리고 경고 (SV6 — id 기준으로 유지)
static func from_dict(d: Dictionary, same_data: bool = true, warnings: PackedStringArray = []) -> GameState:
	var g: GameState = GameState.new()
	g.loop = int(d.get("loop", 1))
	var m: Dictionary = d.get("mem", {})
	for k: Variant in m:
		if not same_data and Data.row("variable", str(k)).is_empty():
			warnings.append("없어진 기억 변수 %s — 버림 (SV6)" % str(k))
			continue
		g.mem[str(k)] = m[k]
	g.talked_ever.assign(d.get("talked_ever", {}))
	g.chosen_ever.assign(d.get("chosen_ever", {}))
	g.ends.assign(d.get("ends", {}))
	g.last_end = d.get("last_end", {})
	g.phil_stats = d.get("phil_stats", {})
	g.endings_seen = PackedStringArray(d.get("endings_seen", []))
	g.history = PackedStringArray(d.get("history", []))
	g.boxes_seeded = bool(d.get("boxes_seeded", false))
	for j: Variant in d.get("journal", []):
		g.journal.append((j as Dictionary).duplicate())
	var bx: Dictionary = d.get("boxes", {})
	for b: Variant in bx:
		if not same_data and Data.row("container", str(b)).is_empty():
			warnings.append("없어진 보관함 %s — 버림 (SV6)" % str(b))
			continue
		var content: Dictionary = {}
		for it: Variant in bx[b]:
			if not same_data and Data.row("item", str(it)).is_empty():
				warnings.append("없어진 아이템 %s — 보관함 %s에서 버림 (SV6)" % [str(it), str(b)])
				continue
			content[str(it)] = int(bx[b][it])
		g.boxes[str(b)] = content
	return g
