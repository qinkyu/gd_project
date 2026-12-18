class_name WorldState
extends RefCounted
## 세계 상태 — 그날 변수 · 기억(mem) · 문 상태 · 스탯·관계 · 열쇠 (system 3.1 · 4.17 · 4.18)
## 분 시작 기록(TR13): 다른 사람이 바꾼 값은 다음 분에 보이고, 자기가 바꾼 값은 바로 보임

var vars: Dictionary[String, Variant] = {}  # 그날 변수 (scope loop)
var mem: Dictionary[String, Variant] = {}  # 기억 (scope mem — 루프를 넘어 유지)
var doors: Dictionary[String, String] = {}  # 장소·보관함 → open / locked / sealed
var stats: Dictionary[String, Dictionary] = {}  # 인물 → {스탯: 값}
var rels: Dictionary[String, Dictionary] = {}  # "from>to" → {관계 종류: 값}
var keys: Dictionary[String, PackedStringArray] = {}  # 인물 → 열 수 있는 장소·보관함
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
	_reset_stats()
	_reset_keys()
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


func _reset_keys() -> void:
	keys.clear()
	for r: Dictionary in Data.sheet("item_init"):
		var item: Dictionary = Data.row("item", str(r.get("item", "")))
		if str(item.get("kind", "")) != "key":
			continue
		var holder: String = str(r["holder"])
		if not keys.has(holder):
			keys[holder] = PackedStringArray()
		var places: Array = item.get("key_for", [])  # list:place → 배열
		for p: Variant in places:
			keys[holder].append(str(p))


func has_key(who: String, place: String) -> bool:
	return keys.has(who) and keys[who].has(place)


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
