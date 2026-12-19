class_name SaveStore
extends RefCounted
## 프로필 파일 (6.4 SV · G6a) — user://save_{n}.json 한 프로필 = 한 파일
##   version · data_hash · saved_unix · mode(3d|text)
##   game  = ① 루프를 넘는 데이터 (GameState.to_dict)
##   day   = ② 지금 루프의 재실행 기록 {steps, log, digest, now} — 없으면(null) 그 루프 06:00부터
##   phil3d = 필의 3D 위치·방향 (SV4)
##   bookmarks = ③ 책갈피 (G6a-2)
## 값 사전은 JSON.from_native로 감쌈 — 정수·실수·Packed 배열이 그대로 돌아옴
## 화면 사이 전달: 타이틀이 profile·load_request·mode를 정하고 플레이 화면이 읽음

const VERSION: int = 2  # 2 = 일지(game.journal) 더함 (G6e-3 · 옛 저장은 빈 일지로 읽음)

static var profile: int = -1  # 플레이 화면이 쓸 프로필 (-1 = 저장 안 함 — 시험·화면 확인)
static var load_request: bool = false  # 플레이 화면이 이 프로필을 불러와 시작
static var open_profiles: bool = false  # 타이틀이 프로필 화면부터 (엔딩 뒤 [처음부터] ED6)
static var dir: String = "user://"  # 시험은 다른 폴더


static func path(n: int) -> String:
	return dir.path_join("save_%d.json" % n)


static func exists(n: int) -> bool:
	return FileAccess.file_exists(path(n))


## 읽기 — 없거나 깨졌으면 빈 사전
static func read(n: int) -> Dictionary:
	if not exists(n):
		return {}
	var text: String = FileAccess.get_file_as_string(path(n))
	var raw: Variant = JSON.parse_string(text)
	if not raw is Dictionary:
		push_warning("저장 파일 %s를 읽지 못함" % path(n))
		return {}
	var d: Dictionary = raw
	var out: Dictionary = d.duplicate()
	for k: String in ["game", "day", "phil3d", "bookmarks"]:
		if d.get(k) != null:
			out[k] = JSON.to_native(d[k])
	return out


static func write(n: int, data: Dictionary) -> bool:
	var d: Dictionary = data.duplicate()
	d["version"] = VERSION
	d["data_hash"] = Data.data_hash
	d["saved_unix"] = int(Time.get_unix_time_from_system())
	for k: String in ["game", "day", "phil3d", "bookmarks"]:
		if d.get(k) != null:
			d[k] = JSON.from_native(d[k])
	DirAccess.make_dir_recursive_absolute(dir)
	var f: FileAccess = FileAccess.open(path(n), FileAccess.WRITE)
	if f == null:
		push_error("저장 실패 %s (%s)" % [path(n), error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return true


static func erase(n: int) -> void:
	if exists(n):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path(n)))


## 같은 데이터로 만든 저장인가 (SV6 · BM13)
static func same_data(d: Dictionary) -> bool:
	return str(d.get("data_hash", "")) == Data.data_hash


## 가장 최근 프로필 (없으면 -1) — 타이틀 [이어하기]
static func latest() -> int:
	var best: int = -1
	var best_t: int = -1
	for n: int in range(1, Data.cfg_int("save_profiles") + 1):
		var d: Dictionary = read(n)
		if not d.is_empty() and int(d.get("saved_unix", 0)) > best_t:
			best_t = int(d.get("saved_unix", 0))
			best = n
	return best


## 프로필 이름 (G4 ⭐12 — "프로필 N" + "루프 N · 단계 N")
## 세 프로필에서 본 엔딩을 합침 (엔딩 목록 — 타이틀 · ED5)
static func endings_seen_all() -> PackedStringArray:
	var out: PackedStringArray = []
	for n: int in range(1, Data.cfg_int("save_profiles") + 1):
		if not exists(n):
			continue
		var g: Dictionary = read(n).get("game", {})
		for e: Variant in g.get("endings_seen", []):
			if not out.has(str(e)):
				out.append(str(e))
	return out


static func summary(d: Dictionary) -> String:
	if d.is_empty():
		return "비어 있음"
	var g: Dictionary = d.get("game", {})
	var mem: Dictionary = g.get("mem", {})
	var day: Variant = d.get("day")
	var at: String = Sim.clock(int((day as Dictionary).get("now", 0))) if day is Dictionary else "06:00"
	var out: String = "루프 %d · 단계 %s · %s · %s" % [int(g.get("loop", 1)), str(mem.get("rail_stage", 1)), at, "3D" if str(d.get("mode", "")) == "3d" else "텍스트"]
	if not same_data(d):
		out += " · 데이터가 바뀜 (루프 처음부터)"
	return out
