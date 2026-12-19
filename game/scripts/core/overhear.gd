class_name Overhear
extends RefCounted
## 엿듣기 (system 7.1·7.2·7.4 · OH1~OH12 · DC7 · G6e-1)
## - 말풍선: 노드에 overhear_id가 있으면 그 노드 동안 대사가 시간표대로 흐름 — 필이 같은 공간(RM9)이면 들음 → mem·일지
##   ov(NPC끼리 대화)는 노드 시간에 퍼센트로 배치 (pct 칸 · 빈칸은 글자 수 비율 7.3) · mo(혼잣말)는 자기 길이 (한 줄 = 1 ÷ dlg_lines_per_min분 · loop면 반복 DC7)
##   비밀 대화(secret ≥ 1)는 말풍선에 「(소곤소곤……)」만 — 내용·기억은 그래픽 노블로만 (OH11)
## - 그래픽 노블: novel 대화에 들어감(enter) → 들키기 판정(OH3·OH9) → 지금 줄부터 읽음 → 나옴(done) = 읽은 만큼 시간이 흐름 (7.2 · DC8)
## - 필의 기억만 바꿈 (NPC 세계는 그대로 7.4) · 플레이어 모드에서만 (idle·follow 대역 필은 듣지 않음 — 하루 검증 그대로)

const WHISPER: String = "(소곤소곤……)"

var sim: Sim
var talks: Dictionary = {}  # 인물 id → 진행 중 말풍선 {owner, dlg, began, end, pc, novel, secret, talk_id, lines: [{m, who, text, mem, journal, idx}]}
var heard: Dictionary = {}  # "dlg|began|idx" → true (말풍선이나 그래픽 노블로 들은 줄 — 다시 주지 않음 · 노블 앞부분 흐리게)
var bubbles: Array[Dictionary] = []  # 필에게 들린 말풍선 {t, who, text, dlg, secret} (화면)
var session: Dictionary = {}  # 그래픽 노블 엿듣기 중 {owner, dlg, began, end, at, first} — 읽는 동안 시간 정지
var caught: PackedStringArray = []  # 들킨 기록 "HH:MM 인물 dlg" (시험·화면)


func _init(owner: Sim) -> void:
	sim = owner


func reset() -> void:
	talks.clear()
	heard.clear()
	bubbles.clear()
	session = {}
	caught.clear()


func to_dict() -> Dictionary:
	return {"heard": heard.keys(), "session": session, "caught": caught}


# ── 말풍선 시간표 ──

## 분 처리 끝 (노드 실행 뒤) — 새로 시작한 노드의 시간표를 만들고 · 끝난 노드는 버리고 · 이번 분의 줄을 필이 들음
func minute_end() -> void:
	for a: ActorState in sim.actors:
		_track(a)
	if sim.phil_mode != "player":
		return
	for id: String in talks:
		var t: Dictionary = talks[id]
		for ln: Dictionary in t["lines"]:
			if int(ln["m"]) == sim.now:
				_hear_bubble(t, ln)


func _track(a: ActorState) -> void:
	var r: Dictionary = a.rows[a.pc] if a.phase == ActorState.Phase.RUNNING and a.pc >= 0 and a.pc < a.rows.size() else {}
	var dlg: String = str(r.get("overhear_id", ""))
	if dlg == "" or not Data.has_dialogue(dlg) or not (dlg.begins_with("ov") or dlg.begins_with("mo")):
		talks.erase(a.id)
		return
	var cur: Dictionary = talks.get(a.id, {})
	if not cur.is_empty() and int(cur["pc"]) == a.pc and int(cur["began"]) == a.began and str(cur["dlg"]) == dlg:
		return
	talks[a.id] = _timeline(a, r, dlg)


