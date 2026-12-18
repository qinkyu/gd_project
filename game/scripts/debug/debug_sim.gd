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
var _log_shown: int = 0

var _clock: Label
var _status: Label
var _table: Tree
var _log: RichTextLabel
var _loop_box: SpinBox
var _stage_box: SpinBox
var _phil_box: OptionButton
var _mode_box: OptionButton  # 필: 가만히 / 따름 (G2c) / 레일 + idle 봇 / 레일 + ideal 봇 (G4a)
var _rail_line: Label
var _game: GameState
var _bot: RailBot
var _play_btn: Button
var _talk_bar: HBoxContainer  # 💬 말 걸기 버튼 (필과 같은 장소의 NPC)
var _talk_panel: VBoxContainer  # 대화 창
var _talk_log: RichTextLabel
var _talk_choices: VBoxContainer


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
	_log.clear()
	_log_shown = 0
	_acc = 0.0
	_refresh()


func _step(minutes: int) -> void:
	for i: int in minutes:
		if sim.cut != null:
			_finish_cut()
		if not sim.step() or sim.talk != null:
			break
	_refresh()


## 컷신 — 디버그 화면에서는 기록만 남기고 넘김 (텍스트 컷신 창은 G4b)
func _finish_cut() -> void:
	_log.push_color(Color(0.8, 0.7, 1.0))
	_log.add_text("%s 🎬 컷신 %s (디버그 화면은 건너뜀)\n" % [Sim.clock(sim.now), sim.cut.id])
	_log.pop()
	sim.finish_cut()


func _refresh() -> void:
	_clock.text = Sim.clock(sim.now)
	_status.text = "루프 %d · 필 %s%s · 속도 ×%d · 오류 %d · 경고 %d" % [
		sim.loop, sim.phil.place, " (이동 중)" if sim.phil.moving or sim.phil.mirror_of != "" else "", _speed, sim.errors.size() + sim.eval.errors.size(), sim.warnings.size()]
	_rail_line.visible = sim.phil_mode == "player"
	if _rail_line.visible:
		var r: Dictionary = sim.rail.cur()
		var focus: PackedStringArray = sim.rail.focus_list()
		_rail_line.text = "🛤 레일 %s%s%s · 필 %s%s%s" % [sim.rail.where(),
			"" if not r.has("deadline") else " · 마감 " + Sim.clock(int(r["deadline"])),
			"" if focus.is_empty() else " · 🎯 집중 모드 %s%s" % [",".join(focus), " (시간 정지)" if sim.rail.focus_waiting() else ""],
			sim.phil.action, "" if sim.phil.busy_until < 0 else " ~" + Sim.clock(sim.phil.busy_until),
			"" if sim.rail.hint() == "" else " · 💭 " + sim.rail.hint()]
	_fill_table()
	_append_log()
	_fill_talk_bar()
	if sim.talk != null and not _talk_panel.visible:
		_open_talk_panel()


func _fill_table() -> void:
	_table.clear()
	var root: TreeItem = _table.create_item()
	var ph: TreeItem = _table.create_item(root)
	ph.set_text(0, "phil")
	ph.set_text(1, sim.phil.place if not sim.phil.moving else "%s → %s %d%%" % [sim.phil.leg_from(), sim.phil.leg_to(), sim.phil.progress(sim.now)])
	ph.set_text(2, sim.rail.where() if sim.phil_mode == "player" else sim.phil_mode)
	ph.set_text(3, "%s%s" % [sim.phil.action, " (잠)" if sim.phil.sleeping else ""])
	ph.set_custom_color(0, Color(0.6, 1.0, 0.6))
	for a: ActorState in sim.actors:
		var item: TreeItem = _table.create_item(root)
		item.set_text(0, a.id)
		var where: String = a.place
		if a.moving:
			where = "%s → %s %d%%" % [a.leg_from(), a.leg_to(), a.progress(sim.now)]
		item.set_text(1, where)
		var node_text: String = a.node()
		if a.in_handler():
			node_text += "  ⚡%s·%d%s" % [a.handler if a.handler != "" else "goto", a.handler_prio, " ↩" if not a.rp.is_empty() else ""]
		if not a.pending.is_empty():
			node_text += "  보류 " + ",".join(a.pending)
		item.set_text(2, node_text)
		item.set_text(3, _doing(a))
		item.set_text(4, "" if a.fail == "" else "%s %s" % [a.fail, Sim.clock(a.fail_time)])
		if a.is_event:
			item.set_custom_color(0, Color(0.6, 0.8, 1.0))
		if a.fail != "":
			item.set_custom_color(4, Color(1.0, 0.6, 0.4))


