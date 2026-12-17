extends Node
## 메인 장면 — G1: 데이터(Data autoload)를 읽었는지 보여 줌

const STAGE: String = "G1"


func _ready() -> void:
	var summary: String = "시트 %d개 · 해시 %s" % [Data.sheet_names().size(), Data.data_hash]
	if not Data.load_errors.is_empty():
		summary = "데이터 읽기 오류 %d개" % Data.load_errors.size()
	print("펑서토니 — 단계 %s: %s" % [STAGE, summary])
	var label: Label = $Label
	label.text = "펑서토니 — %s · %s" % [STAGE, summary]
	# 화면 없이(--headless) 실행했으면 확인만 하고 바로 끝냄
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
