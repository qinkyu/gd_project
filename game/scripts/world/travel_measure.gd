class_name TravelMeasure
extends RefCounted
## 이동 시간 측정 (G5a ⭐4 · system 3.2) — place_link 행마다 내비게이션 경로 길이 ÷ (walk_speed × sec_per_min), 올림, 최소 1
## 결과: map/travel_auto.csv (생성 파일 — Godot 도구만 씀) · 보고서 tools/verify/report/travel.md (build_map.py 값 = place_link auto와 비교)
## place_link 반영은 따로 결정 (G5a에서는 보고만)

const CSV_PATH: String = "../map/travel_auto.csv"
const REPORT_PATH: String = "../tools/verify/report/travel.md"


static func m_per_min() -> float:
	return Data.cfg_float("walk_speed") * Data.cfg_float("sec_per_min")


static func minutes(meters: float) -> int:
	return maxi(1, ceili(meters / m_per_min() - 1e-9))


## place_link 행마다 {from, to, meters, minutes, old, fixed, opening, old_opening} (닿지 못하면 meters = -1)
static func measure(town: Town) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lay: TownLayout = town.layout
	for row: Dictionary in Data.sheet("place_link"):
		var a: String = str(row["from"])
		var b: String = str(row["to"])
		var m: float = -1.0
		if lay.places.has(a) and lay.places.has(b):
			m = town.nav_distance(lay.ref_point(a), lay.ref_point(b))
		out.append({
			"from": a, "to": b, "meters": m, "minutes": minutes(m) if m >= 0.0 else -1,
			"old": int(row.get("auto", 0)), "fixed": int(row.get("fixed", 0)),
			"opening": lay.link_opening(a, b), "old_opening": bool(row.get("opening", false)),
		})
	return out


static func _abs_path(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join(rel).simplify_path()


static func write_csv(rows: Array[Dictionary]) -> String:
	var path: String = _abs_path(CSV_PATH)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_line("from,to,auto,opening,meters")
	for r: Dictionary in rows:
		if int(r["minutes"]) < 0:
			continue
		f.store_line("%s,%s,%d,%s,%.1f" % [r["from"], r["to"], r["minutes"], "TRUE" if r["opening"] else "FALSE", r["meters"]])
	f.close()
	return path


## 보고서 (마크다운) — 요약 줄 목록도 돌려줌
static func write_report(rows: Array[Dictionary]) -> PackedStringArray:
	var same: int = 0
	var diff: Array[Dictionary] = []
	var failed: Array[Dictionary] = []
	var open_diff: Array[Dictionary] = []
	for r: Dictionary in rows:
		if int(r["minutes"]) < 0:
			failed.append(r)
			continue
		if int(r["minutes"]) == int(r["old"]):
			same += 1
		else:
			diff.append(r)
		if bool(r["opening"]) != bool(r["old_opening"]):
			open_diff.append(r)
	var summary: PackedStringArray = [
		"연결 %d · 같음 %d · 다름 %d · 경로 없음 %d · 열린 통로 다름 %d" % [rows.size(), same, diff.size(), failed.size(), open_diff.size()],
	]
	var lines: PackedStringArray = [
		"# 이동 시간 보고 (G5a — 내비게이션 경로 vs build_map.py 격자 값)", "",
		"- 1분 = %.1f m (walk_speed × sec_per_min) · 기준점 W7 (entry spot → 문 안쪽 → 가운데)" % m_per_min(),
		"- " + summary[0], "",
		"## 다름 (place_link auto → 내비게이션)", "",
		"| from | to | auto | 내비 | m | fixed |", "|---|---|---|---|---|---|",
	]
	for r: Dictionary in diff:
		lines.append("| %s | %s | %d | %d | %.1f | %s |" % [r["from"], r["to"], r["old"], r["minutes"], r["meters"], str(r["fixed"]) if int(r["fixed"]) > 0 else ""])
	lines.append_array(["", "## 경로 없음", ""])
	for r: Dictionary in failed:
		lines.append("- %s ↔ %s" % [r["from"], r["to"]])
	lines.append_array(["", "## 열린 통로 다름 (place_link opening → 배치)", ""])
	for r: Dictionary in open_diff:
		lines.append("- %s ↔ %s: %s → %s" % [r["from"], r["to"], r["old_opening"], r["opening"]])
	var path: String = _abs_path(REPORT_PATH)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	for r: Dictionary in diff:
		summary.append("  %s ↔ %s: %d → %d분 (%.1f m)" % [r["from"], r["to"], r["old"], r["minutes"], r["meters"]])
	for r: Dictionary in failed:
		summary.append("  경로 없음: %s ↔ %s" % [r["from"], r["to"]])
	return summary
