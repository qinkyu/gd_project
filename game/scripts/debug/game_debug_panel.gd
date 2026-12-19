class_name GameDebugPanel
extends VBoxContainer
## 게임 디버그 창 (G6i) — 3D·텍스트 게임 중 [F12]로 여는 별도 OS 창의 내용 · 디버그 빌드에서만
## 지금 게임과 **같은 세상**을 봄 (DebugView) · 조작: 속도 · 봇 조종(idle·ideal·wander·chaos+시드) · 단계·시각 골라 바로 이동
## 봇·바로 이동을 쓰면 그 세션은 "디버그" — 저장하지 않음 (봇 입력은 재실행 기록에 남지 않아 이어하기 재현이 어긋남)

const BOTS: Array = [["", "끔 (내가 조작)"], ["idle", "idle — 가만히·집중 모드만"], ["ideal", "ideal — 목표를 바로"], ["wander", "wander — 레일 밖으로"], ["chaos", "chaos — 아무 입력 (시드)"]]

var play: PlayText
var view: DebugView
var bot_box: OptionButton
var seed_box: SpinBox
var stage_box: SpinBox
var time_edit: LineEdit
var _head: Label
var _where: Label  # 별도 창인지 · 아니면 이유와 방법
var _seen_sim: Sim
var _seen_key: String = ""


func _init(p: PlayText) -> void:
	play = p
	add_theme_constant_override("separation", 6)
	_head = Label.new()
	_head.add_theme_font_size_override("font_size", 18)
	add_child(_head)
	_where = Label.new()
	_where.add_theme_font_size_override("font_size", 13)
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_where)
	var row1: HBoxContainer = HBoxContainer.new()
	add_child(row1)
	row1.add_child(_label("속도"))
	for s: int in [0, 1, 4, 20, 100]:  # ×100은 디버그 창에만 (하루를 빨리 지켜봄)
		var sp: int = s
		_button(row1, "⏸" if s == 0 else "×%d" % s, func() -> void: play.set_speed(sp))
	row1.add_child(_label("   🤖 봇"))
	bot_box = OptionButton.new()
	for b: Array in BOTS:
		bot_box.add_item(str(b[1]))
	bot_box.item_selected.connect(func(_i: int) -> void: apply_bot())
	row1.add_child(bot_box)
	row1.add_child(_label("시드"))
	seed_box = SpinBox.new()
	seed_box.min_value = 0
	seed_box.max_value = 9999
	seed_box.value = 1
	seed_box.tooltip_text = "chaos 봇의 시드 — 같은 시드면 같은 하루"
	row1.add_child(seed_box)
	var row2: HBoxContainer = HBoxContainer.new()
	add_child(row2)
	row2.add_child(_label("⏩ 단계"))
	stage_box = SpinBox.new()
	stage_box.min_value = 1
	stage_box.max_value = 7
	stage_box.value = 1
	stage_box.tooltip_text = "레일 단계 (7 = 자유)"
	row2.add_child(stage_box)
	row2.add_child(_label("시각"))
	time_edit = LineEdit.new()
	time_edit.text = "09:00"
	time_edit.custom_minimum_size = Vector2(70, 0)
	time_edit.tooltip_text = "HH:MM (06:00~29:59)"
	row2.add_child(time_edit)
	_button(row2, "바로 이동", func() -> void: jump(int(stage_box.value), time_edit.text))
	_button(row2, "지금 단계로", func() -> void: stage_box.value = clampi(int(play.game.mem.get("rail_stage", 7)), 1, 7))
	view = DebugView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(view)


## 봇 칸을 지금 게임에 적용
func apply_bot() -> void:
	var kind: String = str(BOTS[bot_box.selected][0])
	play.set_debug_bot(kind, int(seed_box.value) if kind == "chaos" else -1)
	refresh(true)


func jump(stage: int, hhmm: String) -> String:
	var hm: PackedStringArray = hhmm.strip_edges().split(":")
	if hm.size() != 2 or not hm[0].is_valid_int() or not hm[1].is_valid_int():
		view.log_line("⏩ 시각 형식이 틀림 — HH:MM (%s)" % hhmm, Color(1.0, 0.6, 0.5))
		return "형식"
	var why: String = play.debug_jump(stage, int(hm[0]) * 60 + int(hm[1]))
	refresh(true)
	view.log_line("⏩ 바로 이동 — 단계 %d · %s%s · 레일 %s" % [stage, Sim.clock(play.sim.now), "" if why == "" else " (멈춤: %s)" % why, play.sim.rail.where()], Color(0.6, 0.85, 1.0))
	return why


## 게임이 refresh할 때마다 — 분·기록이 바뀌었을 때만 표를 다시 (빠른 속도에서도 가볍게)
func refresh(force: bool = false) -> void:
	var s: Sim = play.sim
	if s == null:
		return
	if s != _seen_sim:
		_seen_sim = s
		view.attach(s)  # 되감기·바로 이동·다음 날 — 새 세상
		force = true
	var key: String = "%d|%d|%d|%s" % [s.now, s.log_lines.size(), s.step_count, play.overlay]
	if not force and key == _seen_key:
		return
	var kind: String = play.debug_bot.kind if play.debug_bot != null else ""
	for i: int in BOTS.size():
		if str(BOTS[i][0]) == kind and bot_box.selected != i:
			bot_box.select(i)  # 창 밖에서 바뀐 봇(인자·시험)과 칸을 맞춤
	_seen_key = key
	var b: String = "🤖 %s" % play.debug_bot.kind if play.debug_bot != null else "🙋 내가 조작"
	_head.text = "%s  ·  루프 %d  ·  %s%s" % [Sim.clock(mini(s.now, s.day_end)), play.game.loop, b, "  ·  🛠 디버그 세션 — 저장 안 함" if play.debug_mode else ""]
	view.refresh(" · 속도 ×%d%s" % [play.speed, "" if play.overlay == "" else " · 창 " + play.overlay])
	_where.visible = play.debug_win != null and not play.debug_native
	if _where.visible:
		_where.add_theme_color_override("font_color", Color(1.0, 0.8, 0.45))
		_where.text = "📌 별도 창을 만들 수 없어 게임 창 안에 띄움 (화면 서버 %s) — 편집기에서 실행했다면 Game 탭의 임베드를 끄거나 (편집기 설정 Run → Window Placement → Game Embed Mode = Disabled), 터미널에서 실행하면 별도 창으로 뜸 · 이 창은 제목 줄을 끌어 옮기고 모서리로 크기를 바꿀 수 있음" % DisplayServer.get_name()


func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	return l


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b
