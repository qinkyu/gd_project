extends Node
## G6a 저장 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_save.tscn
## 1. ① 루프를 넘는 데이터 왕복 (SaveStore 파일 → GameState)
## 2. 화면으로 하다가 저장 → 새 화면에서 이어하기 = 같은 세상 (세상 요약 SV3) → 둘 다 하루 끝까지 = 기록이 같음
## 3. 자동 저장 (06:00 · save_interval_minutes · 하루 끝) · 4. 데이터가 바뀌면 그 루프 06:00부터 (SV6)
## 5. 기록이 어긋나면 잡음 · 6. 3D 위치·방향 (SV4)
## 7. 책갈피 (G6a-2) — 단계 5·6을 화면으로: 해금 · 저장 · 레일 중 불러오기 막힘 · 되감기(BM1·BM4) · 불러온 날 이어하기 · 대화 중 저장(BM9) · 기억이 흐려짐(BM13)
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
	_bookmarks()
	_items_resume()
	_endings_all()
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
	while b.overlay in ["talk", "cut"]:
		_press_panel(b)  # 06:00 기상 반응 — 닫으면 미뤘던 자동 저장 (SV5)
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


# ── 7 ──

## 집중 모드가 책갈피를 바라거나 cond가 참이 될 때까지 몰기 (책갈피 버튼은 시험이 직접 누름)
func _drive_until(play: PlayText, cond: Callable, limit: int = 5000) -> bool:
	for _i: int in limit:
		if cond.call():
			return true
		if play.overlay == "rewind":
			play.finish_montage()
		elif play.overlay == "sleep":
			play.sleep_buttons[play.sleep_buttons.size() - 2].pressed.emit()
		elif play.overlay in ["talk", "cut"]:
			if not _press_panel(play):
				return false
		elif play.sim.rail.focus_waiting():
			var f: PackedStringArray = play.sim.rail.focus_list()
			if f.has("bookmark_save") or f.has("bookmark_load"):
				return cond.call()
			if play.focus_buttons.is_empty():
				play.advance()  # 같은 분 처리 — 분 시작 기록이 새로 찍혀 곁의 사람이 보임 (화면도 계속 부름)
			else:
				play.focus_buttons[0].pressed.emit()
		else:
			play.advance()
		play.refresh()
	return cond.call()


