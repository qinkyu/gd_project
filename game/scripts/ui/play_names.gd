class_name PlayNames
extends RefCounted
## 화면에 보이는 이름 (G4b 결정 8) — place.csv·character.csv·player_action.csv의 name, 비어 있으면 id


static func person(id: String) -> String:
	var n: String = str(Data.row("character", id).get("name", ""))
	return n if n != "" else id


static func place(id: String) -> String:
	var n: String = str(Data.row("place", id).get("name", ""))
	return n if n != "" else id


## 행동 대상 이름 — 인물·장소·아이템·보관함 중 있는 것
static func target(id: String) -> String:
	if id == "":
		return ""
	for sheet: String in ["character", "place", "item", "container"]:
		var n: String = str(Data.row(sheet, id).get("name", ""))
		if n != "":
			return n
	return id
