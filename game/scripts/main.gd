extends Node
## 메인 장면 — G0: 프로젝트가 열리고 실행되는지만 확인

const STAGE: String = "G0"


func _ready() -> void:
	print("펑서토니 — 단계 %s: 프로젝트 실행 확인" % STAGE)
	# 화면 없이(--headless) 실행했으면 확인만 하고 바로 끝냄
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