func _bookmarks() -> void:
	var play: PlayText = _open(1, false, false)
	play.game.mem["rail_stage"] = 5
	play.game.mem["nancy_info"] = true
	play._start_day()
	play.refresh()
	var locked_at_start: String = play.bookmark_save_block()
	# 단계 5 — 기상 혼잣말이 해금 (BM12) → 첫인사 뒤 집중 모드 bookmark_save
	_drive_until(play, func() -> bool: return play.sim.rail.focus_list().has("bookmark_save"))
	var unlocked: bool = bool(play.sim.world.mem.get("bookmark_unlocked", false))
	var focus_btn: bool = not play.focus_buttons.is_empty() and play.focus_buttons[0].text.contains("책갈피에 저장")
	play.focus_buttons[0].pressed.emit()  # → 책갈피 창
	var opened: bool = play.bookmark_open and play.paused()
	(play.bookmark_buttons["save0"] as Button).pressed.emit()
	var label0: String = Bookmarks.label(play.bookmarks[0])
	var saved_now: int = play.sim.now
	var load_no: String = play.bookmark_load_block(0)
	(play.bookmark_buttons["close"] as Button).pressed.emit()
	_check(locked_at_start.contains("BM12") and unlocked and focus_btn and opened and label0.begins_with("루프 1 · %s" % Sim.clock(saved_now))
		and bool(play.sim.world.vars.get("bookmark_saved", false)) and load_no.contains("FO6") and not play.bookmark_open,
		"책갈피 저장 — 처음엔 잠김 · 기상 혼잣말로 해금 · 집중 모드 버튼 → 창(시간 멈춤) → 「%s」 · bookmark_saved · 레일 중 불러오기 막힘(%s)" % [label0, load_no])
	var file_bm: Array = SaveStore.read(1).get("bookmarks", [])
	_check(file_bm.size() == Data.cfg_int("bookmark_slots") and not (file_bm[0] as Dictionary).is_empty(), "책갈피가 프로필 파일에 (BM8 · %d칸)" % file_bm.size())
	# 틀린 대화(*push) → 집중 모드 bookmark_load
	_drive_until(play, func() -> bool: return play.sim.rail.focus_list().has("bookmark_load"))
	var wrong_stage: int = int(play.sim.world.mem.get("rail_stage", 0))
	play.sim.world.stats["phil"]["money"] = 999  # BM4 — 몸의 상태는 책갈피 순간 값으로 돌아가야 함
	play.sim.world.stats["phil"]["strength"] = 50  # 스탯 기본값은 지금 값 (이번 깨어남 phil_wake 뒤)
	var money_then: int = 0
	var base_stats: Dictionary = (play.bookmarks[0]["game0"] as Dictionary).get("phil_stats", {})
	var r: String = play.bookmark_load(0)
	var after_wake: int = int(play.game.phil_stats.get("strength", -1))
	money_then = int(play.sim.world.stats["phil"].get("money", -1))
	var during: bool = play.overlay == "rewind" and play.paused()
	play.finish_montage()
	var s: Sim = play.sim
	_check(r == "" and during and play.overlay == "" and play.game.loop == 2 and int(play.game.ends.get("rewound", 0)) == 1
		and str(play.last_end.get("reason", "")) == "rewound" and s.now == saved_now and s.loop == 2 and s.phil.place == "house_nancy_front"
		and wrong_stage == 6 and int(s.world.mem.get("rail_stage", 0)) == 6 and s.rail.where().begins_with("stage6") and play.load_notes.is_empty(),
		"불러오기 → 되감기 연출 → 루프 2 · rewound · %s %s · 기억 rail_stage 6 · %s %s" % [Sim.clock(s.now), s.phil.place, s.rail.where(), " · ".join(play.load_notes)])
	_check(money_then != 999 and int(s.world.stats["phil"].get("strength", -1)) == after_wake and after_wake >= 50,
		"BM4 — 몸의 상태(money %d)는 책갈피 순간 · 스탯 기본값(strength %d)은 지금 값" % [money_then, int(s.world.stats["phil"].get("strength", -1))])
	# 불러온 날 저장 → 이어하기 = 같은 세상
	play.save_now()
	var dg: String = s.digest()
	_close(play)
	var q: PlayText = _open(1, true)
	_check(q.load_notes.is_empty() and q.sim.digest() == dg and q.sim.rail.where().begins_with("stage6") and q.game.loop == 2,
		"불러온 날을 이어하기 — 바탕 ①(루프 1) + 되감기 입력으로 같은 세상 (%s · %s)" % [q.sim.rail.where(), " · ".join(q.load_notes)])
	# 대화 중 책갈피 (BM9) — 단계 6 약속 대화가 열린 채 저장 → 틀림 → 불러오기 → 그 메뉴에서 다시
	_drive_until(q, func() -> bool: return q.overlay == "talk" and q.sim.talk != null and q.sim.talk.id == "tk015_promise" and q.panel.buttons().size() > 1)
	var talk_ok: bool = q.overlay == "talk"
	var save_talk: String = q.bookmark_save(1)
	var label1: String = Bookmarks.label(q.bookmarks[1])
	_drive_until(q, func() -> bool: return q.sim.rail.focus_list().has("bookmark_load"))
	var r2: String = q.bookmark_load(1)
	q.finish_montage()
	var menu: int = 0
	for b: Button in q.panel.buttons():
		menu += 1 if bool(b.get_meta("open", false)) else 0
	_check(talk_ok and save_talk == "" and label1.contains("대화 중") and r2 == "" and q.overlay == "talk" and q.sim.talk != null
		and q.sim.talk.id == "tk015_promise" and menu >= 2 and q.game.loop == 3 and q.load_notes.is_empty(),
		"BM9 대화 중 저장 「%s」 → 불러오면 그 대화 메뉴에서 (선택지 %d개 · 루프 %d)" % [label1, menu, q.game.loop])
	# BM13 — 데이터가 바뀐 책갈피
	(q.bookmarks[0] as Dictionary)["data_hash"] = "옛 데이터"
	_check(Bookmarks.label(q.bookmarks[0]).contains("기억이 흐려짐") and q.bookmark_load_block(0).contains("BM13"),
		"BM13 — 데이터가 바뀐 책갈피는 「기억이 흐려짐」 · 불러오기 막힘")
	# BM4 직접 — 실제 하루는 책갈피 순간 몸 상태가 기본값과 같아 구별이 안 돼서 rewind_to를 바로 부름
	var g2: GameState = GameState.from_dict(q.game.to_dict())
	g2.phil_stats["money"] = 555
	g2.phil_stats["strength"] = 77
	var money_before: int = int(q.sim.world.stats["phil"]["money"])
	q.sim.rewind_to(g2)
	_check(int(q.sim.world.stats["phil"]["money"]) == money_before and int(q.sim.world.stats["phil"]["strength"]) == 77,
		"BM4 rewind_to — 몸 상태(money %d)는 책갈피 순간 그대로 · 나머지(strength %d)는 지금 기본값" % [int(q.sim.world.stats["phil"]["money"]), int(q.sim.world.stats["phil"]["strength"])])
	# BM9 직접 — 고른 경로대로 두 번째 메뉴까지 (약속 대화는 선택지가 한 번뿐이라 따로)
	# 첫 줄 → 메뉴1(가·나) → 나 → 메뉴2(다·라)
	var rows: Array[Dictionary] = [
		{"_line": 4, "line": true, "who": "nancy", "text": "첫 줄", "go": 1},
		{"_line": 5, "menu": [2, 3]},
		{"_line": 6, "line": true, "who": "phil", "text": "가", "go": -1, "pick": "a"},
		{"_line": 7, "line": true, "who": "phil", "text": "나", "go": 4, "pick": "b"},
		{"_line": 8, "menu": [5, 6]},
		{"_line": 9, "line": true, "who": "phil", "text": "다", "go": -1},
		{"_line": 10, "line": true, "who": "phil", "text": "라", "go": -1},
	]
	Data.add_test_dialogue("tk015_tbm", rows)
	q.sim.talk = DialogueRunner.new(q.sim, "tk015_tbm", "nancy")
	q.sim.talk_restore([1])
	var m2: Dictionary = q.sim.talk.step()
	var texts: PackedStringArray = []
	for o: Dictionary in m2.get("options", []):
		texts.append(str(o["text"]))
	_check(str(m2.get("kind", "")) == "menu" and texts == PackedStringArray(["다", "라"]) and q.sim.talk.path == PackedInt32Array([1]),
		"BM9 talk_restore — 경로 [1]대로 「나」를 고르고 두 번째 메뉴(%s)에서 멈춤" % ",".join(texts))
	q.sim.talk = null
	_close(q)
	SaveStore.erase(1)


