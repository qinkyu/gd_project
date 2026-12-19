extends Control
## 디버그 화면 — 시뮬레이션 시계 + NPC별 "지금 장소·구간·행동" 표 + 기록
## 구간 칸: ⚡트리거·우선순위 = 처리 구간 중 (↩ = 복귀 지점 있음 call) · 보류 = 기다리는 트리거 (md/godot.md G2 · 나중에 디버그 메뉴 RL14-5)
## 화면 구성은 코드로 만든다 (장면 파일은 이 스크립트만 붙임)
## 대화 (G3b): 필 곁의 NPC에 "💬 말 걸기" · NPC가 interrupt하면 대화 창이 뜨고 시뮬레이션이 멈춤 (PT4) · 닫으면 대화 시간만큼 필과 상대가 묶임
## -- --talk-demo : 필을 식당·따르는 필로 두고 리타가 말을 걸 때까지 진행 (화면 확인용)
## 레일 (G4a): 필 모드 "레일 + idle 봇"·"레일 + ideal 봇" = 플레이어 필(player)을 봇이 조작 · 지금 레일 구간·집중 모드·안내를 한 줄로
## -- --rail-demo : 단계 1 · idle 봇으로 09:05(기다리기 집중 모드)까지 진행 (화면 확인용) · 컷신 창은 G4b (여기서는 기록만)

const SPEEDS: PackedInt32Array = [1, 20, 200, 2000]
const LOG_KEEP: int = 300

var sim: Sim
var _speed: int = 20
var _paused: bool = true
var _acc: float = 0.0

var _clock: Label
var _view: DebugView  # 표·기록·레일 줄 (게임 디버그 창과 공용 · G6i)
var _loop_box: SpinBox
var _stage_box: SpinBox
var _jump_edit: LineEdit  # 바로 이동 시각 (RL14-5 · G6g 뒤)
var _phil_box: OptionButton
var _mode_box: OptionButton  # 필: 가만히 / 따름 (G2c) / 레일 + idle 봇 / 레일 + ideal 봇 (G4a)
var _game: GameState
var _bot: RailBot
var _play_btn: Button
var _talk_bar: HBoxContainer  # 💬 말 걸기 버튼 (필과 같은 장소의 NPC)
var _talk_panel: TalkPanel  # 대화 창 (G4b — 텍스트 플레이 화면과 공용)


func _ready() -> void:
	_build_ui()
	_restart()
	if OS.get_cmdline_user_args().has("--talk-demo"):
		_mode_box.select(1)
		for i: int in _phil_box.item_count:
			if _phil_box.get_item_text(i) == "restaurant":
				_phil_box.select(i)
		_restart()
		while sim.talk == null and sim.step():
			pass
		_refresh()
	if OS.get_cmdline_user_args().has("--rail-demo"):
		_mode_box.select(2)
		_stage_box.value = 1
		_restart()
		sim.talk_auto = true  # 데모는 대화를 첫 선택지로 넘김
		while sim.now < 9 * 60 + 5 and sim.talk == null:
			if sim.cut != null:
				_finish_cut()
			if not sim.step():
				break
		_refresh()
	var ji: int = OS.get_cmdline_user_args().find("--jump")
	if ji >= 0 and ji + 2 < OS.get_cmdline_user_args().size():  # 화면 확인용: --jump 단계 HH:MM (레일 + idle 봇)
		_mode_box.select(2)
		_stage_box.value = int(OS.get_cmdline_user_args()[ji + 1])
		jump(OS.get_cmdline_user_args()[ji + 2])
	if OS.get_cmdline_user_args().has("--autoplay"):  # 화면 확인용: 바로 ×2000 재생
		_speed = 2000
		_paused = false
		_play_btn.text = "⏸ 정지"


func _exit_tree() -> void:
	if sim != null:
		sim.close()


