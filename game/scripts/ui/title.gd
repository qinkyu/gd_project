extends Control
## 타이틀 (G6a) — [이어하기](가장 최근 프로필) · [새 게임] → 프로필 3칸 · 끝내기 (md/godot.md 8장 · 설정·엔딩 목록은 G6f)
## 프로필 칸: 비어 있으면 [3D로 시작]·[텍스트로 시작] / 차 있으면 이름(루프·단계·시각) + [이어하기]·[새로 시작](확인)·[지우기](확인 창 한 번)
## 아래 작은 글씨 = 데이터 확인 (시트 수·해시 — G1a 메인 장면에서 옮김) · --headless면 확인만 하고 끝냄

const STAGE: String = "G6a"

var _box: VBoxContainer
var _confirm: ConfirmationDialog


func _ready() -> void:
	var summary: String = "시트 %d개 · 해시 %s" % [Data.sheet_names().size(), Data.data_hash]
	if not Data.load_errors.is_empty():
		summary = "데이터 읽기 오류 %d개" % Data.load_errors.size()
	print("펑서토니 — 단계 %s: %s" % [STAGE, summary])
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	Settings.ensure()  # 전체 화면·글자 크기·키 (G6f-2)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.11)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	center.add_child(_box)
	_confirm = ConfirmationDialog.new()
	_confirm.ok_button_text = "확인"
	_confirm.cancel_button_text = "취소"
	add_child(_confirm)
	_main_menu()
	if OS.get_cmdline_user_args().has("--profiles") or SaveStore.open_profiles:
		SaveStore.open_profiles = false
		_profiles()  # 화면 확인용 · 엔딩 뒤 [처음부터] (ED6)
	if OS.get_cmdline_user_args().has("--settings"):
		_settings()  # 화면 확인용
	if OS.get_cmdline_user_args().has("--endings"):
		_endings()  # 화면 확인용
	var info: Label = Label.new()
	info.text = "단계 %s · %s" % [STAGE, summary]
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(0.4, 0.4, 0.45))
	info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	info.position = Vector2(16, -28)
	add_child(info)


func _button(text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 44)
	b.pressed.connect(on_press)
	return b


func _clear() -> void:
	for c: Node in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _heading(text: String, size: int, color: Color = Color.WHITE) -> void:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)


func _main_menu() -> void:
	_clear()
	_heading("펑서토니", 56)
	_heading("회색 박스 3D · 텍스트 플레이 (임시)", 16, Color(0.6, 0.65, 0.75))
	var last: int = SaveStore.latest()
	if last > 0:
		var d: Dictionary = SaveStore.read(last)
		var b: Button = _button("이어하기", func() -> void: _play(last, true, str(d.get("mode", "3d")) == "3d"))
		b.tooltip_text = "프로필 %d — %s" % [last, SaveStore.summary(d)]
		_box.add_child(b)
		_heading("프로필 %d — %s" % [last, SaveStore.summary(d)], 13, Color(0.55, 0.6, 0.7))
	_box.add_child(_button("새 게임 · 프로필", func() -> void: _profiles()))
	_box.add_child(_button("설정", func() -> void: _settings()))
	if not SaveStore.endings_seen_all().is_empty():
		_box.add_child(_button("엔딩 목록", func() -> void: _endings()))  # 하나라도 본 뒤 나타남 (godot.md 8장)
	_box.add_child(_button("끝내기", func() -> void: get_tree().quit()))


## 설정 — 일시정지 메뉴 [⚙ 설정] 탭과 같은 패널 (G6f-2)
func _settings() -> void:
	_clear()
	var sp: SettingsPanel = SettingsPanel.new()
	sp.custom_minimum_size.x = 620
	_box.add_child(sp)
	_box.add_child(_button("돌아가기", func() -> void: _main_menu()))


## 엔딩 목록 — 세 프로필에서 본 것 합침 · 못 본 것은 ??? (ED5)
func _endings() -> void:
	_clear()
	_heading("엔딩 목록", 32)
	var seen: PackedStringArray = SaveStore.endings_seen_all()
	for r: Dictionary in Data.sheet("ending"):
		var id: String = str(r.get("id", ""))
		if id == "":
			continue
		var name: String = str(r.get("name", ""))
		_heading(("✓ " + (name if name != "" else id)) if seen.has(id) else "？？？", 20, Color.WHITE if seen.has(id) else Color(0.45, 0.45, 0.5))
	_box.add_child(_button("돌아가기", func() -> void: _main_menu()))


## 프로필 3칸 (SV2 · G4 ⭐12)
func _profiles() -> void:
	_clear()
	_heading("프로필", 32)
	for n: int in range(1, Data.cfg_int("save_profiles") + 1):
		var slot: int = n
		var d: Dictionary = SaveStore.read(n)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_label: Label = Label.new()
		name_label.text = "프로필 %d — %s" % [n, SaveStore.summary(d)]
		name_label.custom_minimum_size = Vector2(460, 0)
		row.add_child(name_label)
		if d.is_empty():
			row.add_child(_small("3D로 시작", func() -> void: _play(slot, false, true)))
			row.add_child(_small("텍스트로 시작", func() -> void: _play(slot, false, false)))
		else:
			var is_3d: bool = str(d.get("mode", "3d")) == "3d"
			row.add_child(_small("이어하기", func() -> void: _play(slot, true, is_3d)))
			row.add_child(_small("새로 시작", func() -> void: _ask("프로필 %d를 지우고 새로 시작할까요?" % slot, func() -> void: _new_choice(slot))))
			row.add_child(_small("지우기", func() -> void: _ask("프로필 %d를 지울까요?" % slot, func() -> void:
				SaveStore.erase(slot)
				_profiles())))
		_box.add_child(row)
	_box.add_child(_button("뒤로", func() -> void: _main_menu()))


func _new_choice(slot: int) -> void:
	SaveStore.erase(slot)
	_profiles()


func _ask(text: String, on_ok: Callable) -> void:
	_confirm.dialog_text = text
	for c: Dictionary in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(c["callable"])
	_confirm.confirmed.connect(on_ok, CONNECT_ONE_SHOT)
	_confirm.popup_centered()


func _play(slot: int, load_it: bool, is_3d: bool) -> void:
	SaveStore.profile = slot
	SaveStore.load_request = load_it
	get_tree().change_scene_to_file("res://scenes/play_3d.tscn" if is_3d else "res://scenes/play_text.tscn")


func _small(text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110, 36)
	b.pressed.connect(on_press)
	return b
