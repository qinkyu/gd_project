extends Control
## 디버그 화면 — 시뮬레이션 시계 + NPC별 "지금 장소·구간·행동" 표 + 기록
## 구간 칸: ⚡트리거·우선순위 = 처리 구간 중 (↩ = 복귀 지점 있음 call) · 보류 = 기다리는 트리거 (md/godot.md G2 · 나중에 디버그 메뉴 RL14-5)
## 화면 구성은 코드로 만든다 (장면 파일은 이 스크립트만 붙임)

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
var _mode_box: OptionButton  # 필 대역: 가만히 / 따름 (G2c)
var _play_btn: Button


func _ready() -> void:
	_build_ui()
	_restart()
	if OS.get_cmdline_user_args().has("--autoplay"):  # 화면 확인용: 바로 ×2000 재생
		_speed = 2000
		_paused = false
		_play_btn.text = "⏸ 정지"


func _exit_tree() -> void:
	if sim != null:
		sim.close()


func _process(delta: float) -> void:
	if _paused or sim == null:
		return
	_acc += delta
	var per_min: float = Data.cfg_float("sec_per_min") / float(_speed)
	var stepped: bool = false
	while _acc >= per_min:
		_acc -= per_min
		stepped = true
		if not sim.step():
			_paused = true
			_play_btn.text = "▶ 재생"
			break
	if stepped:
		_refresh()


func _restart() -> void:
	if sim != null:
		sim.close()
	sim = Sim.new()
	var mem: Dictionary = {}
	if _stage_box.value > 0:
		mem["rail_stage"] = int(_stage_box.value)
	var place: String = _phil_box.get_item_text(_phil_box.selected) if _phil_box.selected >= 0 else "lodg_rm1"
	sim.setup(int(_loop_box.value), mem, place, "follow" if _mode_box.selected == 1 else "idle")
	_log.clear()
	_log_shown = 0
	_acc = 0.0
	_refresh()


func _step(minutes: int) -> void:
	for i: int in minutes:
		if not sim.step():
			break
	_refresh()


func _refresh() -> void:
	_clock.text = Sim.clock(sim.now)
	_status.text = "루프 %d · 필 %s%s · 속도 ×%d · 오류 %d · 경고 %d" % [
		sim.loop, sim.phil.place, " (이동 중)" if sim.phil.moving or sim.phil.mirror_of != "" else "", _speed, sim.errors.size() + sim.eval.errors.size(), sim.warnings.size()]
	_fill_table()
	_append_log()


func _fill_table() -> void:
	_table.clear()
	var root: TreeItem = _table.create_item()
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
	bar2.add_child(_mode_box)
	_button(bar2, "처음부터", func() -> void: _restart())

	_status = _label("")
	box.add_child(_status)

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
