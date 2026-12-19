class_name DialogueRunner
extends RefCounted
## 대화 한 편 실행 (system 7.7 흐름 · 7.8 대사 시트 · 7.6 시간 · 7.4 기억)
## 변환기가 풀어 둔 흐름(go·menu·cases·skip·jump)을 따라감 — 대화 중에는 세상이 멈춤 (PT4)
## - mem = 그 줄을 듣는 순간 · effect = 대화가 끝날 때 (->fail이어도 지나온 효과는 적용, 7.7)
## - chose() = 고르는 즉시 (CH10) · talked() = 대화가 끝날 때
## - 시간 = 지나온 줄 수 ÷ dlg_lines_per_min (올림 · 최소 1분) + time 칸 (DT1·DT2) · opt minutes=N (DT3)

var sim: Sim
var id: String = ""
var me: String = ""  # 대화 주인 (조건식의 self · 쓰는 사람)
var rows: Array[Dictionary] = []
var opt: Dictionary = {}  # minutes · loop · novel · secret
var pos: int = 0
var result: String = ""  # "" = 진행 중 · end · fail
var fail_code: String = ""
var lines: int = 0  # DT1 줄 수 (time 칸 없는 줄)
var timed: int = 0  # DT2 time 칸 합
var effects: Array[Dictionary] = []  # 지나온 effect_x (끝날 때 적용)
var gained: PackedStringArray = []  # 들은 순간 얻은 mem
var journal: PackedStringArray = []
var picked: PackedStringArray = []  # 고른 선택지 이름
var played: Array[Dictionary] = []  # 지나온 대사 줄 (엿듣기 말풍선 시간표 · G6e)
var path: PackedInt32Array = []  # 고른 선택지 번호 (회색 빼고 · 재실행 기록 SV3·BM9)
var menu: Array[Dictionary] = []  # 지금 메뉴 [{row, text, gray, bark, pick}]
var steps: int = 0  # 끝나지 않는 고리 감시
var is_cut: bool = false  # 컷신 (G4a · CS4): 대사와 같은 흐름 · talked 기록 없음
var quiet: bool = false  # NPC끼리 대화 (G3b): 필이 듣지 않음 — mem 없음 · 효과·talked는 talk 노드가 성공으로 끝날 때 commit() (DC1)
var _fail_next: String = ""

const MAX_STEPS: int = 2000


func _init(owner: Sim, dlg: String, self_id: String = "", cut: bool = false) -> void:
	sim = owner
	id = dlg
	is_cut = cut
	rows = Data.cutscene(dlg) if cut else Data.dialogue(dlg)
	me = self_id if self_id != "" or cut else _owner_of(dlg)
	if rows.is_empty():
		result = "fail"
		fail_code = "no_dialogue"
		return
	for part: String in str(rows[0].get("opt", "")).split("/", false):
		var kv: PackedStringArray = part.strip_edges().split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else true


## 대화 id의 번호 → 주인 (tk015_ → nancy · tke001_ → 행사)
static func _owner_of(dlg: String) -> String:
	var body: String = dlg.substr(2)
	var is_event: bool = body.begins_with("e")
	var num: int = int(body.substr(1 if is_event else 0, 3))
	for r: Dictionary in Data.sheet("event" if is_event else "character"):
		if int(r.get("sheet_num", -1)) == num:
			return str(r["id"])
	return ""


## 다음 보여 줄 것: {kind: line, who, text, face, anim, pic(컷신 그림 id), line} / {kind: menu, options} / {kind: end, result, code, minutes}
func step() -> Dictionary:
	if result != "":
		return _end_info()
	if not menu.is_empty():
		return {"kind": "menu", "options": menu}
	while true:
		steps += 1
		if steps > MAX_STEPS:
			sim.error("대화 %s — %d걸음 안에 끝나지 않음 (고리)" % [id, MAX_STEPS])
			return _finish("fail", "loop")
		if pos < 0 or pos >= rows.size():
			return _finish("fail" if _fail_next != "" else "end", _fail_next)
		var r: Dictionary = rows[pos]
		if r.has("menu"):
			menu = _build_menu(r["menu"])
			if menu.is_empty():
				pos = int(r.get("skip", -1))  # 모두 숨김 → 메뉴 건너뜀 (CH4)
				continue
			return {"kind": "menu", "options": menu}
		if r.has("cases"):
			var hit: int = -1
			for o: Variant in r["cases"]:
				if _cond(rows[int(o)]):
					hit = int(o)
					break
			if hit < 0:
				pos = int(r.get("skip", -1))  # 맞는 갈래 없음 → 묶음 건너뜀 (DC9)
				continue
			r = rows[hit]
		var shown: Dictionary = _play(r)
		if r.has("jump"):
			pos = int(r["jump"])
			if r.has("fail"):
				_fail_next = str(r["fail"])
		else:
			pos = int(r.get("go", -1))
		if not shown.is_empty():
			return shown
	return {}


