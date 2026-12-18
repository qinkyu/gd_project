extends Node
## 데이터 로더 — autoload 이름 "Data" (md/godot.md 4장)
## res://data/의 JSON(tools/convert가 csv_edited에서 생성)을 시작할 때 모두 읽어 둔다.
## JSON 숫자는 모두 float로 읽히므로, 시트의 열 타입(int·time)을 보고 int로 되돌린다.

const DATA_DIR: String = "res://data/"
const MANIFEST: String = "_manifest.json"
## 전역 id 표 (system 1.3) — has_id()가 찾는 곳
const GLOBAL_ID_SHEETS: PackedStringArray = ["character", "event", "place", "item", "shop", "container"]

## 데이터 해시 — 세이브 무효 판단에 씀 (system 1.1)
var data_hash: String = ""
## 읽다가 생긴 문제 (비어 있어야 정상)
var load_errors: PackedStringArray = []
## 마을 배치 (map/layout.json 복사본 — G5a TownLayout이 읽음)
var layout: Dictionary = {}

var _sheets: Dictionary[String, Dictionary] = {}  # 시트 이름 → JSON 전체 (rows는 Array[Dictionary])
var _by_id: Dictionary[String, Dictionary] = {}  # 시트 이름 → {id: 행}
var _dialogue_at: Dictionary[String, Array] = {}  # 대화 id → [시트 이름, 첫 행, 끝 행 다음]
var _cfg: Dictionary[String, Variant] = {}  # config id → 값
var _cutscene_at: Dictionary[String, Array] = {}  # 컷신 id → [첫 행, 끝 행 다음] (cutscene 시트)


func _ready() -> void:
	load_all()


## 모든 시트를 다시 읽는다. 문제가 없으면 true
func load_all() -> bool:
	_sheets.clear()
	_by_id.clear()
	_dialogue_at.clear()
	_cutscene_at.clear()
	_cfg.clear()
	load_errors.clear()
	var manifest: Variant = _read_json(DATA_DIR + MANIFEST)
	if not manifest is Dictionary:
		return false
	var man: Dictionary = manifest
	data_hash = str(man.get("data_hash", ""))
	var layout_name: String = str(man.get("layout", ""))
	layout = {}
	if layout_name != "":
		var parsed_layout: Variant = _read_json(DATA_DIR + layout_name)
		if parsed_layout is Dictionary:
			layout = parsed_layout
	var entries: Array = man.get("sheets", [])
	for entry: Variant in entries:
		var info: Dictionary = entry
		var name: String = str(info.get("sheet", ""))
		var parsed: Variant = _read_json(DATA_DIR + name + ".json")
		if parsed is Dictionary:
			_add_sheet(name, parsed)
	return load_errors.is_empty()


## 시트의 모든 행 (주석 행·메모 열은 이미 빠짐)
func sheet(name: String) -> Array[Dictionary]:
	if not _sheets.has(name):
		push_error("Data: 없는 시트 %s" % name)
		return []
	var rows: Array[Dictionary] = _sheets[name]["rows"]
	return rows


## 시트 JSON 전체 (kind · columns · rows · 찾아보기표)
func sheet_info(name: String) -> Dictionary:
	return _sheets.get(name, {})


func sheet_names() -> PackedStringArray:
	return PackedStringArray(_sheets.keys())


## id로 행 하나. 없으면 빈 사전
func row(sheet_name: String, id: String) -> Dictionary:
	var table: Dictionary = _by_id.get(sheet_name, {})
	return table.get(id, {})


## 전역 id 표(인물·이벤트·장소·아이템·상점·보관함)에 있는 id인지
func has_id(id: String) -> bool:
	for name: String in GLOBAL_ID_SHEETS:
		if not row(name, id).is_empty():
			return true
	return false


## 루틴의 label → 행 번호 (펼친 tpl 안 label은 "묶음#n.label"). 없으면 -1
func label_row(sheet_name: String, label: String) -> int:
	var labels: Dictionary = sheet_info(sheet_name).get("labels", {})
	return int(labels.get(label, -1))


