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

	_test_routines()
	print("데이터 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


## G1b — 루틴은 행 번호로 이어지고 tpl은 펼쳐져 있음
func _test_routines() -> void:
	var bad_jumps: int = 0
	var bad_triggers: int = 0
	var routines: int = 0
	for name: String in Data.sheet_names():
		var info: Dictionary = Data.sheet_info(name)
		var kind: String = str(info.get("kind", ""))
		if kind == "routine":
			routines += 1
			var rows: Array[Dictionary] = Data.sheet(name)
			for r: Dictionary in rows:
				if str(r.get("action", "")) == "tpl":
					bad_jumps += 1  # 펼쳐지지 않은 묶음
				for key: String in ["next", "else", "fail"]:
					var v: Variant = r.get(key)
					if typeof(v) != TYPE_INT or int(v) < -1 or int(v) >= rows.size():
						bad_jumps += 1
		elif kind == "trigger":
			var routine: String = name.trim_suffix("_trg")
			for t: Dictionary in Data.sheet(name):
				if t.has("label"):
					var at: int = int(t.get("row", -1))
					var target: Dictionary = Data.sheet(routine)[at] if at >= 0 else {}
					if typeof(t.get("row")) != TYPE_INT or target.get("label", "") != t["label"]:
						bad_triggers += 1
	_check(routines > 0 and bad_jumps == 0, "루틴 %d장 · next/else/fail 모두 행 번호 (-1 = 끝) · tpl 남지 않음 (문제 %d)" % [routines, bad_jumps])
	_check(bad_triggers == 0, "트리거 row가 그 label 행을 가리킴 (문제 %d)" % bad_triggers)
	_check(not Data.sheet_names().has("tpl"), "작성용 tpl 시트는 내보내지 않음")

	# npc_003 리타 square = stage_force 묶음 펼침 (TP4 · TP9)
	var rita: Array[Dictionary] = Data.sheet("npc_003")
	var sq: int = Data.label_row("npc_003", "square")
	var first: Dictionary = rita[sq] if sq >= 0 else {}
	_check(first.get("action", "") == "command" and first.get("talk_id", "") == "tk003_square" and int(first.get("end", 0)) == 438,
		"square 첫 행 = command · tk003_square · end 07:18(438)")
	_check(str(first.get("cond", "")) == "mem.rail_stage == 3" and int(first.get("start", 0)) == 420, "tpl 행의 cond·start가 펼친 첫 행에 붙음")
	_check(int(first.get("next", -2)) == sq + 2 and int(first.get("fail", -2)) == sq + 2, "_after = 묶음 다음 행 (sq+2)")
	var free_row: int = Data.label_row("npc_003", "stage_force#1.free_talk")
	_check(free_row == sq + 1 and str(rita[free_row].get("cond", "")) == "near(rita, phil) && !talked(tk003_square)", "묶음 안 label 고유화 · {self.id}·{talk} 대입")

	# go_home = {self.home}·{self.bed} (아서 lodg… 주인방)
	var home: int = Data.label_row("npc_004", "home")
	var arthur: Dictionary = Data.row("character", "arthur")
	var arthur_rows: Array[Dictionary] = Data.sheet("npc_004")
	_check(home >= 0 and arthur_rows[home].get("target", "") == arthur.get("home", "?") and arthur_rows[home + 1].get("spot", "") == arthur.get("bed", "?"),
		"go_home: target = 아서 home · spot = 아서 bed")
	_check(arthur_rows[home + 2].get("action", "") == "end", "go_home 끝 = end")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("  실패: %s" % label)
