class_name DebugView
extends VBoxContainer
## 디버그 보기 (G6i) — 상태 줄 · 레일 줄(gate·막힘) · NPC 표 · 기록 — 디버그 화면(debug_sim)과 게임 디버그 창(F12)이 같이 씀
## 보는 세상은 attach(sim)으로 붙임 · refresh()는 부르는 쪽이 (분이 바뀔 때·버튼 뒤)
## 구간 칸: ⚡트리거·우선순위 = 처리 구간 중 (↩ = 복귀 지점 있음 call) · 보류 = 기다리는 트리거

const LOG_KEEP: int = 300

var sim: Sim
var _status: Label
var _rail_line: Label
var _table: Tree
var _log: RichTextLabel
var _log_shown: int = 0


func _init() -> void:
	add_theme_constant_override("separation", 4)
	_status = Label.new()
	add_child(_status)
	_rail_line = Label.new()
	_rail_line.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
	add_child(_rail_line)
	var split: VSplitContainer = VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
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
	_log.custom_minimum_size = Vector2(0, 160)
	split.add_child(_log)


## 볼 세상을 붙임 — 기록을 비우고 처음부터 (되감기·바로 이동으로 세상이 바뀌면 다시 부름)
func attach(s: Sim) -> void:
	sim = s
	_log.clear()
	_log_shown = 0
	if sim != null:
		_log_shown = maxi(0, sim.log_lines.size() - LOG_KEEP)
		refresh()


func status_text() -> String:
	return _status.text


func rail_text() -> String:
	return _rail_line.text


func row_count() -> int:
	var root: TreeItem = _table.get_root()
	return 0 if root == null else root.get_child_count()


func refresh(extra: String = "") -> void:
	if sim == null:
		return
	_status.text = "루프 %d · 필 %s%s · 오류 %d · 경고 %d%s" % [
		sim.loop, sim.phil.place, " (이동 중)" if sim.phil.moving or sim.phil.mirror_of != "" else "", sim.errors.size() + sim.eval.errors.size(), sim.warnings.size(), extra]
	_rail_line.visible = sim.phil_mode == "player"
	if _rail_line.visible:
		var r: Dictionary = sim.rail.cur()
		var focus: PackedStringArray = sim.rail.focus_list()
		_rail_line.text = "🛤 레일 %s%s%s · 필 %s%s%s" % [sim.rail.where(),
			"" if not r.has("deadline") else " · 마감 " + Sim.clock(int(r["deadline"])),
			"" if focus.is_empty() else " · 🎯 집중 모드 %s%s" % [",".join(focus), " (시간 정지)" if sim.rail.focus_waiting() else ""],
			sim.phil.action, "" if sim.phil.busy_until < 0 else " ~" + Sim.clock(sim.phil.busy_until),
			"" if sim.rail.hint() == "" else " · 💭 " + sim.rail.hint()]
		var gate: String = sim.rail.gate_now()
		var left: int = sim.rail.stuck_in()
		if gate != "" or left >= 0 or not sim.rail.stuck.is_empty():
			_rail_line.text += "\n    gate %s%s%s" % [gate if gate != "" else "-", "" if left < 0 else " · 막힘까지 %d분" % left,
				"" if sim.rail.stuck.is_empty() else " · ⚠ 막힘 %d건 (마지막 %s)" % [sim.rail.stuck.size(), sim.rail.stuck[sim.rail.stuck.size() - 1].left(5)]]
	_fill_table()
	_append_log()


func log_line(text: String, color: Color) -> void:
	_append_log()
	_log.push_color(color)
	_log.add_text(text + "\n")
	_log.pop()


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