## 시간표 — 갈래는 노드가 시작할 때 한 번 (7.3) · talk 노드는 이미 돌린 a.ov의 경로를 씀
func _timeline(a: ActorState, r: Dictionary, dlg: String) -> Dictionary:
	var d: DialogueRunner = a.ov if a.ov != null and a.ov.id == dlg else null
	if d == null:
		d = DialogueRunner.new(sim, dlg, a.id)
		d.quiet = true
		d.run_through()  # 엿듣기 전용 — 효과는 쓰지 않음 (stay·move 노드의 대화는 듣기만)
	var per: float = float(maxi(1, Data.cfg_int("dlg_lines_per_min")))
	var end: int = a.busy_until if a.busy_until >= 0 else (a.leg_end if a.moving else -1)
	var rows: Array[Dictionary] = []
	for p: Dictionary in d.played:
		if str(p.get("text", "")) != "":
			rows.append(p)
	var lines: Array[Dictionary] = []
	if dlg.begins_with("ov"):
		var dur: int = maxi(1, (end - a.began) if end > a.began else ceili(rows.size() / per))
		var pcts: PackedFloat32Array = _pcts(rows)
		for i: int in rows.size():
			lines.append(_line(rows[i], i, a.began + int(floor(dur * pcts[i] / 100.0))))
		if end < 0:
			end = a.began + dur
	else:
		var cycle: int = 0
		var looping: bool = bool(d.opt.get("loop", false)) and end > a.began
		while true:
			var stop: bool = false
			for i: int in rows.size():
				var m: int = a.began + int(floor((cycle * rows.size() + i) / per))
				if end >= 0 and m >= end:
					stop = true
					break
				lines.append(_line(rows[i], cycle * rows.size() + i, m))
			cycle += 1
			if stop or not looping or rows.is_empty() or cycle > 600:
				break
		if end < 0:
			end = a.began + ceili(rows.size() / per)
	return {"owner": a.id, "dlg": dlg, "began": a.began, "end": end, "pc": a.pc, "novel": bool(d.opt.get("novel", false)),
		"secret": int(d.opt.get("secret", 0)), "talk_id": str(r.get("talk_id", "")), "lines": lines,
		"target": str(r.get("target", "")) if str(r.get("action", "")) == "talk" else ""}


func _line(row: Dictionary, idx: int, m: int) -> Dictionary:
	return {"m": m, "who": str(row.get("who", row.get("speaker", ""))), "text": str(row.get("text", "")), "mem": str(row.get("mem", "")),
		"journal": str(row.get("journal", "")), "idx": idx}


## 줄마다 시작 퍼센트 — pct 칸은 그대로 · 빈칸은 앞뒤 기준 사이를 글자 수 비율로 (7.3 TS6)
static func _pcts(rows: Array[Dictionary]) -> PackedFloat32Array:
	var n: int = rows.size()
	var out: PackedFloat32Array = []
	out.resize(n)
	var anchors: Array[int] = []
	var vals: Dictionary = {}
	for i: int in n:
		if rows[i].has("pct") and str(rows[i]["pct"]) != "":
			anchors.append(i)
			vals[i] = float(rows[i]["pct"])
	if not vals.has(0):
		anchors.push_front(0)
		vals[0] = 0.0
	anchors.append(n)
	vals[n] = 100.0
	for k: int in anchors.size() - 1:
		var a0: int = anchors[k]
		var a1: int = anchors[k + 1]
		var total: float = 0.0
		for i: int in range(a0, a1):
			total += maxf(1.0, float(str(rows[i].get("text", "")).length()))
		var acc: float = 0.0
		for i: int in range(a0, a1):
			out[i] = float(vals[a0]) + (float(vals[a1]) - float(vals[a0])) * (acc / maxf(1.0, total))
			acc += maxf(1.0, float(str(rows[i].get("text", "")).length()))
	return out


# ── 듣기 ──

## 필이 그 사람 말을 들을 수 있는가 — 같은 공간(RM9 · 같은 길) · 깨어 있음 · 그래픽 노블 중이 아님
func can_hear(owner: String) -> bool:
	var a: ActorState = sim.actor(owner)
	if a == null or sim.phil.sleeping or not session.is_empty():
		return false
	var sa: Dictionary = a.public_state()
	var sp: Dictionary = sim.phil.public_state()
	return bool(sa["shown"]) and bool(sp["shown"]) and sim._spot(sa) == sim._spot(sp)


