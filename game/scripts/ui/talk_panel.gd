class_name TalkPanel
extends VBoxContainer
## 대화·컷신 창 (G4b — 텍스트 플레이 화면과 디버그 화면이 함께 씀)
## 대화: 줄을 메뉴까지 쌓아 보이고, 선택지 버튼(회색 🔒 = 속마음 bark만, CH5) → 끝나면 [닫기] = 대화 시간만큼 진행 (sim.finish_talk)
## 컷신: [다음]으로 한 줄씩 · 그림 id는 글자로 [그림 opening_01] · 끝나면 [닫기] (sim.finish_cut)

signal closed

var sim: Sim
var runner: DialogueRunner
var lines_shown: int = 0
var ov_mode: bool = false  # 그래픽 노블 엿듣기 (7.2 · G6e-2) — runner 없이 sim.overhear.session_lines()를 한 줄씩
var ov_read: int = 0  # 읽은 줄 수 (나올 때 phil_overhear_done)
var _ov_lines: Array = []
var _ov_talk: bool = false  # 끼어들기 가능 (노드에 talk_id)
var _title: Label
var _log: RichTextLabel
var _buttons: VBoxContainer


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	add_child(_title)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.fit_content = false
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.custom_minimum_size = Vector2(0, 160)
	add_child(_log)
	_buttons = VBoxContainer.new()
	add_child(_buttons)


## 그래픽 노블 엿듣기 (7.2) — 앞부분은 흐리게(말풍선으로 들은 줄만) · 지금 줄부터 [다음] · [나가기]·[끼어들기] · 시간 정지
func open_overhear(owner: Sim, members: PackedStringArray, can_talk: bool) -> void:
	sim = owner
	runner = null
	ov_mode = true
	ov_read = 0
	_ov_talk = can_talk
	lines_shown = 0
	_log.clear()
	var names: PackedStringArray = []
	for m: String in members:
		names.append(PlayNames.person(m))
	_title.text = "👂 엿듣기 — %s" % "·".join(names)
	var l: Dictionary = sim.overhear.session_lines()
	var missed: bool = false
	for p: Dictionary in l["past"]:
		if bool(p["heard"]):
			_log.append_text("[color=#777777]%s  %s[/color]\n" % [PlayNames.person(str(p["who"])), str(p["text"])])
		elif not missed:
			missed = true
			_log.append_text("[color=#777777][i](앞부분은 놓침)[/i][/color]\n")
	_ov_lines = l["now"]
	_ov_next(false)


func _ov_next(read: bool) -> void:
	_clear_buttons()
	if read and ov_read < _ov_lines.size():
		var ln: Dictionary = _ov_lines[ov_read]
		ov_read += 1
		_line({"who": str(ln["who"]), "text": str(ln["text"])})
	if ov_read < _ov_lines.size():
		_button("▶ 다음", func() -> void: _ov_next(true)).set_meta("open", true)
	else:
		_log.append_text("[color=gray]■ 대화가 끝남[/color]\n")
	_button("나가기" if ov_read < _ov_lines.size() else "닫기", func() -> void: close()).set_meta("open", ov_read >= _ov_lines.size())
	if _ov_talk:
		_button("💬 끼어들기", func() -> void: close(true))


## 지금 열린 대화(sim.talk)나 컷신(sim.cut)을 보임
func open(owner: Sim) -> void:
	ov_mode = false
	sim = owner
	runner = sim.cut if sim.cut != null else sim.talk
	lines_shown = 0
	_log.clear()
	if runner.is_cut:
		_title.text = "🎬 컷신 %s" % runner.id
		_cut_next()
	else:
		var who: String = str(sim.talk_req.get("owner", ""))
		_title.text = "💬 %s" % PlayNames.person(who)
		_advance()


## 지금 누를 수 있는 버튼 (시험이 누름) — 선택지면 meta "open"(회색 아님)
func buttons() -> Array[Button]:
	var out: Array[Button] = []
	for c: Node in _buttons.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _clear_buttons() -> void:
	for c: Node in _buttons.get_children():
		_buttons.remove_child(c)
		c.queue_free()


func _advance() -> void:
	_clear_buttons()
	while true:
		var s: Dictionary = runner.step()
		match str(s.get("kind", "")):
			"line":
				_line(s)
			"menu":
				for i: int in runner.menu.size():
					var o: Dictionary = runner.menu[i]
					var index: int = i
					var gray: bool = bool(o["gray"])
					var b: Button = _button(("🔒 " if gray else "▸ ") + str(o["text"]), func() -> void: _pick(index))
					b.alignment = HORIZONTAL_ALIGNMENT_LEFT
					b.set_meta("open", not gray)
					if gray:
						b.modulate = Color(0.6, 0.6, 0.6)
				return
			_:
				_end(s)
				return


func _pick(index: int) -> void:
	var s: Dictionary = runner.choose(index)
	if str(s.get("kind", "")) == "gray":
		_log.append_text("[color=gray][i](속마음) %s[/i][/color]\n" % str(s["text"]))
		return
	if str(s.get("kind", "")) == "line":
		_line(s)
	_advance()


func _cut_next() -> void:
	_clear_buttons()
	var s: Dictionary = runner.step()
	if str(s.get("kind", "")) == "line":
		_line(s)
		_button("▶ 다음", func() -> void: _cut_next()).set_meta("open", true)
	else:
		_end(s)


func _end(s: Dictionary) -> void:
	var how: String = "끝"
	if str(s.get("result", "")) == "fail":
		how = "실패 " + str(s.get("code", ""))
	if runner.is_cut:
		_log.append_text("[color=gray]■ %s[/color]\n" % how)
	else:
		_log.append_text("[color=gray]■ %s · %d분[/color]\n" % [how, int(s.get("minutes", 0))])
	_button("닫기", func() -> void: close()).set_meta("open", true)


func close(interject: bool = false) -> void:
	if sim == null:
		return
	if ov_mode:
		ov_mode = false
		sim.phil_overhear_done(ov_read, interject)  # 읽은 만큼 시간 (DC8) · 끼어들기면 talk_id 대화가 열림 (DC6)
		closed.emit()
		return
	if runner.is_cut:
		sim.finish_cut()
	else:
		sim.finish_talk()
	runner = null
	closed.emit()


func _line(s: Dictionary) -> void:
	lines_shown += 1
	if str(s.get("pic", "")) != "":
		_log.append_text("[color=#8888aa][그림 %s][/color]\n" % str(s["pic"]))
	var who: String = str(s["who"])
	var text: String = str(s["text"]) if str(s["text"]) != "" else "[i](%s)[/i]" % str(s.get("anim", "…"))
	if who == "narr" or who == "":
		_log.append_text("[i]%s[/i]\n" % text)
		return
	_log.append_text("[color=%s]%s[/color]  %s\n" % ["skyblue" if who == "phil" else "white", PlayNames.person(who), text])


func _button(text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(on_press)
	_buttons.add_child(b)
	return b