func _doing(a: ActorState) -> String:
	var line: String = str(a.rows[a.pc].get("_line", "")) if a.pc >= 0 and a.pc < a.rows.size() else ""
	match a.phase:
		ActorState.Phase.FRESH:
			var next_act: String = str(a.rows[a.pc].get("action", "")) if line != "" else ""
			return "→ %s · %s줄" % [next_act, line]
		ActorState.Phase.DONE:
			return "끝 (%s)" % a.action
		ActorState.Phase.WAITING:
			return "%s까지 대기 · %s줄" % [Sim.clock(a.wait_start), line]
	if a.group_of != "":
		return "%s 따라감 (공동 구간) · %s줄" % [a.group_of, line]
	if a.join_wait != "":
		return "%s 기다림 (join) · %s줄" % [a.join_wait, line]
	if sim.groups.is_open(a.id):
		line += " · 구간 %d명" % (sim.groups.groups[a.id]["members"] as Dictionary).size()
	var left: String = ""
	if a.busy_until >= 0 and a.busy_until < sim.day_end:
		left = " · ~%s" % Sim.clock(a.busy_until)
	return "%s%s%s · %s줄" % [a.action, " (잠)" if a.sleeping else "", left, line]


func _append_log() -> void:
	while _log_shown < sim.log_lines.size():
		var line: String = sim.log_lines[_log_shown]
		_log_shown += 1
		if line.ends_with("[오류]"):
			_log.push_color(Color(1.0, 0.45, 0.45))
		elif line.ends_with("[경고]") or line.contains("실패"):
			_log.push_color(Color(1.0, 0.8, 0.4))
		else:
			_log.push_color(Color(0.85, 0.85, 0.85))
		_log.add_text(line + "\n")
		_log.pop()
	if _log.get_paragraph_count() > LOG_KEEP * 2:
		_log.remove_paragraph(0)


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

	_status = _label("")
	box.add_child(_status)
	_rail_line = _label("")
	_rail_line.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
	box.add_child(_rail_line)
	_talk_bar = HBoxContainer.new()
	box.add_child(_talk_bar)
	_talk_panel = VBoxContainer.new()
	_talk_panel.visible = false
	box.add_child(_talk_panel)
	_talk_log = RichTextLabel.new()
	_talk_log.bbcode_enabled = true
	_talk_log.scroll_following = true
	_talk_log.custom_minimum_size = Vector2(0, 150)
	_talk_panel.add_child(_talk_log)
	_talk_choices = VBoxContainer.new()
	_talk_panel.add_child(_talk_choices)

	var split: VSplitContainer = VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(split)
	_table = Tree.new()
	_table.columns = 5
	_table.column_titles_visible = true
	_table.hide_root = true
	_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i: int in 5:
		_table.set_column_title(i, ["인물", "장소", "구간 (.node)", "하는 일", "실패"][i])
	_table.set_column_expand_ratio(0, 1)
	_table.set_column_expand_ratio(1, 3)
	_table.set_column_expand_ratio(2, 2)
	_table.set_column_expand_ratio(3, 4)
	_table.set_column_expand_ratio(4, 2)
	split.add_child(_table)
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(0, 180)
	split.add_child(_log)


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
		_log.push_color(Color(0.7, 0.8, 1.0))
		_log.add_text("%s %s: %s\n" % [Sim.clock(sim.now), id, said])
		_log.pop()
	_refresh()


func _open_talk_panel() -> void:
	_talk_panel.visible = true
	_talk_log.clear()
	_talk_log.append_text("[b]▶ %s[/b] [color=gray](%s · %s)[/color]\n" % [sim.talk.id, sim.talk.me, Sim.clock(int(sim.talk_req.get("at", sim.now)))])
	_talk_advance()


func _talk_advance() -> void:
	for c: Node in _talk_choices.get_children():
		c.queue_free()
	var d: DialogueRunner = sim.talk
	while d != null:
		var s: Dictionary = d.step()
		match str(s.get("kind", "")):
			"line":
				_talk_line(s)
			"menu":
				for i: int in d.menu.size():
					var o: Dictionary = d.menu[i]
					var index: int = i
					var b: Button = _button(_talk_choices, ("🔒 " if bool(o["gray"]) else "") + "* " + str(o["text"]), func() -> void: _talk_pick(index))
					b.alignment = HORIZONTAL_ALIGNMENT_LEFT
					if bool(o["gray"]):
						b.modulate = Color(0.6, 0.6, 0.6)
				return
			"end":
				_talk_log.append_text("[color=yellow]■ %s · %d분[/color]\n" % ["끝" if str(s["result"]) == "end" else "실패 " + str(s["code"]), int(s["minutes"])])
				_button(_talk_choices, "닫기 — 대화 시간만큼 진행", func() -> void:
					sim.finish_talk()
					_talk_panel.visible = false
					_refresh())
				return


func _talk_pick(index: int) -> void:
	var s: Dictionary = sim.talk.choose(index)
	if str(s.get("kind", "")) == "gray":
		_talk_log.append_text("[color=gray]  (속마음) %s[/color]\n" % str(s["text"]))
		return
	if str(s.get("kind", "")) == "line":
		_talk_line(s)
	_talk_advance()


func _talk_line(s: Dictionary) -> void:
	var who: String = str(s["who"])
	var text: String = str(s["text"]) if str(s["text"]) != "" else "[i](%s)[/i]" % str(s["anim"])
	_talk_log.append_text("[color=%s]%s[/color]  %s\n" % ["skyblue" if who == "phil" else "white", str(Data.row("character", who).get("name", who)), text])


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
