extends Node
## G4b 텍스트 플레이 화면 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_play.tscn
## 화면(PlayText)을 띄운 채 버튼을 눌러 진행 — 화면이 규칙을 새로 만들지 않고 Sim의 필 입력 함수만 부르는지 확인
## 1. 단계 1 하루를 화면으로 끝까지 (집중 모드면 강조된 버튼 · 대화는 고를 수 있는 첫 선택지 · 컷신은 다음 → 닫기)
##    → idle 봇(talk_auto) 하루와 기록이 같아야 함 (결정 10)
## 2. 화면 요소: 시간 흐름(속도·정지·빨리 감기) · 갈 곳·돌아서기 · 행동 버튼(회색·숨김) · 하루 끝 → 다음 날
## 틀리면 종료 코드 1

const SCENE: String = "res://scenes/play_text.tscn"

var _fails: int = 0
var _passes: int = 0


func _ready() -> void:
	Settings.path = "user://test_settings.cfg"  # 사용자 설정을 건드리지 않음 (G6f-2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.load_file()
	_play_stage1()
	_screen_parts()
	_talk_time()
	_van_time()
	_sleep_window()
	_stage4_sleep()
	_items_screen()
	_trade_screen()
	_combat_screen()
	_end_screen()
	_overhear_screen()
	_journal_screen()
	_end_fx_reasons()
	_ending_flow()
	_pause_menu()
	_settings_keys()
	_debug_window()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	print("플레이 화면 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _open(opening: bool) -> PlayText:
	var play: PlayText = load(SCENE).instantiate()
	play.play_opening = opening
	play.play_wake = opening  # 단위 시험은 06:00 기상 반응 창도 끔 (단계 1 하루 비교는 켬)
	add_child(play)
	return play


func _close(play: PlayText) -> void:
	remove_child(play)
	play.free()


## 덮는 창의 버튼 하나 누름 — 선택지면 고를 수 있는 첫 것 (talk_auto의 first_open과 같음)
func _press_panel(play: PlayText) -> bool:
	for b: Button in play.panel.buttons():
		if bool(b.get_meta("open", false)):
			b.pressed.emit()
			return true
	return false


# ── 1. 단계 1 하루 ──

func _play_stage1() -> void:
	var play: PlayText = _open(true)
	var opening: bool = play.overlay == "cut" and play.sim.cut != null and play.sim.cut.id == "opening"
	var presses: int = 0
	var panels: int = 0
	var guard: int = 0
	while play.overlay != "day_end" and guard < 20000:
		guard += 1
		if play.overlay == "sleep":
			play.sleep_buttons[play.sleep_buttons.size() - 2].pressed.emit()  # 가장 긴 칸 (봇과 같음)
		elif play.overlay in ["talk", "cut"]:
			if not _press_panel(play):
				break
			panels += 1
		elif play.sim.rail.focus_waiting():
			if play.focus_buttons.is_empty():
				print("      집중 모드인데 강조된 버튼 없음 — %s %s" % [Sim.clock(play.sim.now), ",".join(play.sim.rail.focus_list())])
				break
			play.focus_buttons[0].pressed.emit()
			presses += 1
		else:
			play.advance()
			play.refresh()
	var sim: Sim = play.sim
	var errors: PackedStringArray = sim.errors + sim.eval.errors
	_check(opening, "새 게임 → 컷신 opening이 먼저 뜸 (G4 결정 9)")
	_check(play.overlay == "day_end" and str(play.last_end.get("reason", "")) == "slept" and int(play.game.mem.get("rail_stage", 0)) == 2,
		"화면으로 단계 1 끝까지 — slept · 단계 1 → 2 (%s · 집중 모드 버튼 %d번 · 창 버튼 %d번)" % [str(play.last_end.get("reason", "?")), presses, panels])
	_check(sim.rail.stuck.is_empty() and errors.is_empty(), "막힘 0 · 오류 0 (%s)" % ", ".join(errors.slice(0, 3)))
	var cuts: String = ",".join(sim.cuts)
	_check(cuts.contains("van_leave") and cuts.contains("van_return"), "중계차 컷신이 창으로 뜸 (%s)" % cuts)
	var said: String = "\n".join(play.said)
	_check(said.contains("뜨거운 물이 안 나오잖아") and said.contains("📍"), "기록 창에 혼잣말·도착이 쌓임")
	# 봇 하루와 같은가 (컷신 줄 빼고)
	var g: GameState = GameState.new()
	var ref: Sim = g.start_day("player")
	var bot: RailBot = RailBot.new("idle")
	ref.phil_bot = bot.act
	ref.run_day()
	var a: PackedStringArray = _no_cut(sim.log_lines)
	var b: PackedStringArray = _no_cut(ref.log_lines)
	var first_diff: String = ""
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			first_diff = "화면 「%s」 · 봇 「%s」" % [a[i], b[i]]
			break
	_check(a.size() == b.size() and first_diff == "", "화면 하루 = idle 봇 하루 (기록 %d줄 · %d줄 %s)" % [a.size(), b.size(), first_diff])
	ref.close()
	# 하루 끝 → 끝 연출(WK2) → 다음 날
	var fx: bool = play.end_fx_stage == 0 and play.end_caption.contains("조용히 어두워진다")
	play.finish_end_fx()
	var day_end_text: String = ""
	for c: Node in play._day_box.get_children():
		if c is Label:
			day_end_text += (c as Label).text + " "
	_check(fx and day_end_text.contains("레일 단계 1 → 2"), "하루 끝 — 끝 연출 「%s」 → 시계 → 요약 %s" % [play.end_caption, day_end_text.strip_edges().replace("\n", " · ")])
	for c: Node in play._day_box.get_children():
		if c is Button:
			(c as Button).pressed.emit()
	while play.overlay in ["talk", "cut"]:
		_press_panel(play)  # 06:00 기상 반응 (WK1)
	play.advance()
	_check(play.overlay == "" and play.game.loop == 2 and play.sim.rail.rail_id == "stage2", "[다음 날] → 루프 2 · 06:00 stage2 켜짐 (%s)" % play.sim.rail.where())
	_close(play)


func _no_cut(lines: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for l: String in lines:
		if not l.contains("컷신"):
			out.append(l)
	return out


# ── 2. 화면 요소 ──

func _row(rail: String, step: int, label: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"_line": step, "rail": rail, "step": step, "label": label, "late": "none", "sleep": "none"}
	r.merge(extra, true)
	return r


func _screen_parts() -> void:
	# 시간: ×1 = sec_per_min초에 1분 · 정지 · 기다리기는 fast_forward_mul배
	var play: PlayText = _open(false)
	var spm: float = Data.cfg_float("sec_per_min")
	var t0: int = play.sim.now
	play.set_speed(1)
	play._process(spm * 3.0 + 0.01)
	var after1: int = play.sim.now
	play.set_speed(0)
	play._process(10.0)
	_check(after1 == t0 + 3 and play.sim.now == after1, "×1 = %.1f초에 1분 (%s → %s) · ⏸ 정지" % [spm, Sim.clock(t0), Sim.clock(after1)])
	_close(play)

	# 갈 곳 버튼 · 돌아서기 · 기다리기 빨리 감기 (가짜 레일: 숙소1에 묶임 · 06:30까지 기다리기)
	play = _open(false)
	play.sim.rail.use_rows([_row("t", 1, "room", {"start_x": "true", "goal_x": "", "places": "lodg_rm1", "wait_until": 6 * 60 + 30})])
	play.advance()
	play.refresh()
	var move_btns: int = 0
	for c: Node in play._moves.get_children():
		if c is Button:
			move_btns += 1
	var out_place: String = play.sim.travel.neighbors("lodg_rm1")[0]
	play.press_move(out_place)
	var said: String = "\n".join(play.said)
	_check(move_btns == play.sim.travel.neighbors("lodg_rm1").size() and play.sim.phil.place == "lodg_rm1" and not play.sim.phil.moving
		and said.contains(play.sim.dialogue_text("bk001_turn_back")),
		"갈 곳 버튼 %d개 · 레일 밖 %s 누르면 돌아서며 혼잣말 (RL4)" % [move_btns, out_place])
	var wait_btn: Button = null
	for c: Node in play._acts.get_children():
		if c is Button and (c as Button).text.contains("06:30까지 기다리기"):
			wait_btn = c
	_check(wait_btn != null, "기다리기 버튼 = 레일 wait_until 시각 하나 (G4b 결정 5)")
	if wait_btn != null:
		wait_btn.pressed.emit()
		var w0: int = play.sim.now
		play.set_speed(1)
		play._process(spm / float(Data.cfg_int("fast_forward_mul")) * 5.0 + 0.0001)
		_check(play.sim.now - w0 == 5, "기다리는 동안 ×%d 빨리 감기 (%d분)" % [Data.cfg_int("fast_forward_mul"), play.sim.now - w0])
	_close(play)

	# 행동 버튼 — 장소 조건 · 회색 · 레일 숨김(RL6) · 죽음은 G6
	play = _open(false)
	play.sim.rail.use_rows([])
	play.sim.phil.place = "lodg_bath"
	play.sim.phil.take_snapshot()
	play.advance()
	play.refresh()
	var ids: PackedStringArray = []
	for a: Dictionary in play.sim.phil_actions():
		ids.append(str(a["id"]))
	_check(ids.has("practice_speech") and not ids.has("toaster_bath") and not ids.has("exercise"),
		"욕실 행동 = 말하기 연습 · 공원 운동은 안 보임 · 죽음 행동은 G6까지 숨김 (%s)" % ",".join(ids))
	var speech_btn: Button = null
	for c: Node in play._acts.get_children():
		if c is Button and (c as Button).text.contains(str(Data.row("player_action", "practice_speech")["name"])):
			speech_btn = c
	if speech_btn != null:
		speech_btn.pressed.emit()
	_check(play.sim.phil.action == "act" and play.sim.phil.busy_until == play.sim.now + 30, "행동 버튼 → 30분 행동 (%s)" % play.sim.phil.action)
	var pick: Dictionary = Data.row("player_action", "pick_lock")
	var hidden_free: bool = play.sim.rail.act_hidden(pick)
	play.sim.rail.use_rows([_row("t", 1, "x", {"start_x": "true", "goal_x": ""})])
	play.sim.rail.update()
	_check(not hidden_free and play.sim.rail.act_hidden(pick) and play.sim.rail.act_hidden(Data.row("player_action", "shoot_self")),
		"RL6 — 레일이 켜지면 자물쇠 따기·스스로 죽음 숨김")
	play.sim.world.stats["phil"]["speech"] = 0
	_check(not play.sim.eval.test(str(Data.row("player_action", "compliment").get("cond_x", "")), "phil", "radio", "t"), "칭찬하기는 라디오를 대상으로 안 함 (2026-12-18 결정)")
	_check(play.sim.act_gray(Data.row("player_action", "compliment"), "rita") == "bk001_speech_low", "회색 조건 — 화술이 모자라면 칭찬하기 🔒 + 혼잣말 bk001_speech_low")
	_close(play)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passes += 1
		print("  ✓ " + what)
	else:
		_fails += 1
		print("  ✗ " + what)


# ── 3. 대화 시간 (system 7.6 — 마치면 그만큼 한 번에 경과 · 2026-12-18 사용자 발견) ──

func _talk_time() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	var g: int = 0
	while play.overlay != "talk" and g < 3000:
		g += 1
		play.advance()
	var sim: Sim = play.sim
	var opened: String = Sim.clock(sim.now)
	var guard: int = 0
	while play.overlay == "talk" and guard < 50:
		guard += 1
		_press_panel(play)
	var last: String = sim.talks[sim.talks.size() - 1]
	var mins: int = int(last.get_slice(" · ", 1).get_slice("분", 0))
	var at: int = int(last.substr(0, 2)) * 60 + int(last.substr(3, 2))
	_check(play.overlay == "" and sim.now == at + mins and sim.phil.talk_until <= sim.now and sim.phil_block() == "",
		"대화를 닫으면 대화 시간만큼 바로 경과 — %s 열림 · %s %d분 → 닫자마자 %s (필 풀림)" % [opened, last.substr(0, 5), mins, Sim.clock(sim.now)])
	_close(play)


# ── 4. 봉인된 차 안 (VH3 — 중계차 12:30 → 18:00 · 2026-12-18 사용자 발견) ──

func _van_time() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	var sim: Sim = play.sim
	var g: int = 0
	while not (play.overlay == "cut" and sim.cut != null and sim.cut.id == "van_leave") and g < 3000:
		g += 1
		play.refresh()
		if play.overlay == "talk":
			_press_panel(play)
		elif sim.rail.focus_waiting() and not play.focus_buttons.is_empty():
			play.focus_buttons[0].pressed.emit()
		else:
			play.advance()
	var opened: String = Sim.clock(sim.now)
	var guard: int = 0
	while play.overlay == "cut" and sim.cut != null and sim.cut.id == "van_leave" and guard < 50:
		guard += 1
		_press_panel(play)
	_check(play.overlay == "cut" and sim.cut != null and sim.cut.id == "van_return" and Sim.clock(sim.now) == "18:00",
		"출발 컷신(%s)을 닫으면 봉인된 차 안 시간이 한 번에 지나 18:00 복귀 컷신 (%s · %s)" % [opened, Sim.clock(sim.now), sim.cut.id if sim.cut != null else play.overlay])
	_close(play)


# ── 5. 잠 시간 창 (SL3·SL4 — 고른 깰 시각까지 한 번에 · [일어나기] 없음 · 2026-12-18 사용자 결정) ──

func _btn_texts(play: PlayText) -> String:
	var out: PackedStringArray = []
	for b: Node in play._acts.get_children():
		if b is Button:
			out.append((b as Button).text)
	return " | ".join(out)


func _sleep_window() -> void:
	var T: Callable = func(h: int, m: int) -> int: return h * 60 + m
	# window — 20:00 숙소1: 20:30 … 29:30 + "06:00 = 그대로 마감" + [취소]
	var play: PlayText = _open(false)
	play.set_speed(1)
	var sim: Sim = play.sim
	sim.rail.use_rows([_row("t", 1, "s", {"start_x": "true", "goal_x": "", "sleep": "window"})])
	sim.step()
	sim.now = T.call(20, 0)
	play.refresh()
	var has_btn: bool = _btn_texts(play).contains("💤 잠자기…")
	play.open_sleep_window()
	var texts: PackedStringArray = []
	for b: Button in play.sleep_buttons:
		texts.append(b.text)
	var t0: int = sim.now
	play._process(30.0)
	_check(has_btn and play.overlay == "sleep" and texts.size() == 21 and texts[0] == "30분 → 20:30" and texts[1] == "1시간 → 21:00"
		and texts[19] == "06:00 = 그대로 마감" and texts[20] == "취소" and sim.now == t0 and play.paused(),
		"SL3 시간 창 — [잠자기…] → %d칸 (%s · %s · %s) · 떠 있는 동안 시간 멈춤" % [texts.size(), texts[0] if texts.size() > 0 else "", texts[1] if texts.size() > 1 else "", texts[19] if texts.size() > 19 else ""])
	play.sleep_buttons[play.sleep_buttons.size() - 1].pressed.emit()
	_check(play.overlay == "" and not sim.phil.sleeping and sim.now == t0, "[취소] → 창 닫힘 · 잠들지 않음 · 시계 그대로")
	# 1시간 30분 → 21:30 — 누르자마자 그 시각 · 깨어 있음 · [일어나기] 없음
	play.open_sleep_window()
	play.sleep_buttons[2].pressed.emit()
	var woke: bool = not sim.phil.sleeping and sim.now == T.call(21, 30)
	_check(woke and play.overlay == "" and not _btn_texts(play).contains("일어나기"),
		"「1시간 30분 → 21:30」 → 누르자마자 %s · 깨어남 (SL4 한 번에) · [일어나기] 버튼 없음" % Sim.clock(sim.now))
	# 마감 칸 → 그대로 하루 끝 (slept)
	play.open_sleep_window()
	play.sleep_buttons[play.sleep_buttons.size() - 2].pressed.emit()
	_check(play.overlay == "day_end" and str(play.last_end.get("reason", "")) == "slept", "「06:00 = 그대로 마감」 → 바로 하루 끝 (%s)" % str(play.last_end.get("reason", "")))
	_close(play)
	# 집중 모드 sleep:600 (단계 4 잠 1처럼) — 한 칸 "10시간 → 18:28"
	play = _open(false)
	sim = play.sim
	sim.rail.use_rows([_row("t", 1, "s", {"start_x": "true", "goal_x": "time >= 1080 && !phil.sleeping", "places": "lodg_rm1", "sleep": "window", "only": "sleep:600"})])
	sim.step()
	sim.now = T.call(8, 28)
	play.refresh()
	var focus_btn: bool = not play.focus_buttons.is_empty() and play.focus_buttons[0].text.contains("잠자기")
	play.focus_buttons[0].pressed.emit()
	var one: String = play.sleep_buttons[0].text if play.sleep_buttons.size() == 2 else "%d칸" % play.sleep_buttons.size()
	play.sleep_buttons[0].pressed.emit()
	_check(focus_btn and one == "10시간 → 18:28" and sim.now == T.call(18, 28) and not sim.phil.sleeping,
		"FO6 집중 모드 잠 — 창에 한 칸 「%s」 → 누르자마자 %s" % [one, Sim.clock(sim.now)])
	_close(play)
	# 레일 auto (단계 1~3 마지막 잠) — 한 칸 "06:00 = 그대로 마감"
	play = _open(false)
	sim = play.sim
	sim.rail.use_rows([_row("t", 1, "s", {"start_x": "true", "goal_x": "phil.sleeping", "sleep": "auto"})])
	sim.step()
	play.refresh()
	play.open_sleep_window()
	var auto_one: String = play.sleep_buttons[0].text if play.sleep_buttons.size() == 2 else "%d칸" % play.sleep_buttons.size()
	_check(auto_one == "06:00 = 그대로 마감", "RL6 auto 잠 — 창에 한 칸 「%s」" % auto_one)
	_close(play)


# ── 6. 단계 4 잠 튜토리얼을 화면으로 (잠 1 = 10시간 한 칸 → 깬 직후 잠 2 = 마감 한 칸 → slept) ──

func _stage4_sleep() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 4
	play._start_day()
	play.refresh()
	var windows: PackedStringArray = []
	var guard: int = 0
	while play.overlay != "day_end" and guard < 20000:
		guard += 1
		if play.overlay == "sleep":
			var labels: PackedStringArray = []
			for b: Button in play.sleep_buttons:
				labels.append(b.text)
			windows.append("%s [%s]" % [Sim.clock(play.sim.now), " / ".join(labels.slice(0, labels.size() - 1))])
			play.sleep_buttons[play.sleep_buttons.size() - 2].pressed.emit()
			if windows.size() == 1:
				windows.append("깬 뒤 %s %s · 잠 칸 %d" % [Sim.clock(play.sim.now), play.sim.rail.where(), play.sim.phil_sleep_choices().size()])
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
	var ok: bool = windows.size() == 3 and windows[0].ends_with("[10시간 → %s]" % windows[0].substr(0, 5).replace(windows[0].substr(0, 2), "%02d" % ((int(windows[0].substr(0, 2)) + 10) % 24)))
	_check(ok and windows[1].contains("sleep1 · 잠 칸 0") and windows[2].ends_with("[06:00 = 그대로 마감]")
		and str(play.last_end.get("reason", "")) == "slept" and int(play.game.mem.get("rail_stage", 0)) == 5,
		"단계 4 잠 튜토리얼 화면 — %s → %s" % [" · ".join(windows), str(play.last_end.get("reason", "?"))])
	_close(play)


# ── 7. 아이템 화면 (G6b-2) — 놓인 것 [줍기] · 소지품 창 [I] · 보관함 창 ──

func _thing_button(play: PlayText, part: String) -> Button:
	for c: Node in play._things.get_children():
		if c is Button and (c as Button).text.contains(part):
			return c
	return null


func _items_screen() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 7  # 자유 단계 — 레일이 필을 데려가지 않게
	play._start_day()
	play.refresh()
	var s: Sim = play.sim
	var pick: Button = _thing_button(play, "줍기 — 연필")
	pick.pressed.emit()
	_check(pick != null and s.items.count("phil", "pencil") == 1 and _thing_button(play, "줍기 — 연필") == null and _thing_button(play, "금고 열기") != null,
		"놓인 것 [줍기 — 연필] → 소지품 · 버튼 사라짐 · 🔒 낡은 금고 열기 버튼")
	s.items.add("phil", "glasses")
	s.items.add("phil", "coffee")
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	play.set_speed(1)  # ×1에서 창이 시간을 멈추는지 (시험은 프레임을 돌리지 않으므로 그대로 멈춰 있음)
	var ran: bool = not play.paused()
	play._unhandled_key_input(key)
	var opened: bool = ran and play.item_open == "bag" and play.paused() and play.item_buttons.has("equip:glasses") and play.item_buttons.has("use:coffee") and not play.item_buttons.has("use:pencil")
	(play.item_buttons["equip:glasses"] as Button).pressed.emit()
	var worn: bool = s.items.is_worn("phil", "glasses") and play.item_open == "bag" and play.item_buttons.has("unequip:glasses")
	(play.item_buttons["drop:pencil"] as Button).pressed.emit()
	var dropped: bool = s.items.on_ground("lodg_rm1").has("pencil") and play.item_open == "bag"
	(play.item_buttons["use:coffee"] as Button).pressed.emit()
	play.set_speed(0)
	_check(opened and worn and dropped and play.item_open == "" and s.phil.action == "act" and s.items.count("phil", "coffee") == 0,
		"[I] 소지품 창(시간 멈춤) — 장착 · 버리기(창 그대로) · 사용 → 창이 닫히고 행동 중 (PI3)")
	while s.phil.action == "act":
		play.advance()
	# 보관함 — 잠김: 열쇠 없음·손재주 부족 → 열쇠를 얻어 열기 → 꺼내기 2 · 넣기 1 → 확정
	s.phil.place = "hospital"
	s.phil.take_snapshot()
	play.refresh()
	var box_btn: Button = _thing_button(play, "약장 열기")
	box_btn.pressed.emit()
	var locked_ui: bool = play.item_open == "box_hospital_cabinet" and (play.item_buttons["unlock:key"] as Button).disabled and (play.item_buttons["unlock:pick"] as Button).disabled
	play.close_items()
	s.items.add("phil", "key_hospital")
	play.open_box("box_hospital_cabinet")
	(play.item_buttons["unlock:key"] as Button).pressed.emit()
	var open_now: bool = play.item_open == "box_hospital_cabinet" and play.item_buttons.has("take:medicine")
	(play.item_buttons["take:medicine"] as Button).pressed.emit()
	(play.item_buttons["take:medicine"] as Button).pressed.emit()
	(play.item_buttons["put:key_hospital"] as Button).pressed.emit()
	var ready: bool = not (play.item_buttons["confirm"] as Button).disabled
	(play.item_buttons["confirm"] as Button).pressed.emit()
	_check(box_btn != null and locked_ui and open_now and ready and play.item_open == "" and s.items.count("phil", "medicine") == 2
		and s.items.count("box_hospital_cabinet", "key_hospital") == 1 and s.phil.action == "act",
		"보관함 창 — 🔒 잠김(열쇠 없음·손재주 부족 회색) → 열쇠로 열기 → 꺼내기 2·넣기 1 → 확정 (box_minutes)")
	_check(PlayText.money_text(20) == "20,000원" and PlayText.money_text(0) == "0원", "MO2 돈 표시 20 → 20,000원")
	_close(play)


func _people_button(play: PlayText, part: String) -> Button:
	for c: Node in play._people.get_children():
		if c is Button and (c as Button).text.contains(part):
			return c
	return null


## 필과 그 사람을 그 장소·시각에 (시험용 — 분 시작 기록도 맞춤)
func _put(play: PlayText, place: String, who: String, minute: int) -> void:
	var s: Sim = play.sim
	s.now = minute
	s.phil.place = place
	var a: ActorState = s.actor(who)
	a.place = place
	a.moving = false
	a.road = ""
	a.shown = true
	for b: ActorState in s.actors:
		b.take_snapshot()
	s.phil.take_snapshot()
	s.world.begin_minute()
	play.refresh()


## G6c-2 교환 화면 — 거래(상점 사기·선물) · 훔치기(게이지·들킴 경고) · 협상 → 대화 → 거래 창이 다시 열림
func _trade_screen() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	var s: Sim = play.sim
	_put(play, "general_store", "olive", 10 * 60)
	var tb: Button = _people_button(play, "거래")
	var sb: Button = _people_button(play, "훔치기")
	tb.pressed.emit()
	var opened: bool = play.item_open == "trade:olive" and play.paused() and play.item_buttons.has("shop:suit") and play.item_buttons.has("shop:chisel")
	(play.item_buttons["shop:suit"] as Button).pressed.emit()
	var too_much: bool = (play.item_buttons["confirm"] as Button).disabled
	play.xc_moves.clear()
	(play.item_buttons["shop:chisel"] as Button).pressed.emit()
	(play.item_buttons["confirm"] as Button).pressed.emit()
	_check(tb != null and sb != null and opened and too_much and play.item_open == "" and s.items.count("phil", "chisel") == 1 and s.trade.money("phil") == 5,
		"사람 [💰 거래] → 교환 화면(시간 멈춤) · [상점] 정장은 돈이 모자라 확정 꺼짐 · 조각칼 사기 → 돈 5 (XC·TD4)")
	while s.phil.action == "act":
		play.advance()
	_put(play, "general_store", "olive", s.now)
	s.items.add("phil", "whiskey")
	play.open_trade("olive")
	(play.item_buttons["sell:whiskey"] as Button).pressed.emit()
	(play.item_buttons["gift:whiskey"] as Button).pressed.emit()
	var gift_mode: bool = str(play.xc_moves[0]["dir"]) == "gift"
	(play.item_buttons["confirm"] as Button).pressed.emit()
	_check(gift_mode and s.eval.test('gifted("whiskey", "olive")', "phil") and s.items.count("olive", "whiskey") == 1,
		"이동 목록 [🎁 선물로] → 돈 없이 넘김 · gifted (PI5)")
	while s.phil.action == "act":
		play.advance()
	_put(play, "general_store", "olive", s.now)
	play.open_steal("olive")
	(play.item_buttons["steal:key_general_store"] as Button).pressed.emit()
	var warn: bool = bool(play.xc_preview.get("caught", false)) and (play.item_buttons["confirm"] as Button).text.contains("들킴")
	(play.item_buttons["confirm"] as Button).pressed.emit()
	var shouted: bool = Array(play.said).any(func(t: String) -> bool: return t.begins_with("❗ 올리브"))
	_check(warn and play.item_open == "" and s.items.count("phil", "key_general_store") == 1 and shouted,
		"[🕶 훔치기] 게이지 경계 20+15 > 능력 30 → 빨간 [확정 — 들킴] · 확정 → 열쇠는 옮겨지고 올리브 bark (ST7·ST8)")
	while s.phil.action == "act":
		play.advance()
	_put(play, "hospital", "fred", 19 * 60)
	play.open_trade("fred")
	var neg: Button = play.item_buttons.get("negotiate:shop_hospital")
	if neg != null:
		neg.pressed.emit()
	var talking: bool = play.overlay == "talk"
	var guard: int = 0
	while play.overlay != "" and guard < 60:
		guard += 1
		_press_panel(play)
	_check(neg != null and talking and play.item_open == "trade:fred" and not s.trade.negotiated.is_empty(),
		"영업 외 [💬 협상하기] → 대화 → 끝나면 거래 창이 다시 열림 (SH9·SH10 · 결과 %s)" % str(s.trade.negotiated.get("ok", "?")))
	_close(play)


## G6d-2 전투 창 — 사람 [👊 주먹] → 프랭크 맞섬 → 전투 창(시간 멈춤 · 버튼 넷 · 체력 바) → 버튼 한 번 = 한 합 → 필 기절
func _combat_screen() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	var s: Sim = play.sim
	_put(play, "church", "frank", 10 * 60)
	var pb: Button = null
	for c: Node in play._people.get_children():
		if c is Button and str(c.get_meta("strike", "")) == "punch" and str(c.get_meta("target", "")) == "frank":
			pb = c
	if pb == null:
		_check(false, "[👊 주먹] 버튼 없음 — %s" % _btn_texts(play))
		_close(play)
		return
	pb.pressed.emit()
	play.advance()
	play.refresh()
	var heads: String = ""
	for c: Node in play._acts.get_children():
		if c is Label:
			heads += (c as Label).text
	play.set_speed(1)  # ⏸이 아니어도 전투 창이 시간을 멈춤
	var waiting: bool = play.paused() and play.combat_buttons.size() == 4 and heads.contains("█")
	play.set_speed(0)
	var t0: int = s.now
	var r0: int = s.combat.round_in_min
	(play.combat_buttons["guard"] as Button).pressed.emit()
	var one: bool = s.combat.round_in_min == r0 + 1 and s.now == t0
	var guard: int = 0
	while s.combat.active() and guard < 80:
		guard += 1
		(play.combat_buttons["guard"] as Button).pressed.emit()
	var knocked: bool = Array(play.said).any(func(t: String) -> bool: return t.contains("필 기절"))
	_check(waiting and one and s.combat.foe == "" and s.combat.health("phil") == Data.cfg_int("ko_wake_health") and knocked,
		"[👊 주먹] → 프랭크 맞섬 → 전투 창(시간 멈춤 · [공격]·[방어]·[피하기]·[가만히] · 체력 바) · 버튼 한 번 = 한 합 · %d합 뒤 필 기절 (CB3·CB6)" % (guard + 1))
	_close(play)


## G6d-2 스스로 죽음 — 약 3개 → 행동 줄 끝 [⚠ …] → 확인 창(시간 멈춤) → 그 자리에서 하루 끝 (SD2·LE3)
func _end_screen() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	var s: Sim = play.sim
	play.refresh()
	var none: bool = _act_button(play, "⚠") == null
	s.items.add("phil", "medicine", 3)
	play.refresh()
	var eb: Button = _act_button(play, "⚠")
	if eb != null:
		eb.pressed.emit()
	var asking: bool = play.item_open == "end:overdose" and play.paused()
	var t: int = s.now
	if play.item_buttons.has("confirm"):
		(play.item_buttons["confirm"] as Button).pressed.emit()
	var said: bool = Array(play.said).any(func(x: String) -> bool: return x.contains("약을 한꺼번에 삼켰다"))
	_check(none and eb != null and asking and play.day_over and play.overlay == "day_end" and str(play.last_end.get("reason", "")) == "suicide"
		and int(play.last_end.get("time", -1)) == t and said and int(play.game.ends.get("suicide", 0)) == 1,
		"약 3개가 있을 때만 [⚠ 약을 한꺼번에 삼키기] → 확인 창 → 화면이 끊기고 그 자리에서 하루 끝 (suicide · %s)" % Sim.clock(t))
	_close(play)


func _act_button(play: PlayText, part: String) -> Button:
	for c: Node in play._acts.get_children():
		if c is Button and (c as Button).text.contains(part):
			return c
	return null


## 화면으로 그 시각까지 (창이 뜨면 첫 버튼으로 닫음)
func _run_to(play: PlayText, minute: int) -> void:
	var guard: int = 0
	while play.sim.now < minute and guard < 3000 and not play.day_over:
		guard += 1
		if play.overlay != "":
			if not _press_panel(play):
				play.panel.close()
		else:
			play.advance()


## G6e-2 엿듣기 — 수송차 11:30 · 소곤소곤 말풍선 · [👂 엿듣기 🔴프랭크] · 은신 50 → 🟢 · 그래픽 노블 창 → 끝까지 → frank_crush · 노드 끝까지 한 번에
func _overhear_screen() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	var s: Sim = play.sim
	_run_to(play, 11 * 60 + 29)
	s.phil.place = s.actor("bruce").place
	s.phil.take_snapshot()
	_run_to(play, 11 * 60 + 32)
	play.refresh()
	var whisper: bool = Array(play.said).any(func(t: String) -> bool: return t.begins_with("🗨") and t.contains("소곤소곤"))
	var ob: Button = _people_button(play, "👂")
	var red: bool = ob != null and ob.text.contains("🔴프랭크") and ob.text.contains("🟢브루스")
	s.world.stats["phil"]["stealth"] = 50
	play.refresh()
	ob = _people_button(play, "👂")
	var green: bool = ob != null and not ob.text.contains("🔴")
	if ob != null:
		ob.pressed.emit()
	var opened: bool = play.overlay == "overhear" and play.paused()
	var guard: int = 0
	while play.overlay == "overhear" and guard < 30:
		guard += 1
		var next: Button = null
		var close: Button = null
		for b: Button in play.panel.buttons():
			if b.text.contains("다음"):
				next = b
			elif b.text == "닫기":
				close = b
		if next != null:
			next.pressed.emit()
		elif close != null:
			close.pressed.emit()
		else:
			break
	_check(whisper and red and green and opened and play.overlay == "" and bool(s.world.mem.get("frank_crush", false)) and s.now == s.phil.busy_until and s.now >= 11 * 60 + 39,
		"🗨 소곤소곤 말풍선 · [👂 엿듣기 🟢브루스 🔴프랭크] → 은신 50이면 🟢 · 그래픽 노블 창(시간 멈춤) → 끝까지 → frank_crush · 노드 끝 %s까지 한 번에 (7.2·OH5)" % Sim.clock(s.now))
	_close(play)


func _box_text(play: PlayText) -> String:
	var out: String = ""
	for c: Node in play._it_box.get_children():
		if c is Label:
			out += (c as Label).text + "\n"
	return out


## G6e-3 일지 창 [📔 J] (탭 "N번째 아침" · 오늘 맨 앞) · 스탯 창 [📊 K] (값 / 상한 · 오늘 +n/3)
func _journal_screen() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 7
	play.game.loop = 2
	play.game.journal.append({"loop": 1, "time": 9 * 60, "place": "restaurant", "who": "lucy", "text": "지난 루프에 적은 줄"})
	play._start_day()
	var s: Sim = play.sim
	s.journal_add(6 * 60, "phil", "오늘 적은 줄", "t1")
	play.open_journal()
	var today: String = _box_text(play)
	var tabs: bool = play.item_buttons.has("tab:-1") and play.item_buttons.has("tab:1") and (play.item_buttons["tab:-1"] as Button).text.contains("2번째 아침")
	(play.item_buttons["tab:1"] as Button).pressed.emit()
	var past: String = _box_text(play)
	_check(play.paused() and tabs and today.contains("오늘 적은 줄") and past.contains("지난 루프에 적은 줄") and past.contains("09:00"),
		"[📔 일지] 창(시간 멈춤) · 탭 「2번째 아침 (오늘)」·「1번째 아침」 · 시간 순 \"HH:MM 장소 — 문장\" (JN7·WK12)")
	play.close_items()
	s.trade.grow("speech", 2, "시험")
	play.open_stats()
	var st: String = _box_text(play)
	_check(play.item_open == "stats" and st.contains("화술 %d / %d (오늘 +2/%d)" % [s.stat("phil", "speech"), s.trade.cap("speech"), Data.cfg_int("grow_cap_per_loop")]) and not st.contains("호감도"),
		"[📊 스탯] 창 — 필 스탯만 그룹별 · 값 / 상한 · 오늘 +2/3 (GR4) · 관계는 안 보임")
	play.close_items()
	_close(play)


## G6f-1 끝 방식별 연출 (WK2) — 깨어 있음 = 갑자기 끊김 · 상황 행동 중 = passed_out 흐려짐 · 죽음 = 소리만
func _end_fx_reasons() -> void:
	var got: PackedStringArray = []
	for kind: String in ["stayed_up", "passed_out", "died"]:
		var play: PlayText = _open(false)
		play.set_speed(0)
		play.game.mem["rail_stage"] = 7
		play._start_day()
		var s: Sim = play.sim
		match kind:
			"passed_out":
				s.phil_execute("punched")
			"died":
				s.phil_execute("fall_death")
		play._end_day()
		var clock: bool = false
		play._end_fx_step(5.0)
		var cl: Label = play._day_box.get_node_or_null("EndClock")
		clock = play.end_fx_stage == 1 and cl != null and cl.text.contains("05:59")
		got.append("%s:%s:%s" % [str(play.last_end["reason"]), play.end_caption.left(12), clock])
		play._end_fx_step(5.0)
		var summary: bool = play.end_fx_stage == -1 and play._day_box.get_children().any(func(c: Node) -> bool: return c is Button and (c as Button).text.contains("다음 날"))
		got.append("요약:%s" % summary)
		_close(play)
	var j: String = " · ".join(got)
	_check(j.contains("stayed_up:— 툭. 화면이 갑자기:true") and j.contains("passed_out:눈앞이 흐려지며 어두워:true") and j.contains("died:— 화면이 끊기고, 소:true") and not j.contains("요약:false"),
		"WK2 끝 연출 — 깨어 있음 갑자기 끊김 · 상황 행동 중이면 passed_out 흐려짐 · 죽음 소리만 → 시계 05:59→06:00 → 요약 (%s)" % j)


## G6f-1 엔딩 (ED5·ED6) — good_end 조건 → 끝 연출 → end_radio → end_good 컷신 → 크레디트 → [이어서 놀기] 다음 루프
func _ending_flow() -> void:
	var play: PlayText = _open(false)
	play.set_speed(0)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	var s: Sim = play.sim
	s.world.vars["helped_today"] = 99
	s.world.mem["barney_accepted"] = true
	s.phil.sleeping = true
	s.world.begin_minute()
	play._end_day()
	var ending: String = str(play.last_end.get("ending", ""))
	play.finish_end_fx()
	var cuts: PackedStringArray = []
	var guard: int = 0
	while play.overlay == "cut" and guard < 200:
		guard += 1
		if s.cut != null and (cuts.is_empty() or cuts[cuts.size() - 1] != s.cut.id):
			cuts.append(s.cut.id)
		if not _press_panel(play):
			break
	var go: Button = play._day_box.get_node_or_null("Continue")
	var credits: bool = go != null and play._day_box.get_node_or_null("Restart") != null and play.game.endings_seen.has("good_end")
	if go != null:
		go.pressed.emit()
	_check(ending == "good_end" and Array(cuts) == ["end_radio", "end_good"] and credits and play.game.loop == 2 and not play.day_over,
		"ED5·ED6 엔딩 %s → end_radio → 엔딩 컷신 → 크레디트([이어서 놀기]·[처음부터]) → 다음 루프 06:00 (컷신 %s)" % [ending, str(cuts)])
	_close(play)


func _key(kc: Key) -> InputEventKey:
	var k: InputEventKey = InputEventKey.new()
	k.physical_keycode = kc
	k.pressed = true
	return k


func _menu_button(box: Control, text: String) -> Button:
	var bar: Node = box.get_node_or_null("MenuBar")
	if bar == null:
		return null
	for c: Node in bar.get_children():
		if c is Button and (c as Button).text.begins_with(text):
			return c
	return null


## G6f-2 일시정지 메뉴 — [Esc] 열고 닫기 · 탭 줄로 오가기 · I·B·J·K는 그 탭 · 떠 있는 동안 시간 멈춤 · 보관함 창도 [Esc]로 닫힘
func _pause_menu() -> void:
	var play: PlayText = _open(false)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	play.set_speed(1)
	var got: PackedStringArray = []
	play._unhandled_key_input(_key(KEY_ESCAPE))
	got.append("Esc:%s:%s:%s" % [play.menu_tab(), play.paused(), play._it_box.get_node_or_null("MenuBar") != null])
	_menu_button(play._it_box, "📊 스탯").pressed.emit()
	got.append("탭:%s" % play.menu_tab())
	_menu_button(play._it_box, "📖 책갈피").pressed.emit()
	got.append("책갈피:%s:%s:%s" % [play.menu_tab(), play.item_open, play._bm_box.get_node_or_null("MenuBar") != null])
	play._unhandled_key_input(_key(KEY_J))
	got.append("J:%s:%s" % [play.menu_tab(), play.bookmark_open])
	play._unhandled_key_input(_key(KEY_J))
	got.append("J닫음:%s:%s" % [play.menu_tab(), play.paused()])
	play._unhandled_key_input(_key(KEY_ESCAPE))
	got.append("다시:%s" % play.menu_tab())  # 마지막 탭(일지)
	(play.item_buttons["close"] as Button).pressed.emit()
	got.append("계속:%s" % play.menu_tab())
	play.open_box("box_lodg_rm1_safe")
	var box_open: bool = play.item_open != "" and play.menu_tab() == "" and play._it_box.get_node_or_null("MenuBar") == null
	play._unhandled_key_input(_key(KEY_K))
	var k_blocked: bool = play.menu_tab() == ""
	play._unhandled_key_input(_key(KEY_ESCAPE))
	got.append("보관함:%s:%s:%s" % [box_open, k_blocked, play.item_open == ""])
	var j: String = " · ".join(got)
	_check(j == "Esc:journal:true:true · 탭:stats · 책갈피:bookmarks::true · J:journal:false · J닫음::false · 다시:journal · 계속: · 보관함:true:true:true",
		"일시정지 메뉴 — [Esc]·탭 줄·I·B·J·K·[계속하기] · 시간 멈춤 · 보관함 창은 탭 없음·[Esc]로 닫힘 (%s)" % j)
	_close(play)


## G6f-2 설정·키 — 키 바꾸기(새 키로 동작 · 겹치면 맞바꿈) · 상단 버튼 글자 따라감 · 파일 저장·다시 읽기 · 음량 → 버스 · [기본값으로]
func _settings_keys() -> void:
	var play: PlayText = _open(false)
	play.game.mem["rail_stage"] = 7
	play._start_day()
	play.open_menu("settings")
	var sp: SettingsPanel = play._it_box.get_node_or_null("Settings")
	var got: PackedStringArray = ["패널:%s" % (sp != null)]
	sp.press_key("journal")
	sp.feed(_key(KEY_L))
	play.close_menu()
	play._unhandled_key_input(_key(KEY_J))
	got.append("J:%s" % play.menu_tab())
	play._unhandled_key_input(_key(KEY_L))
	got.append("L:%s" % play.menu_tab())
	play.close_menu()
	play.open_menu("settings")
	sp = play._it_box.get_node_or_null("Settings")
	sp.press_key("journal")
	sp.feed(_key(KEY_K))
	got.append("맞바꿈:%s:%s:%s" % [Settings.key_name("journal"), Settings.key_name("stats"), sp.note.contains("맞바꿈")])
	var top: String = ""
	for kb: Array in play._key_btns:
		top += (kb[0] as Button).text + " "
	got.append("상단:%s" % (top.contains("일지 [K]") and top.contains("스탯 [L]")))
	sp.build()
	(sp.get_children().filter(func(c: Node) -> bool: return c is HBoxContainer)[0].get_child(1) as HSlider).value = 40
	Settings.load_file()  # 파일에서 다시
	var bus: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master"))
	got.append("다시 읽기:%s:%s:%d:%s" % [Settings.key_name("journal"), Settings.key_name("stats"), int(Settings.values["master"]), absf(bus - linear_to_db(0.4)) < 0.01 and AudioServer.get_bus_index("SFX") >= 0])
	Settings.reset()
	play.close_menu()
	play._unhandled_key_input(_key(KEY_J))
	got.append("기본값:%s" % play.menu_tab())
	var j: String = " · ".join(got)
	_check(j == "패널:true · J: · L:journal · 맞바꿈:K:L:true · 상단:true · 다시 읽기:K:L:40:true · 기본값:journal",
		"설정 — 키 바꾸기 뒤 새 키로 동작 · 겹치면 맞바꿈 · 상단 글자 · 파일 저장·다시 읽기 · 음량 → 버스 · 기본값 (%s)" % j)
	_close(play)


## G6i 게임 디버그 창 — 같은 세상 · 봇 조종(입력 잠금·창 자동 넘김·레일 진행) · 디버그 세션은 저장 안 함 · 바로 이동
func _debug_window() -> void:
	var play: PlayText = _open(false)
	play.profile = 9  # 저장하는 세션처럼 (저장 폴더는 쓰지 않게 바로 끔을 확인)
	play.game.mem["rail_stage"] = 1
	play._start_day()
	play.open_debug()
	var dp: GameDebugPanel = play.debug_panel
	var same: bool = dp != null and dp.view.sim == play.sim and dp.view.row_count() == play.sim.actors.size() + 1 and dp.view.rail_text().contains("stage1")
	dp.bot_box.select(2)  # ideal
	dp.apply_bot()
	var locked: bool = play.debug_bot != null and play.debug_bot.kind == "ideal" and play.debug_mode and play.profile == -1 and not play._acts.visible and not play._people.visible and play.badge_text().contains("봇 조종")
	var saved: bool = play.save_now(true)
	var guard: int = 0
	while play.sim.now < 9 * 60 + 30 and guard < 3000 and not play.day_over:
		guard += 1
		if play.overlay in ["talk", "cut"]:
			play._process(1.0)  # 봇이 0.6초 뒤 넘김
		elif play.overlay != "":
			break
		else:
			play.advance()
		play.refresh()
	var passed: int = play.sim.rail.passed.size()
	var followed: bool = dp.view.sim == play.sim and dp.view.status_text().contains("속도")
	_check(same and locked and not saved and passed >= 6 and play.sim.now >= 9 * 60 + 30 and followed,
		"F12 디버그 창 — 같은 세상(표 %d줄) · ideal 봇 조종 → 입력 잠금·저장 안 함·대화 창 자동 넘김 · 09:30까지 레일 %d구간 넘김 (%s)" % [dp.view.row_count(), passed, play.sim.rail.where()])
	var why: String = dp.jump(4, "20:00")
	_check(why == "" and play.sim.now == 20 * 60 and int(play.game.mem.get("rail_stage", 0)) == 4 and play.sim.rail.rail_id == "stage4" and dp.view.sim == play.sim and play.overlay == "" and play.sim.phil_bot.is_valid(),
		"디버그 창 바로 이동 단계 4 · 20:00 — 새 세상을 창이 따라감 · 봇 그대로 (%s)" % play.sim.rail.where())
	dp.bot_box.select(0)
	dp.apply_bot()
	play.refresh()
	_check(play.overflow_items().is_empty() and play.badge_text().contains("디버그") and play._top.get_parent() == play and play._info_margin.get_parent() == play,
		"텍스트 모드 배치 — 상단 줄은 정보 칸과 따로 · 넘치는 항목 없음 (%s · 넘침 %s · 위치는 3D 시험에서)" % [play.badge_text(), str(play.overflow_items())])
	_check(play.debug_bot == null and not play.sim.phil_bot.is_valid() and play.debug_mode and play.profile == -1,
		"봇 끔 → 다시 직접 조작 · 디버그 세션은 끝까지 저장 안 함")
	_close(play)
