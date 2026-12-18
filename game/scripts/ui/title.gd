extends Control
## 임시 타이틀 (G4b · G5b) — 새 게임 (3D) · 새 게임 (텍스트) · 끝내기만. 정식 타이틀(이어하기·설정·엔딩 목록)은 G5~G6 (md/godot.md 8장)
## 아래 작은 글씨 = 데이터 확인 (시트 수·해시 — G1a 메인 장면에서 옮김) · --headless면 확인만 하고 끝냄

const STAGE: String = "G5b"


func _ready() -> void:
	var summary: String = "시트 %d개 · 해시 %s" % [Data.sheet_names().size(), Data.data_hash]
	if not Data.load_errors.is_empty():
		summary = "데이터 읽기 오류 %d개" % Data.load_errors.size()
	print("펑서토니 — 단계 %s: %s" % [STAGE, summary])
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.11)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title: Label = Label.new()
	title.text = "펑서토니"
	title.add_theme_font_size_override("font_size", 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub: Label = Label.new()
	sub.text = "회색 박스 3D · 텍스트 플레이 (임시)"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))
	box.add_child(sub)
	box.add_child(_button("새 게임 (3D)", func() -> void: get_tree().change_scene_to_file("res://scenes/play_3d.tscn")))
	box.add_child(_button("새 게임 (텍스트)", func() -> void: get_tree().change_scene_to_file("res://scenes/play_text.tscn")))
	box.add_child(_button("끝내기", func() -> void: get_tree().quit()))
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
