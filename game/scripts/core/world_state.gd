class_name WorldState
extends RefCounted
## 세계 상태 — 그날 변수 · 기억(mem) · 문·보관함 상태 · 스탯·관계 (system 3.1 · 4.17 · 4.18) · 아이템은 Items (G6b)
## 분 시작 기록(TR13): 다른 사람이 바꾼 값은 다음 분에 보이고, 자기가 바꾼 값은 바로 보임

var vars: Dictionary[String, Variant] = {}  # 그날 변수 (scope loop)
var mem: Dictionary[String, Variant] = {}  # 기억 (scope mem — 루프를 넘어 유지)
var doors: Dictionary[String, String] = {}  # 장소·보관함 → open / locked / sealed
var stats: Dictionary[String, Dictionary] = {}  # 인물 → {스탯: 값}
var rels: Dictionary[String, Dictionary] = {}  # "from>to" → {관계 종류: 값}
var items: Items = null  # 세상의 아이템 (Sim이 넣음 · 열쇠 판정)
var talked_today: Dictionary[String, bool] = {}  # 대화 id → 이 루프에 끝까지 함 (talked)
var chosen_today: Dictionary[String, bool] = {}  # "대화|선택지" → 이 루프에 고름 (chose — 고르는 즉시, CH10)
var talked_ever: Dictionary[String, bool] = {}  # 필 기억 — 루프를 넘는 대화 기록 (ever_talked)
var chosen_ever: Dictionary[String, bool] = {}  # 필 기억 — 루프를 넘는 선택 기록 (ever_chose)
var met_today: Dictionary[String, bool] = {}  # "a|b" (이름 순) → 만남
var acted_today: Dictionary[String, bool] = {}  # "행동|대상" · "행동|" → 필이 이 루프에 함 (acted · G4a)
var saw_today: Dictionary[String, bool] = {}  # "본 사람|행동|대상" · "본 사람|행동|" → 목격 (saw · G4a는 witness always만)

var _snap_vars: Dictionary = {}
var _snap_mem: Dictionary = {}
var _snap_doors: Dictionary = {}
var _written: Dictionary[String, String] = {}  # "var:x" → 이번 분에 쓴 사람


## 루프 시작: 그날 변수·문·스탯·관계·열쇠를 처음 값으로. mem은 first_loop일 때만 처음 값
func reset_loop(first_loop: bool) -> void:
	vars.clear()
	if first_loop:
		mem.clear()
		talked_ever.clear()
		chosen_ever.clear()
	for r: Dictionary in Data.sheet("variable"):
		var value: Variant = _parse_default(r)
		if str(r.get("scope", "loop")) == "mem":
			if first_loop or not mem.has(str(r["id"])):
				mem[str(r["id"])] = value
		else:
			vars[str(r["id"])] = value
	doors.clear()
	for r: Dictionary in Data.sheet("place"):
		doors[str(r["id"])] = str(r.get("lock_init", "open"))
	for r: Dictionary in Data.sheet("container"):
		doors[str(r["id"])] = str(r.get("lock_init", "open"))  # 보관함 잠금 (BX11 · persist도 매 루프)
	_reset_stats()
	talked_today.clear()
	chosen_today.clear()
	met_today.clear()
	acted_today.clear()
	saw_today.clear()
	begin_minute()


func _parse_default(r: Dictionary) -> Variant:
	var raw: String = str(r.get("default", ""))
	if str(r.get("type", "")) == "bool":
		return raw.to_upper() == "TRUE"
	return int(raw) if raw.is_valid_int() else 0


func _reset_stats() -> void:
	stats.clear()
	var defaults: Dictionary = {}
	for s: Dictionary in Data.sheet("stat"):
		if str(s.get("kind", "stat")) == "stat":
			defaults[str(s["id"])] = int(s.get("default", 0))
	for c: Dictionary in Data.sheet("character"):
		stats[str(c["id"])] = defaults.duplicate()
	for r: Dictionary in Data.sheet("npc_stat"):
		var id: String = str(r["id"])
		if not stats.has(id):
			stats[id] = defaults.duplicate()
		for k: Variant in r:
			var key: String = str(k)
			if not key.begins_with("_") and key != "id":
				stats[id][key] = int(r[k])
	rels.clear()
	for r: Dictionary in Data.sheet("relation"):
		var values: Dictionary = {}
		for k: Variant in r:
			var key: String = str(k)
			if key not in ["from", "to", "tie"] and not key.begins_with("_"):
				values[key] = int(r[k])
		values["tie"] = str(r.get("tie", ""))
		rels["%s>%s" % [r["from"], r["to"]]] = values


## 관계 값 — relation.csv에 없는 쌍·종류는 stat.csv 기본값 (신뢰 20 등 · 1.4 "기본값과 다른 쌍만" · G6c에서 고침)
func rel_get(a: String, b: String, kind: String) -> int:
	var r: Dictionary = rels.get("%s>%s" % [a, b], {})
	if r.has(kind):
		return int(r[kind])
	return int(Data.row("stat", kind).get("default", 0))


func rel_add(a: String, b: String, kind: String, n: int) -> void:
	var key: String = "%s>%s" % [a, b]
	if not rels.has(key):
		rels[key] = {}
	rels[key][kind] = rel_get(a, b, kind) + n


## 열쇠 = 지금 몸에 지닌 아이템 (KY4 · G6b — 전에는 처음 배치표만 봄)
func has_key(who: String, place: String) -> bool:
	return items != null and items.has_key(who, place)


## 분 시작 기록 (TR13 단계 0)
func begin_minute() -> void:
	_snap_vars = vars.duplicate()
	_snap_mem = mem.duplicate()
	_snap_doors = doors.duplicate()
	_written.clear()


func read_var(name: String, reader: String) -> Variant:
	return vars.get(name) if _written.get("var:" + name, "") == reader else _snap_vars.get(name)


func read_mem(name: String, reader: String) -> Variant:
	return mem.get(name) if _written.get("mem:" + name, "") == reader else _snap_mem.get(name)


func read_door(place: String, reader: String) -> String:
	if _written.get("door:" + place, "") == reader:
		return str(doors.get(place, "open"))
	return str(_snap_doors.get(place, "open"))


## 값 쓰기. 같은 분에 다른 사람이 이미 다른 값을 썼으면 경고 문장을 돌려줌 (TR13-3)
func write(kind: String, name: String, value: Variant, writer: String) -> String:
	var key: String = kind + ":" + name
	var table: Dictionary = vars if kind == "var" else mem if kind == "mem" else doors
	var warn: String = ""
	if _written.has(key) and _written[key] != writer and table.get(name) != value:
		warn = "같은 분에 %s(%s)와 %s가 %s를 다르게 씀" % [_written[key], str(table.get(name)), writer, name]
	table[name] = value
	_written[key] = writer
	return warn