func _key(t: Dictionary, ln: Dictionary) -> String:
	return "%s|%d|%d" % [t["dlg"], int(t["began"]), int(ln["idx"])]


func _hear_bubble(t: Dictionary, ln: Dictionary) -> void:
	var key: String = _key(t, ln)
	if heard.has(key) or not can_hear(str(t["owner"])):
		return
	var secret: bool = int(t["secret"]) > 0
	bubbles.append({"t": sim.now, "who": ln["who"], "text": WHISPER if secret else ln["text"], "dlg": t["dlg"], "secret": secret})
	if secret:
		return  # OH11 — 소곤소곤만 (들은 것으로 치지 않음 → 그래픽 노블에서 다시 읽을 수 있음)
	_gain(t, ln)


## 들은 줄 — mem(듣는 순간 7.4) · 대사 일지(시각 = 대화 시작 JN11·JN12)
func _gain(t: Dictionary, ln: Dictionary) -> void:
	heard[_key(t, ln)] = true
	for m: String in str(ln["mem"]).split("/", false):
		sim.world.write("mem", m.strip_edges(), true, str(t["owner"]))
		sim.log_event(sim.phil, "엿듣기 %s — 기억 %s" % [t["dlg"], m.strip_edges()])
	if str(ln["journal"]) != "":
		sim.journal_add(int(t["began"]), str(t["owner"]), str(ln["journal"]), "%s|%d" % [t["dlg"], int(ln["idx"])])


# ── 그래픽 노블 엿듣기 (7.2 · OH) ──

## 들어갈 수 있는 대화 — novel · 필이 같은 공간 · 참여자마다 알아챌지 미리 (OH5 🟢🔴)
func targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if sim.phil_block() != "" or sim.phil.moving or not session.is_empty():
		return out
	for id: String in talks:
		var t: Dictionary = talks[id]
		if not bool(t["novel"]) or sim.now >= int(t["end"]) or not can_hear(id):
			continue
		var judge: Dictionary = {}
		for m: String in members(t):
			judge[m] = notices(m, t)
		out.append({"owner": id, "dlg": t["dlg"], "members": members(t), "judge": judge, "secret": t["secret"], "talk_id": t["talk_id"]})
	return out