func _process(delta: float) -> void:
	if _paused or sim == null or sim.talk != null:
		return
	_acc += delta
	var per_min: float = Data.cfg_float("sec_per_min") / float(_speed)
	var stepped: bool = false
	while _acc >= per_min:
		_acc -= per_min
		stepped = true
		if sim.cut != null:
			_finish_cut()
		if not sim.step():
			_paused = true
			_play_btn.text = "▶ 재생"
			break
		if sim.talk != null:
			break  # 대화 창 — 닫을 때까지 멈춤
	if stepped:
		_refresh()


func _restart() -> void:
	if sim != null:
		sim.close()
	var mem: Dictionary = {}
	if _stage_box.value > 0:
		mem["rail_stage"] = int(_stage_box.value)
	if _mode_box.selected >= 2:
		_game = GameState.new()  # 레일 + 봇 — 필 위치는 06:00 숙소1 고정 (LE2)
		_game.loop = int(_loop_box.value)
		for k: Variant in mem:
			_game.mem[str(k)] = mem[k]
		sim = _game.start_day("player")
		_bot = RailBot.new("idle" if _mode_box.selected == 2 else "ideal")
		sim.phil_bot = _bot.act
	else:
		sim = Sim.new()
		var place: String = _phil_box.get_item_text(_phil_box.selected) if _phil_box.selected >= 0 else "lodg_rm1"
		sim.setup(int(_loop_box.value), mem, place, "follow" if _mode_box.selected == 1 else "idle")
	sim.talk_auto = OS.get_cmdline_user_args().has("--autoplay")  # 화면에서는 대화를 직접 고름
	_talk_panel.visible = false
	_view.attach(sim)
	_acc = 0.0
	_refresh()


## 단계·시각 골라 바로 이동 (RL14-5) — 처음부터(고른 루프·단계·모드) → 그 시각까지 실제로 돌림 · 결과를 기록에
func jump(hhmm: String) -> String:
	var hm: PackedStringArray = hhmm.strip_edges().split(":")
	if hm.size() != 2 or not hm[0].is_valid_int() or not hm[1].is_valid_int():
		_log_line("⏩ 시각 형식이 틀림 — HH:MM (%s)" % hhmm, Color(1.0, 0.6, 0.5))
		return "형식"
	var until: int = clampi(int(hm[0]) * 60 + int(hm[1]), sim.day_start, sim.day_end)
	_restart()
	if _bot != null and _mode_box.selected >= 2:
		sim.talk_choose = _bot.choose
	var why: String = RailBot.fast_forward(sim, until)
	_log_line("⏩ 바로 이동 — 단계 %s · %s%s · 레일 %s" % [str(sim.world.mem.get("rail_stage", "-")), Sim.clock(sim.now), "" if why == "" else " (멈춤: %s)" % why, sim.rail.where()], Color(0.6, 0.85, 1.0))
	_refresh()
	return why


func _log_line(text: String, color: Color) -> void:
	_view.log_line(text, color)


func _step(minutes: int) -> void:
	for i: int in minutes:
		if sim.cut != null:
			_finish_cut()
		if not sim.step() or sim.talk != null:
			break
	_refresh()


## 컷신 — 디버그 화면에서는 기록만 남기고 넘김 (텍스트 컷신 창은 G4b)
func _finish_cut() -> void:
	_view.log_line("%s 🎬 컷신 %s (디버그 화면은 건너뜀)" % [Sim.clock(sim.now), sim.cut.id], Color(0.8, 0.7, 1.0))
	sim.finish_cut()