## 대화 한 편의 행들 (대사 시트의 dlg 칸이 같은 묶음)
func dialogue(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _dialogue_at.has(id):
		push_error("Data: 없는 대화 %s" % id)
		return result
	var at: Array = _dialogue_at[id]
	var rows: Array[Dictionary] = sheet(str(at[0]))
	result.assign(rows.slice(int(at[1]), int(at[2])))
	return result


func has_dialogue(id: String) -> bool:
	return _dialogue_at.has(id)


## 컷신 한 편의 행들 (cutscene 시트 · 흐름은 대사와 같은 모양으로 풀려 있음 CS4)
func cutscene(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _cutscene_at.has(id):
		push_error("Data: 없는 컷신 %s" % id)
		return result
	var at: Array = _cutscene_at[id]
	result.assign(sheet("cutscene").slice(int(at[0]), int(at[1])))
	return result


func has_cutscene(id: String) -> bool:
	return _cutscene_at.has(id)


## 시험용 대화 더하기 (변환기가 풀어 둔 모양 그대로 — go·menu·line·who·effect_x …)
func add_test_dialogue(id: String, rows: Array[Dictionary]) -> void:
	var name: String = "test_dlg_" + id
	_sheets[name] = {"sheet": name, "kind": "dialogue", "rows": rows}
	_dialogue_at[id] = [name, 0, rows.size()]


func cfg_int(name: String) -> int:
	return int(_cfg_value(name))


func cfg_float(name: String) -> float:
	return float(_cfg_value(name))


func cfg_bool(name: String) -> bool:
	return bool(_cfg_value(name))


## 시각 상수 (분 단위, 예: day_end 30:00 → 1800)
func cfg_time(name: String) -> int:
	return int(_cfg_value(name))


func _cfg_value(name: String) -> Variant:
	if not _cfg.has(name):
		push_error("Data: 없는 cfg %s" % name)
		return 0
	return _cfg[name]


func _read_json(path: String) -> Variant:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		load_errors.append("읽을 수 없음: %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		load_errors.append("JSON 오류: %s" % path)
	return parsed


func _add_sheet(name: String, data: Dictionary) -> void:
	var columns: Dictionary = data.get("columns", {})
	var raw_rows: Array = data.get("rows", [])
	var rows: Array[Dictionary] = []
	var index: Dictionary = {}
	for raw: Variant in raw_rows:
		var r: Dictionary = raw
		_fix_numbers(name, r, columns)
		rows.append(r)
		if r.has("id"):
			index[str(r["id"])] = r
	data["rows"] = rows
	var labels: Dictionary = data.get("labels", {})
	for label: Variant in labels:
		labels[label] = int(labels[label])
	_sheets[name] = data
	_by_id[name] = index
	if name == "config":
		for r: Dictionary in rows:
			_cfg[str(r["id"])] = r.get("value", 0)
	var cuts: Dictionary = data.get("cutscenes", {})
	for id: Variant in cuts:
		var cspan: Array = cuts[id]
		_cutscene_at[str(id)] = [int(cspan[0]), int(cspan[1])]
	var dialogues: Dictionary = data.get("dialogues", {})
	for id: Variant in dialogues:
		var span: Array = dialogues[id]
		_dialogue_at[str(id)] = [name, int(span[0]), int(span[1])]


## float로 읽힌 int·time 열을 int로. config의 value는 그 행의 type을 따름
## 루틴 next/else/fail(ref:label)과 트리거 row는 변환 때 행 번호(int)가 됨
func _fix_numbers(name: String, r: Dictionary, columns: Dictionary) -> void:
	r["_line"] = int(r.get("_line", 0))
	for key: Variant in r.keys():
		var t: String = str(columns.get(key, ""))
		if name == "config" and key == "value":
			t = str(r.get("type", ""))
		if t == "int" or t == "time" or key == "row" or key == "_tpl_line":
			r[key] = int(r[key])
		elif t == "ref:label" and typeof(r[key]) == TYPE_FLOAT:
			r[key] = int(r[key])
