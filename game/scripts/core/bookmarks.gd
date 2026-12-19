class_name Bookmarks
extends RefCounted
## 책갈피 (6.4 BM · G6a-2) — 화면(PlayText)과 봇 시험(test_rail)이 함께 씀
## 책갈피 = 그 하루를 시작한 ① 사본(game0, BM2·BM3) + 그 순간까지의 재실행 기록 + 분 처리 횟수 + 대화 위치(BM9)
## 불러오기 = 지금 루프를 rewound로 끝냄(BM1) → game0으로 06:00부터 재현 → 요약 비교 → 되감기 입력(rewind_to, BM4) → 대화면 그 메뉴까지


## 지금 순간의 책갈피 — game0 = 이 하루를 시작한 ① (되감기로 시작한 날이면 그 바탕의 ①) · start_now = 화면처럼 06:00에 레일을 미리 켰는가
static func make(sim: Sim, game0: Dictionary, start_now: bool) -> Dictionary:
	var talk: Variant = null
	if sim.talk != null:
		talk = {"dlg": sim.talk.id, "path": Array(sim.talk.path), "with": str(sim.talk_req.get("owner", ""))}
	return {"game0": game0.duplicate(true), "log": sim.replay_log.duplicate(true), "steps": sim.step_count, "digest": sim.digest(),
		"now": sim.now, "loop": sim.loop, "place": sim.phil.place, "talk": talk, "talk_auto": sim.talk_auto, "start_now": start_now,
		"wake": sim._begun, "jn": _last_journal(sim), "data_hash": Data.data_hash, "saved_unix": int(Time.get_unix_time_from_system())}


## 그 순간까지의 일지 마지막 줄 (BM8 · G6e-3)
static func _last_journal(sim: Sim) -> String:
	var j: Array[Dictionary] = Sim.journal_sorted(sim.journal_today)
	return str(j[j.size() - 1]["text"]) if not j.is_empty() else ""


## 책갈피 이름 (BM8 — G6a ⭐7: 루프 · 시각 · 장소 · 대화 상대 · 일지 마지막 줄 G6e-3)
static func label(bm: Dictionary) -> String:
	if bm.is_empty():
		return "비어 있음"
	var out: String = "루프 %d · %s · %s" % [int(bm.get("loop", 0)), Sim.clock(int(bm.get("now", 0))), PlayNames.place(str(bm.get("place", "")))]
	if bm.get("talk") is Dictionary:
		out += " · %s와 대화 중" % PlayNames.person(str((bm["talk"] as Dictionary).get("with", "")))
	var jn: String = str(bm.get("jn", ""))
	if jn != "":
		out += " · 「%s」" % (jn if jn.length() <= 24 else jn.substr(0, 23) + "…")
	if not usable(bm):
		out += " · 기억이 흐려짐"
	return out


## 데이터가 같은가 (BM13 — 다르면 재현 불가, 삭제만)
static func usable(bm: Dictionary) -> bool:
	return str(bm.get("data_hash", "")) == Data.data_hash


## 불러오기 (BM1~BM4·BM9) — old를 rewound로 끝내고 새 하루를 돌려줌 {sim, end, notes}
## game은 그 자리에서 다음 루프로 넘어감 · bot = 봇 하루였으면 재현 때도 같은 종류의 봇 (봇 입력은 분 처리 안이라 기록에 없음)
static func rewind(game: GameState, old: Sim, bm: Dictionary, bot: Callable = Callable(), choose: Callable = Callable()) -> Dictionary:
	var notes: PackedStringArray = []
	var end: Dictionary = game.finish_day(old, "rewound")
	old.close()
	var base: GameState = GameState.from_dict(bm["game0"])
	var sim: Sim = base.start_day("player")
	sim.talk_auto = bool(bm.get("talk_auto", false))
	sim.phil_bot = bot
	sim.talk_choose = choose
	if bool(bm.get("wake", true)):
		sim.begin_day()
	if bool(bm.get("start_now", true)):
		sim.rail.start_now()
	var why: String = sim.replay(bm.get("log", []), int(bm.get("steps", 0)))
	if why != "":
		notes.append(why)
	elif sim.digest() != str(bm.get("digest", "")):
		notes.append("재현한 세상이 책갈피 때와 다름 — %s (BM3)" % Sim.clock(sim.now))
	sim.rewind_to(game)
	var t: Variant = bm.get("talk")
	if t is Dictionary:
		sim.talk_restore((t as Dictionary).get("path", []))
	return {"sim": sim, "end": end, "notes": notes}