## 선택지 고르기 — 회색이면 속마음 bark만 (시간 안 흐름, CH5)
func choose(index: int) -> Dictionary:
	if index < 0 or index >= menu.size():
		return {}
	var o: Dictionary = menu[index]
	if bool(o["gray"]):
		return {"kind": "gray", "who": "phil", "text": _bark_text(str(o["bark"]))}
	var r: Dictionary = rows[int(o["row"])]
	path.append(index)
	if str(o["pick"]) != "":
		var key: String = "%s|%s" % [id, str(o["pick"])]
		sim.world.chosen_today[key] = true
		sim.world.chosen_ever[key] = true
		picked.append(str(o["pick"]))
	menu = []
	var shown: Dictionary = _play(r)
	pos = int(r.get("go", -1))
	return shown


## 경로 시간 (분)
func minutes() -> int:
	if opt.has("minutes"):
		return int(opt["minutes"])
	var per: int = maxi(1, Data.cfg_int("dlg_lines_per_min"))
	return maxi(1, timed + ceili(float(lines) / per))


## 선택지가 없을 때까지 진행 (NPC끼리 대화·자동 시험) — 메뉴가 나오면 choose_fn(메뉴) → 번호
func run_through(choose_fn: Callable = Callable()) -> Dictionary:
	while true:
		var s: Dictionary = step()
		match str(s.get("kind", "")):
			"end":
				return s
			"menu":
				var pick: int = int(choose_fn.call(menu)) if choose_fn.is_valid() else first_open()
				if pick < 0:
					return _finish("fail", "no_choice")
				choose(pick)
	return {}


## 고를 수 있는 첫 선택지 (회색 아님) — 없으면 -1
func first_open() -> int:
	for i: int in menu.size():
		if not bool(menu[i]["gray"]):
			return i
	return -1


func _build_menu(opts: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Variant in opts:
		var r: Dictionary = rows[int(o)]
		if not _cond(r):
			continue  # 숨김 (CH1)
		var gray: bool = false
		var bark: String = ""
		for item: Variant in r.get("locked_x", []):
			if sim.eval.test(str(item[0]), me, "phil", _where(r, "locked")):
				gray = true
				bark = str(item[1])  # 처음 참인 것의 bark (CH2)
				break
		out.append({"row": int(o), "text": str(r.get("text", "")), "gray": gray, "bark": bark, "pick": str(r.get("pick", ""))})
	return out


func _cond(r: Dictionary) -> bool:
	return sim.eval.test(str(r.get("cond_x", "")), me, "phil", _where(r, "cond"))


func _play(r: Dictionary) -> Dictionary:
	if not bool(r.get("line", false)):
		return {}
	played.append(r)
	if r.has("time"):
		timed += int(r["time"])
	else:
		lines += 1
	for m: String in str(r.get("mem", "")).split("/", false):
		var key: String = m.strip_edges()
		if quiet:
			continue  # 엿듣기로 얻는 기억은 G6
		sim.world.write("mem", key, true, me)  # 듣는 순간 (7.4)
		gained.append(key)
	for e: Variant in r.get("effect_x", []):
		effects.append(e)
	if str(r.get("journal", "")) != "":
		journal.append(str(r["journal"]))
	return {"kind": "line", "who": str(r.get("who", "")), "text": str(r.get("text", "")),
		"face": str(r.get("face", "")), "anim": str(r.get("anim", "")), "pic": str(r.get("pic", "")), "line": int(r.get("_line", 0))}


func _finish(how: String, code: String) -> Dictionary:
	result = how
	fail_code = code
	menu = []
	if not quiet and not is_cut and code != "loop":
		commit()
	return _end_info()


## 효과 적용 + talked 기록 — 필과의 대화는 끝나는 순간 · NPC끼리는 talk 노드가 성공으로 끝날 때 (DC1 · 끊기면 버림 DC2)
func commit() -> void:
	for e: Dictionary in effects:
		Effects.apply(sim, e, me, "phil", "대화 %s" % id)  # 대화가 끝날 때 한꺼번에 (DC1 · 7.7)
	effects = []
	sim.world.talked_today[id] = true
	sim.world.talked_ever[id] = true


func _end_info() -> Dictionary:
	return {"kind": "end", "result": result, "code": fail_code, "minutes": minutes()}


func _where(r: Dictionary, key: String) -> String:
	return "%s:%s %s" % [id, str(r.get("_line", "?")), key]


func _bark_text(bark: String) -> String:
	if bark == "" or not Data.has_dialogue(bark):
		return ""
	var b: Array[Dictionary] = Data.dialogue(bark)
	return str(b[0].get("text", "")) if not b.is_empty() else ""
