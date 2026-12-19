extends Node
## G6a 저장 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_save.tscn
## 1. ① 루프를 넘는 데이터 왕복 (SaveStore 파일 → GameState)
## 2. 화면으로 하다가 저장 → 새 화면에서 이어하기 = 같은 세상 (세상 요약 SV3) → 둘 다 하루 끝까지 = 기록이 같음
## 3. 자동 저장 (06:00 · save_interval_minutes · 하루 끝) · 4. 데이터가 바뀌면 그 루프 06:00부터 (SV6)
## 5. 기록이 어긋나면 잡음 · 6. 3D 위치·방향 (SV4)
## 저장 폴더는 user://test_save/ (시험마다 비움) · 틀리면 종료 코드 1

const DIR: String = "user://test_save/"

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	SaveStore.dir = DIR
	_wipe()
	_round_trip()
	_resume_text()
	_data_changed()
	_tampered()
	await _resume_3d()
	_wipe()
	SaveStore.profile = -1
	print("저장 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passes += 1
		print("  ✓ " + what)
	else:
		_fails += 1
		print("  ✗ " + what)


func _wipe() -> void:
	for n: int in range(1, 6):
		SaveStore.erase(n)


## 플레이 화면 열기 — profile = -1이면 저장 안 함 · load_it = 그 프로필 이어하기
func _open(profile: int, load_it: bool, opening: bool = true) -> PlayText:
	SaveStore.profile = profile
	SaveStore.load_request = load_it
	var play: PlayText = load("res://scenes/play_text.tscn").instantiate()
	play.play_opening = opening
	add_child(play)
	play.set_speed(0)
	return play


func _close(play: PlayText) -> void:
	remove_child(play)
	play.free()


func _press_panel(play: PlayText) -> bool:
	for b: Button in play.panel.buttons():
		if bool(b.get_meta("open", false)):
			b.pressed.emit()
			return true
	return false


## test_play와 같은 몰기 — 집중 모드면 강조 버튼 · 창은 고를 수 있는 첫 버튼 · 잠 창은 가장 긴 칸
func _drive(play: PlayText, until: int) -> void:
	var guard: int = 0
	while play.overlay != "day_end" and play.sim.now < until and guard < 20000:
		guard += 1
		if play.overlay == "sleep":
			play.sleep_buttons[play.sleep_buttons.size() - 2].pressed.emit()
		elif play.overlay in ["talk", "cut"]:
			if not _press_panel(play):
				break
		elif play.sim.rail.focus_waiting():
			if play.focus_buttons.is_empty():
				break
			play.focus_buttons[0].pressed.emit()
		else:
			play.advance()
			play.refresh()


# ── 1 ──

func _round_trip() -> void:
	var g: GameState = GameState.new()
	g.loop = 7
	g.mem["rail_stage"] = 5
	g.mem["bookmark_unlocked"] = true
	g.talked_ever["tk003_square"] = true
	g.ends["slept"] = 3
	g.phil_stats = {"strength": 12}
	g.endings_seen.append("end_good")
	SaveStore.write(1, {"mode": "text", "game": g.to_dict()})
	var d: Dictionary = SaveStore.read(1)
	var back: GameState = GameState.from_dict(d["game"])
	_check(back.loop == 7 and back.mem["rail_stage"] is int and int(back.mem["rail_stage"]) == 5 and bool(back.mem["bookmark_unlocked"])
		and back.talked_ever.has("tk003_square") and int(back.ends["slept"]) == 3 and int(back.phil_stats["strength"]) == 12
		and back.endings_seen.has("end_good") and SaveStore.summary(d).begins_with("루프 7 · 단계 5"),
		"① 왕복 — 루프·기억(정수 그대로)·대화 기록·끝 횟수·스탯·엔딩 (%s)" % SaveStore.summary(d))
	SaveStore.erase(1)


# ── 2·3 ──

func _resume_text() -> void:
	var noon: int = 12 * 60
	# 한 번에 하루
	var ref: PlayText = _open(-1, false)
	_drive(ref, 99999)
	var ref_log: PackedStringArray = ref.sim.log_lines.duplicate()
	var ref_end: String = str(ref.last_end.get("reason", ""))
	_close(ref)
	# 프로필 2로 12:00까지 → 자동 저장 확인 → 저장
	var a: PlayText = _open(2, false)
	var at_start: Dictionary = {}
	_drive(a, 6 * 60 + 1)
	_drive(a, noon)
	var auto: Dictionary = SaveStore.read(2)
	var auto_now: int = int((auto.get("day", {}) as Dictionary).get("now", -1)) if auto.get("day") is Dictionary else -1
	_check(auto_now > noon - Data.cfg_int("save_interval_minutes") - 5 and auto_now <= noon,
		"자동 저장 — %d분마다 (12:00까지 하면 마지막 저장 %s)" % [Data.cfg_int("save_interval_minutes"), Sim.clock(auto_now)])
	a.save_now()
	var saved: Dictionary = SaveStore.read(2)
	var saved_digest: String = a.sim.digest()
	var saved_now: int = a.sim.now
	var saved_log: int = a.sim.replay_log.size()
	_close(a)  # 끄면서 한 번 더 저장 (SV1) — 같은 순간
	# 이어하기
	var b: PlayText = _open(2, true)
	_check(b.load_notes.is_empty() and b.sim.now == saved_now and b.sim.digest() == saved_digest and b.overlay == "",
		"이어하기 — %s · 입력 %d개 재현 · 세상 요약 같음 %s" % [Sim.clock(b.sim.now), saved_log, " · ".join(b.load_notes)])
	_drive(b, 99999)
	var b_log: PackedStringArray = b.sim.log_lines
	var first_diff: String = ""
	for i: int in mini(b_log.size(), ref_log.size()):
		if b_log[i] != ref_log[i]:
			first_diff = "「%s」 · 「%s」" % [b_log[i], ref_log[i]]
			break
	_check(b_log.size() == ref_log.size() and first_diff == "" and str(b.last_end.get("reason", "")) == ref_end,
		"이어서 하루 끝까지 = 한 번에 한 하루 (기록 %d줄 · %d줄 %s · %s)" % [b_log.size(), ref_log.size(), first_diff, ref_end])
	var after: Dictionary = SaveStore.read(2)
	_check(after.get("day") == null and int((after["game"] as Dictionary)["loop"]) == 2,
		"하루 끝 자동 저장 — 다음 루프 06:00부터 (loop %s · day 없음)" % str((after.get("game", {}) as Dictionary).get("loop")))
	_close(b)
	var c: PlayText = _open(2, true)
	_check(c.game.loop == 2 and c.sim.now == c.sim.day_start and c.sim.rail.rail_id == "stage2" and c.load_notes.is_empty(),
		"하루 끝 뒤 이어하기 → 루프 2 · 06:00 · %s" % c.sim.rail.where())
	_close(c)
	SaveStore.erase(2)


# ── 4 ──

func _data_changed() -> void:
	var a: PlayText = _open(3, false)
	_drive(a, 9 * 60)
	a.save_now()
	_close(a)
	var d: Dictionary = SaveStore.read(3)
	d["data_hash"] = "다른 데이터"
	d["game"]["mem"]["없는_변수"] = 1
	var f: FileAccess = FileAccess.open(SaveStore.path(3), FileAccess.WRITE)
	var raw: Dictionary = d.duplicate()
	for k: String in ["game", "day", "phil3d", "bookmarks"]:
		if raw.get(k) != null:
			raw[k] = JSON.from_native(raw[k])
	f.store_string(JSON.stringify(raw))
	f.close()
	var b: PlayText = _open(3, true)
	var notes: String = " · ".join(b.load_notes)
	_check(b.sim.now == b.sim.day_start and b.game.loop == 1 and notes.contains("SV6") and not b.game.mem.has("없는_변수")
		and SaveStore.summary(SaveStore.read(3)).contains("데이터가 바뀜") == false,
		"데이터가 바뀜 → 06:00부터 · 없어진 기억 버림 (%s)" % notes)
	_close(b)
	SaveStore.erase(3)


# ── 5 ──

func _tampered() -> void:
	var a: PlayText = _open(4, false)
	_drive(a, 8 * 60)
	a.save_now()
	_close(a)
	var d: Dictionary = SaveStore.read(4)
	(d["day"] as Dictionary)["digest"] = "어긋남"
	SaveStore.write(4, d)
	var b: PlayText = _open(4, true)
	_check(" ".join(b.load_notes).contains("SV3"), "세상 요약이 다르면 알림 (%s)" % " · ".join(b.load_notes))
	_close(b)
	SaveStore.erase(4)


# ── 6 ──

func _resume_3d() -> void:
	SaveStore.profile = 5
	SaveStore.load_request = false
	var p3: Play3D = load("res://scenes/play_3d.tscn").instantiate()
	p3.auto_input = true
	p3.play_opening = false
	add_child(p3)
	await get_tree().physics_frame
	var play: PlayText = p3.play
	play.set_speed(0)
	_drive(play, 7 * 60 + 5)
	var s: Sim = play.sim
	var g: int = 0
	while (s.phil.moving or play.overlay != "") and g < 200:
		g += 1
		if play.overlay in ["talk", "cut"]:
			_press_panel(play)
		else:
			play.advance()
	p3._snap_phil()  # 시험은 프레임 없이 시간을 몰았음 — 몸체를 지금 장소에 세움
	var spot: Vector3 = p3.phil_body.position + Vector3(0.6, 0, 0.4)
	var ok_place: bool = p3.town.layout.place_at_3d(spot) == s.phil.place
	p3.phil_body.position = spot
	(p3.phil_body.get_node("Figure") as Node3D).rotation.y = 1.25
	play.save_now()
	var saved_place: String = s.phil.place
	remove_child(p3)
	p3.free()
	SaveStore.load_request = true
	var q3: Play3D = load("res://scenes/play_3d.tscn").instantiate()
	q3.auto_input = true
	add_child(q3)
	await get_tree().physics_frame
	var pos: Vector3 = q3.phil_body.position
	var r: float = (q3.phil_body.get_node("Figure") as Node3D).rotation.y
	_check(ok_place and not s.phil.moving and q3.play.sim.phil.place == saved_place and Vector2(pos.x, pos.z).distance_to(Vector2(spot.x, spot.z)) < 0.01 and absf(r - 1.25) < 0.01
		and str(SaveStore.read(5).get("mode", "")) == "3d",
		"3D 이어하기 — %s 그 자리 (%.2f, %.2f) · 방향 %.2f" % [saved_place, pos.x, pos.z, r])
	remove_child(q3)
	q3.free()
	SaveStore.erase(5)