## 판정하는 사람 = 그 대화의 참여자 (혼잣말은 말하는 사람 OH2) — 주인 · 공동 구간 참여자 · talk 상대 · 대사에서 말하는 인물(그 자리에 있는 NPC)
func members(t: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = [str(t["owner"])]
	var owner: String = str(t["owner"])
	for ln: Dictionary in t["lines"]:
		var w: String = str(ln["who"])
		var a: ActorState = sim.actor(w)
		if a != null and not a.is_event and not out.has(w) and can_hear(w):
			out.append(w)
	if sim.groups.is_open(owner):
		for m: Variant in sim.groups.groups[owner]["members"]:
			if not out.has(str(m)):
				out.append(str(m))
	if str(t["target"]) != "" and not out.has(str(t["target"])) and sim.actor(str(t["target"])) != null:
		out.append(str(t["target"]))
	return out


## 알아챔 (OH3) = 최종 관찰력 − witness_talk_pen + secret > 필 최종 은신 · 자는 사람은 판정 안 함 (OH10)
func notices(who: String, t: Dictionary) -> bool:
	var a: ActorState = sim.actor(who)
	if a == null or a.sleeping:
		return false
	return sim.stat(who, "perception") - Data.cfg_int("witness_talk_pen") + int(t["secret"]) > sim.stat(sim.phil.id, "stealth")


## 들어감 — "" = 그래픽 노블 열림 · "들킴" = 끊김 (OH6~OH8) · 그 밖 = 이유
func enter(owner: String) -> String:
	var hit: Dictionary = {}
	for x: Dictionary in targets():
		if str(x["owner"]) == owner:
			hit = x
	if hit.is_empty():
		return "엿들을 대화 없음"
	var t: Dictionary = talks[owner]
	var who: PackedStringArray = []
	for m: String in hit["judge"]:
		if bool(hit["judge"][m]):
			who.append(m)
	if not who.is_empty():
		_caught(t, who)
		return "들킴"
	var first: int = 0
	var lines: Array = t["lines"]
	while first < lines.size() and int(lines[first]["m"]) < sim.now:
		first += 1
	session = {"owner": owner, "dlg": t["dlg"], "began": t["began"], "end": t["end"], "at": sim.now, "first": first}
	sim.log_event(sim.phil, "그래픽 노블 엿듣기 %s (%s · %d/%d줄부터)" % [t["dlg"], owner, first, lines.size()])
	return ""


## 들킴 (OH6~OH8) — 내용 없음 · 참여자 내장 반응(bark _noticed · 신뢰) · saw(참여자, eavesdrop) · 노드 실패 overheard
func _caught(t: Dictionary, who: PackedStringArray) -> void:
	for m: String in who:
		sim.world.rel_add(m, sim.phil.id, "trust", Data.cfg_int("listen_trust"))
		sim.world.saw_today["%s|eavesdrop|" % m] = true
		sim.world.saw_today["%s|eavesdrop|phil" % m] = true
		sim.trade.react(m, "noticed")
		caught.append("%s %s %s" % [Sim.clock(sim.now), m, t["dlg"]])
	var owner: ActorState = sim.actor(str(t["owner"]))
	talks.erase(owner.id)
	if owner.phase == ActorState.Phase.RUNNING and owner.pc >= 0 and owner.pc < owner.rows.size():
		sim.runner.fail_at(owner, owner.rows[owner.pc], "overheard", "phil")  # OH7 — 비우면 기본 처리 (OH12)


## 그래픽 노블에서 읽을 줄 — 앞부분(흐리게 · 들었으면 heard)과 지금부터
func session_lines() -> Dictionary:
	if session.is_empty() or not talks.has(str(session["owner"])):
		return {"past": [], "now": []}
	var t: Dictionary = talks[str(session["owner"])]
	var past: Array[Dictionary] = []
	var cur: Array[Dictionary] = []
	var lines: Array = t["lines"]
	for i: int in lines.size():
		var ln: Dictionary = lines[i]
		var item: Dictionary = {"who": ln["who"], "text": ln["text"], "heard": heard.has(_key(t, ln))}
		if i < int(session["first"]):
			past.append(item)
		else:
			cur.append(item)
	return {"past": past, "now": cur}


## 나옴 — 읽은 n줄의 mem·일지 (비밀도 이제 얻음) · 읽은 만큼 시간이 흐름: 다음 줄이 오는 분(끝까지면 노드 끝)까지 (7.2 · DC8)
## 끼어들기면 시간 없이 나와 talk_id 대화로 (DC6 — 원래 대화는 시간에 맞춰 이어짐) · 돌려줌: 흐를 분
func done(n: int, interject: bool = false) -> int:
	if session.is_empty():
		return 0
	var owner: String = str(session["owner"])
	var t: Dictionary = talks.get(owner, {})
	var lines: Array = t.get("lines", [])
	var first: int = int(session["first"])
	var last: int = mini(first + maxi(0, n), lines.size())
	for i: int in range(first, last):
		_gain(t, lines[i])
	var minutes: int = 0
	if not interject and last > first:
		var until: int = int(lines[last]["m"]) if last < lines.size() else int(t.get("end", sim.now))
		minutes = maxi(0, until - sim.now)
	sim.log_event(sim.phil, "그래픽 노블 엿듣기 끝 %s — %d줄 · %d분%s" % [session["dlg"], last - first, minutes, " · 끼어들기" if interject else ""])
	session = {}
	return minutes
