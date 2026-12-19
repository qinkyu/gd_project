class_name SettingsPanel
extends VBoxContainer
## 설정 패널 (G6f-2) — 타이틀 [설정]과 일시정지 메뉴 [⚙ 설정] 탭이 같이 씀
## 음량 셋 · 전체 화면 · 글자 크기 · 키 바꾸기(버튼 → 다음에 누른 키 · 다시 누르면 취소) · [기본값으로]

signal changed

var waiting: String = ""  # 키를 기다리는 동작
var note: String = ""  # 맞바꿈 안내
var key_buttons: Dictionary = {}  # 동작 → 버튼 (시험)


func _ready() -> void:
	Settings.ensure()
	add_theme_constant_override("separation", 6)
	build()


func build() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	key_buttons.clear()
	_head("⚙ 설정", 22)
	_head("음량 (소리 파일이 아직 없어 들리는 차이는 없음)", 14, Color(0.6, 0.6, 0.65))
	for v: Array in [["master", "전체"], ["music", "음악"], ["sfx", "효과"]]:
		var row: HBoxContainer = HBoxContainer.new()
		var l: Label = Label.new()
		l.text = "%s  %d" % [v[1], int(Settings.values[v[0]])]
		l.custom_minimum_size.x = 110
		row.add_child(l)
		var s: HSlider = HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 5
		s.value = float(Settings.values[v[0]])
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var k: String = v[0]
		var name: String = v[1]
		s.value_changed.connect(func(x: float) -> void:
			Settings.set_value(k, int(x))
			l.text = "%s  %d" % [name, int(x)])
		row.add_child(s)
		add_child(row)
	var fs: CheckBox = CheckBox.new()
	fs.text = "전체 화면"
	fs.button_pressed = bool(Settings.values["fullscreen"])
	fs.toggled.connect(func(on: bool) -> void:
		Settings.set_value("fullscreen", on)
		changed.emit())
	add_child(fs)
	var tr: HBoxContainer = HBoxContainer.new()
	var tl: Label = Label.new()
	tl.text = "글자 크기"
	tl.custom_minimum_size.x = 110
	tr.add_child(tl)
	for t: Array in Settings.TEXT_SIZES:
		var b: Button = Button.new()
		b.text = str(t[1])
		b.toggle_mode = true
		b.button_pressed = str(Settings.values["text"]) == str(t[0])
		var id: String = t[0]
		b.pressed.connect(func() -> void:
			Settings.set_value("text", id)
			build()
			changed.emit())
		tr.add_child(b)
	add_child(tr)
	_head("키 (버튼을 누르고 새 키 · 다른 동작과 겹치면 서로 맞바꿈)", 14, Color(0.6, 0.6, 0.65))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	add_child(grid)
	for a: Array in Settings.ACTIONS:
		var id: String = a[0]
		var l: Label = Label.new()
		l.text = str(a[1])
		l.custom_minimum_size.x = 90
		grid.add_child(l)
		var b: Button = Button.new()
		b.custom_minimum_size.x = 150
		b.text = "키를 누르세요…" if waiting == id else Settings.key_name(id)
		b.pressed.connect(func() -> void: press_key(id))
		grid.add_child(b)
		key_buttons[id] = b
	if note != "":
		_head(note, 14, Color(1.0, 0.85, 0.5))
	var r: Button = Button.new()
	r.text = "기본값으로"
	r.pressed.connect(func() -> void:
		Settings.reset()
		waiting = ""
		note = "기본값으로 되돌림"
		build()
		changed.emit())
	add_child(r)


## 키 버튼 — 기다리기 시작 · 같은 버튼을 다시 누르면 취소
func press_key(action: String) -> void:
	waiting = "" if waiting == action else action
	note = ""
	build()


func _input(event: InputEvent) -> void:
	if waiting == "" or not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	feed(event as InputEventKey)
	get_viewport().set_input_as_handled()


## 기다리던 동작에 이 키를 (시험은 바로 부름)
func feed(ev: InputEventKey) -> void:
	var kc: int = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	var action: String = waiting
	waiting = ""
	var other: String = Settings.set_key(action, kc)
	note = "%s ↔ %s 키를 맞바꿈" % [Settings.action_name(action), Settings.action_name(other)] if other != "" else "%s = %s" % [Settings.action_name(action), Settings.key_name(action)]
	build()
	changed.emit()


func _head(text: String, size: int, color: Color = Color.WHITE) -> void:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