# ── 8. 아이템 이어하기 (G6b) — 주운 것·장착·버린 것이 재현으로 같음 ──

func _items_resume() -> void:
	var play: PlayText = _open(2, false, false)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	play.refresh()
	var s: Sim = play.sim
	while play.overlay in ["talk", "cut"]:
		_press_panel(play)  # 06:00 기상 반응 (WK1)
	var r1: String = s.phil_pickup("pencil")
	for i: int in 30:
		play.advance()
	var r2: String = s.phil_drop("pencil")
	play.advance()
	play.save_now(true)
	var dg: String = s.digest()
	_close(play)
	var q: PlayText = _open(2, true, false)
	_check(r1 == "" and q.overlay == "" and r2 == "" and q.load_notes.is_empty() and q.sim.digest() == dg and q.sim.items.on_ground("lodg_rm1").has("pencil")
		and q.sim.items.count("phil", "pencil") == 0,
		"아이템 입력(줍기·버리기)이 저장 → 이어하기 재현으로 같음 (%s)" % " · ".join(q.load_notes))
	_close(q)
	SaveStore.erase(2)


## G6f-1 엔딩 목록 (타이틀) — 세 프로필에서 본 엔딩을 합침 · 하나도 없으면 빈 목록 (버튼이 안 보임)
func _endings_all() -> void:
	_wipe()
	var none: bool = SaveStore.endings_seen_all().is_empty()
	var g1: GameState = GameState.new()
	g1.endings_seen = PackedStringArray(["good_end"])
	var g2: GameState = GameState.new()
	g2.endings_seen = PackedStringArray(["good_end", "true_end"])
	SaveStore.write(1, {"mode": "text", "game": g1.to_dict()})
	SaveStore.write(3, {"mode": "3d", "game": g2.to_dict()})
	var all: PackedStringArray = SaveStore.endings_seen_all()
	_check(none and all.size() == 2 and all.has("good_end") and all.has("true_end"), "엔딩 목록 — 세 프로필 합침 %s · 하나도 없으면 비어 있음 (ED5)" % str(all))
