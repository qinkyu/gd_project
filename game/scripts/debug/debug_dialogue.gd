extends Control
## 대화 보기 (G3a 임시 텍스트 화면) — 대화 하나를 골라 상태를 바꿔 가며 흐름대로 재생
##   Godot --path game res://scenes/debug_dialogue.tscn [-- --demo tk015_work [N] [--state "…"]]  (--demo = 바로 시작 · N번 첫 선택지로 진행 · --state = 상태 칸)
## 상태 칸: `mem.read_poems=TRUE; phil.charm=60; rel(nancy,phil,affinity)=40; loop_proven_today=TRUE` (; 로 나열)

var sim: Sim
var runner: DialogueRunner
var _ids: PackedStringArray = []
var _filter: LineEdit
var _pick: OptionButton
var _state: LineEdit
var _time: LineEdit
var _log: RichTextLabel
var _choices: VBoxContainer
var _status: Label


func _ready() -> void:
	for name: String in Data.sheet_names():
		if name.begins_with("dlg_"):
			for k: Variant in Data.sheet_info(name).get("dialogues", {}):
				if not str(k).begins_with("bk"):
					_ids.append(str(k))
	_ids.sort()
	_build_ui()
	_new_sim()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--demo")
	if at >= 0 and at + 1 < args.size():
		var st: int = args.find("--state")
		if st >= 0 and st + 1 < args.size():
			_state.text = args[st + 1]
		_filter.text = args[at + 1]
		_refilter(args[at + 1])
		_start()
		var times: int = int(args[at + 2]) if at + 2 < args.size() and args[at + 2].is_valid_int() else 0
		for i: int in times:  # 화면 확인용 — 고를 수 있는 첫 선택지로 N번
			if runner != null and not runner.menu.is_empty():
				_on_choice(runner.first_open())


func _exit_tree() -> void:
	if sim != null:
		sim.close()


func _new_sim() -> void:
	if sim != null:
		sim.close()
	sim = Sim.new()
	sim.setup()
	_log.clear()
	_log.append_text("[color=gray]새 루프 1 — 기억·기록 처음[/color]\n")


## 다음 루프: 그날 변수·chose·talked는 처음으로, mem·ever_*는 남음
func _next_loop() -> void:
	sim.loop += 1
	sim.world.reset_loop(false)
	_log.append_text("[color=gray]── 루프 %d — 기억(mem)·ever 기록은 남음 ──[/color]\n" % sim.loop)
	_refresh_status()


func _start() -> void:
	if _pick.selected < 0:
		return
	_apply_state()
	var id: String = _pick.get_item_text(_pick.selected)
	runner = DialogueRunner.new(sim, id)
	_log.append_text("\n[b]▶ %s[/b] [color=gray](주인 %s · %s)[/color]\n" % [id, runner.me, sim.clock(sim.now)])
	_advance()


func _advance() -> void:
	for c: Node in _choices.get_children():
		c.queue_free()
	while runner != null:
		var s: Dictionary = runner.step()
		match str(s.get("kind", "")):
			"line":
				_show_line(s)
			"menu":
				_show_menu()
				break
			"end":
				var how: String = "정상 종료" if str(s["result"]) == "end" else "실패 %s" % str(s["code"])
				_log.append_text("[color=yellow]■ %s · %d줄 → %d분[/color]\n" % [how, runner.lines + runner.timed, int(s["minutes"])])
				if not runner.effects.is_empty():
					_log.append_text("[color=gray]  효과(끝날 때): %s[/color]\n" % _effects_text())
				for j: String in runner.journal:
					_log.append_text("[color=gray]  일지: %s[/color]\n" % j)
				runner = null
	_refresh_status()


func _show_line(s: Dictionary) -> void:
	var who: String = str(s["who"])
	var name: String = str(Data.row("character", who).get("name", who))
	var text: String = str(s["text"]) if str(s["text"]) != "" else "[i](침묵 · %s)[/i]" % str(s["anim"])
	var face: String = " [color=gray][%s][/color]" % str(s["face"]) if str(s["face"]) != "" else ""
	var color: String = "skyblue" if who == "phil" else "white"
	_log.append_text("[color=%s]%s[/color]%s  %s\n" % [color, name, face, text])


func _show_menu() -> void:
	for i: int in runner.menu.size():
		var o: Dictionary = runner.menu[i]
		var b: Button = Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var tag: String = "*%s " % str(o["pick"]) if str(o["pick"]) != "" else "* "
		b.text = ("🔒 " if bool(o["gray"]) else "") + tag + str(o["text"])
		if bool(o["gray"]):
			b.modulate = Color(0.6, 0.6, 0.6)
		var index: int = i
		b.pressed.connect(func() -> void: _on_choice(index))
		_choices.add_child(b)


