extends Node
## G1 데이터 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_data.tscn
## 하나라도 틀리면 종료 코드 1

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	_check(Data.load_errors.is_empty(), "읽기 오류 없음 %s" % str(Data.load_errors))

	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/_manifest.json"))
	var entries: Array = manifest["sheets"]
	_check(Data.sheet_names().size() == entries.size(), "시트 수 %d = manifest %d" % [Data.sheet_names().size(), entries.size()])
	var expected_rows: int = 0
	var loaded_rows: int = 0
	for entry: Variant in entries:
		var info: Dictionary = entry
		expected_rows += int(info["rows"])
		loaded_rows += Data.sheet(str(info["sheet"])).size()
	_check(loaded_rows == expected_rows, "행 수 %d = manifest %d" % [loaded_rows, expected_rows])
	_check(Data.data_hash.length() == 16, "데이터 해시 %s" % Data.data_hash)

	# 표 시트 · id 조회
	var phil: Dictionary = Data.row("character", "phil")
	_check(phil.get("name", "") == "필", "character phil 이름 = 필")
	_check(typeof(phil.get("age")) == TYPE_INT and int(phil["age"]) == 35, "int 열은 int (phil 나이 35)")
	_check(Data.has_id("lucy") and Data.has_id("restaurant") and not Data.has_id("nobody"), "전역 id 조회")

	# config — 행마다 type을 따름
	_check(is_equal_approx(Data.cfg_float("sec_per_min"), 1.5), "cfg_float sec_per_min = 1.5")
	_check(Data.cfg_time("day_end") == 1800, "cfg_time day_end 30:00 = 1800분")
	_check(Data.cfg_int("rob_stealth_gain") == 3, "cfg_int rob_stealth_gain = 3")

	# 루틴 — 시각은 분, !는 강제 시작
	var ev: Dictionary = Data.sheet("event_001")[0]
	_check(typeof(ev.get("start")) == TYPE_INT and int(ev["start"]) == 420 and bool(ev.get("start_force", false)), "event_001 첫 행 !07:00 → 420 + 강제")
	var lucy_first: Dictionary = Data.sheet("npc_009")[0]
	_check(int(lucy_first.get("end", 0)) == 363 and not lucy_first.has("label"), "npc_009 첫 행 end 06:03 = 363 · 빈 칸은 키 없음")

	# 트리거 조건식 — 식 안의 시각도 분
	var blessed: Dictionary = Data.sheet("npc_009_trg")[1]
	_check(str(blessed.get("cond", "")).ends_with("time < 530"), "조건식 시각 08:50 → 530")

	# 대사 — 대화 id로 한 편
	var prep: Array[Dictionary] = Data.dialogue("tk009_prep")
	_check(prep.size() == 5 and prep[0].get("speaker", "") == "lucy", "tk009_prep 5줄 · 첫 화자 lucy")
	_check(Data.has_dialogue("bk001_to_nancy"), "bark bk001_to_nancy 있음")

	print("데이터 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("  실패: %s" % label)