func _refresh() -> void:
	_clock.text = Sim.clock(sim.now)
	_view.refresh(" · 속도 ×%d" % _speed)
	_fill_talk_bar()
	if sim.talk != null and not _talk_panel.visible:
		_open_talk_panel()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.11, 0.12, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_top = 8
	box.offset_right = -12
	box.offset_bottom = -8
	add_child(box)

	var bar: HBoxContainer = HBoxContainer.new()
	box.add_child(bar)
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 30)
	_clock.custom_minimum_size = Vector2(110, 0)
	bar.add_child(_clock)
	_play_btn = _button(bar, "▶ 재생", func() -> void:
		_paused = not _paused
		_play_btn.text = "▶ 재생" if _paused else "⏸ 정지")
	for s: int in SPEEDS:
		var speed: int = s
		_button(bar, "×%d" % s, func() -> void:
			_speed = speed
			_refresh())
	_button(bar, "+1분", func() -> void: _step(1))
	_button(bar, "+10분", func() -> void: _step(10))
	_button(bar, "+1시간", func() -> void: _step(60))
	var bar2: HBoxContainer = HBoxContainer.new()  # 둘째 줄 — 하루 설정
	box.add_child(bar2)
	bar2.add_child(_label("루프"))
	_loop_box = _spin(bar2, 1, 99, 1)
	bar2.add_child(_label("레일 단계 (0 = 기본값)"))
	_stage_box = _spin(bar2, 0, 9, 0)
	bar2.add_child(_label("필 위치"))
	_phil_box = OptionButton.new()
	for r: Dictionary in Data.sheet("place"):
		_phil_box.add_item(str(r["id"]))
		if str(r["id"]) == "lodg_rm1":
			_phil_box.select(_phil_box.item_count - 1)
	bar2.add_child(_phil_box)
	_mode_box = OptionButton.new()
	_mode_box.add_item("가만히 있는 필")
	_mode_box.add_item("따르는 필")
	_mode_box.add_item("레일 + idle 봇")
	_mode_box.add_item("레일 + ideal 봇")
	bar2.add_child(_mode_box)
	_button(bar2, "처음부터", func() -> void: _restart())
	bar2.add_child(_label("  시각"))
	_jump_edit = LineEdit.new()
	_jump_edit.text = "09:00"
	_jump_edit.custom_minimum_size = Vector2(70, 0)
	_jump_edit.tooltip_text = "HH:MM (06:00~29:59) — 고른 단계로 06:00부터 실제 규칙대로 그 시각까지 돌림"
	bar2.add_child(_jump_edit)
	_button(bar2, "⏩ 바로 이동", func() -> void: jump(_jump_edit.text))

	_talk_bar = HBoxContainer.new()
	box.add_child(_talk_bar)
	_talk_panel = TalkPanel.new()
	_talk_panel.visible = false
	_talk_panel.size_flags_vertical = Control.SIZE_FILL
	_talk_panel.closed.connect(func() -> void:
		_talk_panel.visible = false
		_refresh())
	box.add_child(_talk_panel)

	_view = DebugView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_view)


# ── 대화 (G3b) ──

func _fill_talk_bar() -> void:
	for c: Node in _talk_bar.get_children():
		c.queue_free()
	var near: Array[ActorState] = []
	for a: ActorState in sim.actors:
		if not a.is_event and sim.near(a.id, "phil", "phil"):
			near.append(a)
	_talk_bar.add_child(_label("필 곁 (%s):" % sim.phil.place if near.size() > 0 else "필 곁에 아무도 없음 (%s)" % sim.phil.place))
	for a: ActorState in near:
		var id: String = a.id
		var b: Button = _button(_talk_bar, "💬 %s%s" % [str(Data.row("character", id).get("name", id)), " (대화 중)" if a.talk_until > sim.now else ""], func() -> void: _on_player_talk(id))
		b.disabled = sim.talk != null or a.talk_until > sim.now


func _on_player_talk(id: String) -> void:
	var said: String = sim.player_talk(id)
	if said != "":
		_view.log_line("%s %s: %s" % [Sim.clock(sim.now), id, said], Color(0.7, 0.8, 1.0))
	_refresh()


func _open_talk_panel() -> void:
	_talk_panel.visible = true
	_talk_panel.open(sim)


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	return l


func _spin(parent: Control, lo: int, hi: int, value: int) -> SpinBox:
	var s: SpinBox = SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.value = value
	parent.add_child(s)
	return s