func _on_choice(index: int) -> void:
	var s: Dictionary = runner.choose(index)
	if str(s.get("kind", "")) == "gray":
		_log.append_text("[color=gray]  (속마음) %s[/color]\n" % str(s["text"]))
		return
	if str(s.get("kind", "")) == "line":
		_show_line(s)
	_advance()


## 상태 칸 적용 — mem.x · 인물.스탯 · rel(a,b,종류) · 그날 변수 = TRUE/FALSE/숫자/글자
func _apply_state() -> void:
	var t: String = _time.text.strip_edges()
	if t.contains(":"):
		sim.now = int(t.get_slice(":", 0)) * 60 + int(t.get_slice(":", 1))
	for item: String in _state.text.split(";", false):
		var kv: PackedStringArray = item.split("=")
		if kv.size() != 2:
			continue
		var lhs: String = kv[0].strip_edges().replace(" ", "")
		var raw: String = kv[1].strip_edges()
		var val: Variant = raw.to_upper() == "TRUE" if raw.to_upper() in ["TRUE", "FALSE"] else (int(raw) if raw.is_valid_int() else raw)
		if lhs.begins_with("rel("):
			var a: PackedStringArray = lhs.trim_prefix("rel(").trim_suffix(")").split(",")
			var key: String = "%s>%s" % [a[0], a[1]]
			if not sim.world.rels.has(key):
				sim.world.rels[key] = {}
			sim.world.rels[key][a[2]] = val
		elif lhs.begins_with("mem."):
			sim.world.mem[lhs.trim_prefix("mem.")] = val
		elif lhs.contains("."):
			var who: String = lhs.get_slice(".", 0)
			if not sim.world.stats.has(who):
				sim.world.stats[who] = {}
			sim.world.stats[who][lhs.get_slice(".", 1)] = val
		else:
			sim.world.vars[lhs] = val
	sim.world.begin_minute()


func _effects_text() -> String:
	var out: PackedStringArray = []
	for e: Dictionary in runner.effects:
		var target: String = str(e["name"])
		match str(e["k"]):
			"rel":
				target = "rel(%s,%s,%s)" % [e["who"], e["to"], e["name"]]
			"stat":
				target = "%s.%s" % [e["who"], e["name"]]
			"mem":
				target = "mem." + target
		out.append("%s %s %s" % [target, e["op"], e["x"]])
	return " / ".join(out)


func _refresh_status() -> void:
	var chosen: PackedStringArray = PackedStringArray(sim.world.chosen_today.keys())
	var heard: PackedStringArray = []
	if runner != null:
		heard = runner.gained
	_status.text = "루프 %d · 오늘 고른 것 %s · 오늘 대화 %d개 · 이번 대화에서 얻은 기억 %s · 오류 %d" % [
		sim.loop, ", ".join(chosen) if not chosen.is_empty() else "-", sim.world.talked_today.size(),
		", ".join(heard) if not heard.is_empty() else "-", sim.eval.errors.size() + sim.errors.size()]


func _refilter(text: String) -> void:
	_pick.clear()
	for id: String in _ids:
		if text == "" or id.contains(text):
			_pick.add_item(id)
	if _pick.item_count > 0:
		_pick.select(0)


# ── 화면 ──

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
	bar.add_child(_label("대화"))
	_filter = LineEdit.new()
	_filter.placeholder_text = "찾기 (tk015 …)"
	_filter.custom_minimum_size = Vector2(160, 0)
	_filter.text_changed.connect(_refilter)
	bar.add_child(_filter)
	_pick = OptionButton.new()
	_pick.custom_minimum_size = Vector2(240, 0)
	bar.add_child(_pick)
	_refilter("")
	_button(bar, "▶ 시작", _start)
	_button(bar, "다음 루프", _next_loop)
	_button(bar, "처음부터 (루프 1)", _new_sim)

	var bar2: HBoxContainer = HBoxContainer.new()
	box.add_child(bar2)
	bar2.add_child(_label("시각"))
	_time = LineEdit.new()
	_time.text = "06:00"
	_time.custom_minimum_size = Vector2(70, 0)
	bar2.add_child(_time)
	bar2.add_child(_label("상태"))
	_state = LineEdit.new()
	_state.placeholder_text = "mem.read_poems=TRUE; phil.charm=60; rel(nancy,phil,affinity)=40  (시작할 때 적용)"
	_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar2.add_child(_state)

	_status = Label.new()
	box.add_child(_status)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_log)
	_choices = VBoxContainer.new()
	box.add_child(_choices)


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
