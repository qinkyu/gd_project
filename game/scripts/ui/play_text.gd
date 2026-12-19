class_name PlayText
extends Control
## 텍스트 플레이 화면 (G4b) — 그래픽 없이 글자와 버튼으로 하루를 직접 함
## 규칙은 새로 만들지 않음: 버튼 = Sim의 필 입력 함수(phil_go·phil_wait·phil_sleep·phil_act·phil_talk) · 거르기는 레일(G4a)
## 시간: 실제 시간 + 속도(⏸ · ×1 = sec_per_min · ×4 · ×20) · 기다리기·잠은 fast_forward_mul배 · 대화·컷신·하루 끝 창과 집중 모드 대기 중에는 멈춤
## 새 게임 = 컷신 opening → 루프 1, 06:00 숙소1 · 저장 = SaveStore.profile이 정해졌을 때만 (6.4 SV · G6a — 시험·화면 확인은 저장 안 함)
## 시험(test_play)은 press_*()·advance()와 버튼(focus_buttons · panel.buttons())을 직접 누름
## 실행 인자 (화면 확인용): -- --skip-opening · --stage N · --to HH:MM · --bag · --box id · --trade 인물 · --steal 인물
## 3D 모드 (G5b ⭐11 — Play3D가 겹쳐 씀): 왼쪽 반투명 패널 · 갈 곳 버튼 없음(필이 직접 걸음) · 사람·행동은 목록 창(list_open)에서만 ·
##   기다리기는 의자(seat_) 근처, 잠은 침대(bed_) 근처에서만 (집중 모드면 어디서나 — 누르면 Play3D가 그 자리로 걸어감)
## 교환 화면 (G6c-2 · 5.4 XC): 사람 버튼 옆 [💰 거래]·[🕶 훔치기] → 아이템 창이 거래·훔치기 모드로 (item_open = "trade:인물"·"steal:인물")
##   왼쪽 필 · 가운데 옮길 것·게이지·목격자 🟢🔴 · 오른쪽 상대(소지품 + 상점 칸) · 영업 외면 [협상하기] → 대화 → 끝나면 거래 창을 다시 엶 (SH10)

const SPEEDS: PackedInt32Array = [0, 1, 4, 20]
const MAX_STEPS_PER_FRAME: int = 400

var game: GameState
var sim: Sim
var play_opening: bool = true  # 시험은 끄고 시작할 수 있음
var play_wake: bool = true  # 06:00 기상 반응 (WK1) — 단위 시험은 끔 (게임은 늘 켬)
var speed: int = 1
var overlay: String = ""  # "" · talk · cut · day_end · sleep(잠 시간 창 SL3) · rewind(되감기 연출 BM6)
var bookmarks: Array = []  # 책갈피 칸 (bookmark_slots개 · 빈 칸 = 빈 사전 · 프로필이 있으면 파일에 · BM8)
var bookmark_open: bool = false  # 책갈피 창 — 떠 있는 동안 시간 멈춤 (대화 창 위에도 뜸 BM9)
var bookmark_buttons: Dictionary = {}  # 시험용 "save0"·"load0"·"erase0"·"close" → Button
var day_game0: Dictionary = {}  # 이 하루를 시작한 ① (책갈피 BM2 · 되감기로 시작한 날이면 그 바탕)
var journal_tab: int = -1  # 일지 창에서 보는 루프 (-1 = 오늘 · JN7)
var item_open: String = ""  # "" · "bag"(소지품 창 PI2) · "journal"(일지 J) · "stats"(스탯 K) · 보관함 id(보관함 창 BX7) · "trade:인물"·"steal:인물"(교환 화면 XC) — 떠 있는 동안 시간 멈춤
var xc_moves: Array[Dictionary] = []  # 거래 이동 목록 [{item, n, dir: buy·sell·gift, shop}] (훔치기는 box_take·box_put)
var xc_preview: Dictionary = {}  # 마지막 게이지·목격자 미리 보기 (시험용 · WT6)
var _reopen_trade: String = ""  # 협상 대화가 끝나면 다시 열 거래 상대 (SH10)
var _reacts_seen: int = 0
var _combat_seen: int = 0  # 화면에 옮긴 전투 합 기록 수
var _bubbles_seen: int = 0  # 화면에 옮긴 말풍선 수 (G6e-2)
var combat_buttons: Dictionary = {}  # 시험용 — 전투 창 "attack"·"guard"·"dodge"·"idle" → Button
var _round_acc: float = 0.0  # 3D 전투 — 이번 합 안에서 흐른 실제 초
var combat_pending: String = ""  # 3D 전투 — 다음 합에 쓸 입력 ([F] attack · [Space] dodge · 없으면 [G] 누르는 중 guard · 아니면 idle)
var _notes_seen: int = 0
var item_buttons: Dictionary = {}  # 시험용 — "equip:아이템"·"use:…"·"drop:…"·"put:…"·"take:…"·"unlock:key|pick|code"·"confirm"·"close" → Button
var box_take: Dictionary = {}  # 보관함 창 — 꺼낼 것 {아이템: 개수}
var box_put: Dictionary = {}  # 보관함 창 — 넣을 것
var _things: HFlowContainer
var _it_cover: ColorRect
var _it_box: VBoxContainer
var _montage_t: float = -1.0
var _bm_cover: ColorRect
var _bm_box: VBoxContainer
var sleep_buttons: Array[Button] = []  # 잠 시간 창의 칸 (시험용 · 마지막 = [취소])
var day_over: bool = false
var debug_bot: RailBot = null  # 게임 디버그 창(F12)의 봇 조종 (G6i) — 켜져 있으면 필 입력 잠금
var debug_mode: bool = false  # 봇·바로 이동을 쓴 세션 — 저장 안 함 (profile = -1)
var debug_panel: GameDebugPanel = null
var debug_win: Window = null
var debug_native: bool = false  # 디버그 창이 별도 OS 창인가 (아니면 게임 창 안 — 편집기 임베드 실행 등)
var _bot_wait: float = 0.0
var _bot_loads: int = 0
var _key_btns: Array = []  # [버튼, 글자, 동작] — 상단 메뉴 버튼 (G6f-2)
var last_menu_tab: String = "journal"  # [Esc]로 메뉴를 열면 마지막 탭
const MENU_TABS: Array = [["journal", "📔 일지"], ["stats", "📊 스탯"], ["bag", "🎒 소지품"], ["bookmarks", "📖 책갈피"], ["settings", "⚙ 설정"]]
var end_fx_stage: int = -1  # 하루 끝 연출 (WK2 · G6f-1): 0 끝 효과 · 1 시계 05:59→06:00 · -1 없음
var end_caption: String = ""  # 끝 효과 글귀 (시험·화면)
var _end_fx_t: float = 0.0
var _ending_queue: PackedStringArray = []  # 엔딩 아침 컷신 차례 (end_radio → 엔딩 컷신 · ED5)
var ending_active: bool = false  # 엔딩 연출 중 (컷신 → 크레디트)
var last_end: Dictionary = {}
var focus_buttons: Array[Button] = []  # 집중 모드에서 허용된 버튼 (강조)
var said: PackedStringArray = []  # 화면 기록 (시험·확인용)
var mode_3d: bool = false  # 3D 위에 겹침 (add_child 전에 정함)
var radial_open: bool = false  # 3D 원형 메뉴 (5.1 · G6f-3) — 떠 있는 동안 시간 멈춤
var list_open: bool = false  # 3D — 사람·행동 목록 창 (떠 있는 동안 시간 멈춤 · 목록에서 행동을 하면 닫힘)
var seat_near: bool = true  # 3D — 의자 근처인가 (텍스트 모드는 늘 참)
var bed_near: bool = true  # 3D — 침대 근처인가
var profile: int = -1  # 저장할 프로필 (-1 = 저장 안 함 · _ready에서 SaveStore.profile을 받음)
var phil3d_get: Callable = Callable()  # 3D — () -> {x, z, r} (SV4 · Play3D가 정함)
var loaded_phil3d: Dictionary = {}  # 이어하기 — 저장된 3D 위치 (Play3D가 읽고 세움)
var load_notes: PackedStringArray = []  # 이어하기 결과 (재현 검사·데이터 바뀜 · 시험·화면)
var _last_save_min: int = 0
var _save_pending: bool = false  # 대화·컷신 중에는 미뤘다가 끝난 뒤 (SV5)

var _acc: float = 0.0
var _run_speed: int = 1  # 마지막으로 흐르던 속도 (⏸ 중에도 분 안 진행률을 그대로 두려고)
var _barks_seen: int = 0
var _talks_seen: int = 0
var _last_place: String = ""
var _clock: Label
var _loop_label: Label
var _speed_btns: Array[Button] = []
var _focus_bar: Label
# 화면 배치 (고칠 점 1 — 상단 줄과 정보 칸 분리) — 넘치면 옆으로 늘리지 않고 아래로 줄바꿈
const PANEL_RATIO: float = 0.34  # 3D 정보 칸 = 화면 폭의 34% · 400~520px
const PANEL_MIN: float = 400.0
const PANEL_MAX: float = 520.0
const PANEL_PAD: float = 16.0
var panel_w: float = 0.0  # 3D 정보 칸 폭 (텍스트 모드 0 = 전체 폭)
var top_h: float = 0.0  # 상단 줄 높이 (줄바꿈되면 늘어남)
var _top: HFlowContainer
var _top_bg: ColorRect
var _info_bg: ColorRect
var _info_margin: MarginContainer
var _info_box: VBoxContainer
var _badges: Dictionary = {}  # list·bot·debug → 상단 줄 상태 배지
var _overflow_warned: Dictionary = {}
signal layout_changed  # 3D — [R] 안내·원형 메뉴를 3D가 보이는 영역에 맞춤
var _place_label: Label
var _status_label: Label
var _hint_label: Label
var _moves: HFlowContainer
var _people: HFlowContainer
var _acts: HFlowContainer
var _log: RichTextLabel
var _cover: ColorRect
var _panel_box: PanelContainer
var panel: TalkPanel
var _day_box: VBoxContainer


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--skip-opening"):
		play_opening = false
	Settings.ensure()  # 키(입력 동작)·음량·화면 (G6f-2)
	_build_ui()
	profile = SaveStore.profile
	_fit_bookmarks()
	if profile >= 0 and SaveStore.load_request:
		SaveStore.load_request = false
		load_game(SaveStore.read(profile))
	else:
		game = GameState.new()
		var st: int = args.find("--stage")
		if st >= 0 and st + 1 < args.size():
			game.mem["rail_stage"] = int(args[st + 1])
		_start_day()
		if play_opening and Data.has_cutscene("opening"):
			sim.play_cut("opening")  # 새 게임에서 한 번 (CS · G4 결정 9)
		_check_overlay()
		save_now()  # 06:00 자동 저장 (SV1 — 컷신 중이면 닫은 뒤)
	refresh()
	# 화면 확인용: -- --skip-opening --to 09:05 = 그 시각까지 (--sleep = 그때 잠 시간 창) (창은 첫 버튼으로 넘김 · --stop-at-talk면 창에서 멈춤) · --stage N = 레일 단계 N부터 · --bookmark = 책갈피 1에 저장하고 창 · --rewind = 되감기 연출 · --bag = 소지품 창 · --box id = 보관함 창
	var to: int = args.find("--to")
	if to >= 0 and to + 1 < args.size():
		var hm: PackedStringArray = args[to + 1].split(":")
		var until: int = int(hm[0]) * 60 + int(hm[1])
		var guard: int = 0
		while sim.now < until and not day_over and guard < 5000:
			guard += 1
			if overlay == "sleep":
				sleep_buttons[sleep_buttons.size() - 2].pressed.emit()  # 가장 긴 칸
			elif overlay in ["talk", "cut"]:
				if args.has("--stop-at-talk"):
					break
				for b: Button in panel.buttons():
					if bool(b.get_meta("open", false)):
						b.pressed.emit()
						break
			elif not advance() and sim.rail.focus_waiting() and sim.now >= until - 1:
				break
			elif sim.rail.focus_list().has("bookmark_save"):
				bookmark_save(0)  # 책갈피 창 대신 1번 칸에 바로
			elif sim.rail.focus_waiting() and not focus_buttons.is_empty():
				focus_buttons[0].pressed.emit()
			refresh()
		refresh()
	if args.has("--sleep"):
		open_sleep_window()  # 화면 확인용: 잠 시간 창 (SL3)
	if args.has("--bookmark"):
		bookmark_save(0)
		open_bookmarks()  # 화면 확인용: 책갈피 창 (BM8)
	if args.has("--bag"):  # 화면 확인용: 소지품 창 (PI2) — 보기용 아이템을 넣음
		for it: String in ["glasses", "coffee", "whiskey", "whiskey", "pencil", "chisel"]:
			sim.items.add(sim.phil.id, it)
		sim.items.equip(sim.phil.id, "glasses")
		open_bag()
	var bx: int = args.find("--box")
	if bx >= 0 and bx + 1 < args.size():  # 화면 확인용: 보관함 창 (BX7) — 그 보관함 장소로 옮겨 엶
		sim.phil.place = str(Data.row("container", args[bx + 1]).get("place", sim.phil.place))
		sim.phil.take_snapshot()
		open_box(args[bx + 1])
	for flag: String in ["--trade", "--steal"]:
		var xi: int = args.find(flag)
		if xi >= 0 and xi + 1 < args.size():  # 화면 확인용: 교환 화면 (XC) — 그 사람 곁으로 옮겨 엶 (--to와 함께)
			var who: ActorState = sim.actor(args[xi + 1])
			if who != null:
				sim.phil.place = who.place
				sim.phil.take_snapshot()
				who.take_snapshot()
				sim.items.add("phil", "whiskey")
				sim.items.add("phil", "poem_book")
				if flag == "--trade":
					open_trade(who.id)
				else:
					open_steal(who.id)
					var first: String = str(_holding(who.id).keys()[0]) if not _holding(who.id).is_empty() else ""
					if first != "":
						_box_pick(box_take, first)  # 게이지가 보이게 하나 담음
	var fi: int = args.find("--fight")
	if fi >= 0 and fi + 1 < args.size() and sim.actor(args[fi + 1]) != null:  # 화면 확인용: 그 사람 곁에서 주먹 → 전투 창 (G6d-2)
		var foe: ActorState = sim.actor(args[fi + 1])
		sim.phil.place = foe.place
		sim.phil.take_snapshot()
		foe.take_snapshot()
		press_strike("punch", foe.id)
		advance()
		if sim.combat.active():
			press_combat("guard")
	var oi: int = args.find("--overhear")
	if oi >= 0 and oi + 1 < args.size() and sim.actor(args[oi + 1]) != null:  # 화면 확인용: 그 사람 곁에서 2분 (말풍선) → [👂 엿듣기] · --overhear-open이면 은신 50으로 창을 엶
		var ow: ActorState = sim.actor(args[oi + 1])
		sim.phil.place = ow.place
		sim.phil.take_snapshot()
		advance()
		advance()
		if args.has("--overhear-open"):
			sim.world.stats["phil"]["stealth"] = 50
			press_overhear(ow.id)
			if overlay == "overhear":
				panel._ov_next(true)
		refresh()
	if args.has("--debug") or args.has("--debug-bot"):
		open_debug.call_deferred()  # 화면 확인용: 게임 디버그 창 (F12와 같음)
	var dbi: int = args.find("--debug-bot")
	if dbi >= 0 and dbi + 1 < args.size():
		set_debug_bot(args[dbi + 1])  # 화면 확인용: 봇 조종으로 시작 (idle·ideal·wander·chaos)
	var mi: int = args.find("--menu")
	if mi >= 0:
		open_menu(args[mi + 1] if mi + 1 < args.size() else "")  # 화면 확인용: 일시정지 메뉴 탭
	if args.has("--journal"):
		open_journal()  # 화면 확인용: 일지 창 (--to와 함께 · 그때까지의 일지)
	if args.has("--stats"):
		open_stats()  # 화면 확인용: 스탯 창
	if args.has("--ending"):  # 화면 확인용: good_end 조건으로 하루 끝 → 엔딩 아침 (--credits면 크레디트까지)
		sim.world.vars["helped_today"] = 99
		sim.world.mem["barney_accepted"] = true
		sim.phil.sleeping = true
		sim.world.begin_minute()
	if args.has("--day-end") or args.has("--ending"):
		_end_day()  # 화면 확인용: 지금 상태로 하루 끝 연출
		if args.has("--ending"):
			finish_end_fx()
			while args.has("--credits") and overlay == "cut":
				panel.close()
	var ei: int = args.find("--end")
	if ei >= 0 and ei + 1 < args.size():  # 화면 확인용: 스스로 죽음 확인 창 (SD2)
		sim.items.add("phil", "medicine", 3)
		open_end(args[ei + 1])
	if args.has("--rewind"):
		_start_montage()  # 화면 확인용: 되감기 연출 (BM6)
		_montage_step(Data.cfg_float("bookmark_montage_sec") * 0.5)


func _exit_tree() -> void:
	if sim != null:
		save_now(true)  # 게임 종료 (SV1) — 대화·컷신 중이면 그 대화는 처음부터 다시 열림
		sim.close()


# ── 저장 (6.4 SV · G6a) ──

## 자동 저장 — 프로필이 없으면 안 함 · 대화·컷신·상황 행동 중이면 끝난 뒤로 미룸 (SV5 · force = 게임 종료)
func save_now(force: bool = false) -> bool:
	if profile < 0 or sim == null or game == null:
		return false
	if not force and (overlay in ["talk", "cut"] or sim.talk != null or sim.cut != null or sim.phil.action == "execute"):
		_save_pending = true
		return false
	_save_pending = false
	_last_save_min = sim.now
	var old: Dictionary = SaveStore.read(profile)
	var d: Dictionary = {"mode": "3d" if mode_3d else "text", "game": game.to_dict(), "bookmarks": bookmarks.duplicate(true)}
	if not day_over:
		d["day"] = {"game0": day_game0.duplicate(true), "wake": sim._begun, "steps": sim.step_count, "log": sim.replay_log.duplicate(true), "digest": sim.digest(), "now": sim.now}
		if phil3d_get.is_valid():
			d["phil3d"] = phil3d_get.call()
	return SaveStore.write(profile, d)


## 이어하기 (SV3) — ① 받기 → 06:00 하루 → 재실행 기록을 화면 없이 다시 넣음 → 세상 요약 비교 (G6a ⭐3)
## 데이터 해시가 다르면 ②를 버리고 그 루프 06:00부터 (SV6)
func load_game(d: Dictionary) -> void:
	load_notes.clear()
	var same: bool = SaveStore.same_data(d)
	game = GameState.from_dict(d.get("game", {}), same, load_notes)
	bookmarks = (d.get("bookmarks", []) as Array).duplicate(true)
	_fit_bookmarks()
	var day: Variant = d.get("day")
	var base: GameState = null
	if same and day is Dictionary and (day as Dictionary).get("game0") is Dictionary:
		base = GameState.from_dict((day as Dictionary)["game0"])  # 되감기로 시작한 날 — 그 바탕의 ①로 재현
	_start_day(base, not same or not (day is Dictionary) or bool((day as Dictionary).get("wake", true)))
	if not same:
		if day is Dictionary:
			load_notes.append("데이터가 바뀜 — 루프 %d 06:00부터 (SV6)" % game.loop)
		save_now()  # 06:00 자동 저장 (SV1) — 지금 데이터 해시로 다시 씀
	elif day is Dictionary:
		var dd: Dictionary = day
		var why: String = sim.replay(dd.get("log", []), int(dd.get("steps", 0)))
		if why != "":
			load_notes.append(why)
		elif sim.digest() != str(dd.get("digest", "")):
			load_notes.append("재현한 세상이 저장 때와 다름 — %s (SV3)" % Sim.clock(sim.now))
		if not load_notes.is_empty():
			push_error("이어하기: " + " · ".join(load_notes))
		loaded_phil3d = d.get("phil3d", {}) if d.get("phil3d") is Dictionary else {}
		_barks_seen = sim.barks.size()
		_talks_seen = sim.talks.size()
		_reacts_seen = sim.trade.reacts.size()
		_notes_seen = sim.trade.notes.size()
		_last_place = sim.phil.place
		_last_save_min = sim.now
		_say("── 이어하기 · %s · %s ──" % [Sim.clock(sim.now), PlayNames.place(sim.phil.place)], Color(0.7, 0.8, 1.0))
	for n: String in load_notes:
		_say("⚠ " + n, Color(1.0, 0.7, 0.4))
	_check_overlay()


## 시간이 멈춰 있는가 — 창(대화·컷신·하루 끝) · ⏸ · 3D 목록 창
func paused() -> bool:
	return overlay != "" or speed == 0 or day_over or sim == null or (mode_3d and (list_open or radial_open)) or bookmark_open or item_open != "" or fight_waiting()


## 텍스트 전투 — 필의 합 입력을 기다림 (버튼 한 번 = 한 합 · G6d ⭐3) · 걷기 시작하면(벗어남) 시간이 흐름
func fight_waiting() -> bool:
	return not mode_3d and sim != null and sim.combat.active() and not sim.phil.moving and debug_bot == null


## 실제 몇 초에 1분인가 (지금 속도 · ⏸면 마지막 속도 · 기다리기는 fast_forward_mul배 TS3 — 잠은 한 번에 SL4)
func _per_min() -> float:
	var per_min: float = Data.cfg_float("sec_per_min") / float(speed if speed > 0 else _run_speed)
	if sim != null and sim.phil.action == "wait":
		per_min /= float(Data.cfg_int("fast_forward_mul"))
	return per_min


## 이번 분 안에서 흐른 비율 0~1 (3D 보간용) — 멈춘 동안에는 멈춘 자리 그대로
func minute_frac() -> float:
	if sim == null or day_over or overlay != "":
		return 0.0
	if sim.combat.active():
		return float(sim.combat.round_in_min) / float(Combat.rounds_per_min())
	return clampf(_acc / _per_min(), 0.0, 1.0)


func _start_day(base: GameState = null, wake: bool = true) -> void:
	if sim != null:
		sim.close()
	var g0: GameState = base if base != null else game
	day_game0 = g0.to_dict()
	sim = g0.start_day("player")
	sim.talk_auto = false  # 대화·컷신은 창에서
	if play_wake and wake:
		sim.begin_day()  # 기상 반응 (WK1) 먼저 — 봇(run_day)과 같은 순서 · 새 게임이면 오프닝 컷신 다음에 보임
	sim.rail.start_now()
	_apply_bot()
	day_over = false
	_barks_seen = 0
	_talks_seen = 0
	_reacts_seen = 0
	_notes_seen = 0
	_combat_seen = 0
	_bubbles_seen = 0
	_round_acc = 0.0
	combat_pending = ""
	_last_place = sim.phil.place
	_acc = 0.0
	_say("── 루프 %d · %s · %s ──" % [game.loop, Sim.clock(sim.now), PlayNames.place(sim.phil.place)], Color(0.7, 0.8, 1.0))


# ── 시간 ──

func _process(delta: float) -> void:
	if overlay == "rewind":
		_montage_step(delta)
		return
	if end_fx_stage >= 0:
		_end_fx_step(delta)
		return
	if debug_bot != null and overlay in ["talk", "cut"] and panel.visible:
		_bot_wait += delta  # 봇 조종 중 — 대화·컷신 창을 잠깐 보여 주고 봇의 선택으로 넘김
		if _bot_wait >= 0.6:
			_bot_wait = 0.0
			panel.close()
		return
	if paused():
		return
	if mode_3d and sim.combat.active():
		_fight_3d(delta)
		return
	if phil_sealed() or sim.phil.sleeping or _overhearing():
		skip_blocked_time()  # 컷신 없이 봉인된 곳 (VH3) · 레일 안전장치가 재운 잠 (SL4)
		refresh()
		return
	var fast: bool = sim.phil.action == "wait"
	var per_min: float = Data.cfg_float("sec_per_min") / float(speed)
	if fast:
		per_min /= float(Data.cfg_int("fast_forward_mul"))
	_acc += delta
	var n: int = 0
	var moved: bool = false
	while _acc >= per_min and n < MAX_STEPS_PER_FRAME:
		_acc -= per_min
		n += 1
		var before: int = sim.now
		if not advance():
			_acc = 0.0
			break
		moved = moved or sim.now != before
		if fast and sim.phil.action != "wait":
			_acc = 0.0  # 빨리 감기 끝 — 다음 프레임부터 보통 속도
			break
	if n > 0:
		refresh()


## 1분 진행 — 계속 갈 수 있으면 true (대화·컷신·하루 끝·집중 모드 대기면 false)
func advance() -> bool:
	var before: int = sim.now
	var going: bool = sim.step()
	_collect()
	if sim.bookmark_req != "" and debug_bot != null:
		var k: String = sim.bookmark_req  # 봇이 집중 모드 책갈피를 누름 (단계 5·6) — 1번 칸으로
		sim.bookmark_req = ""
		if k == "save":
			bookmark_save(0)
		elif _bot_loads < 3 and not (bookmarks[0] as Dictionary).is_empty():
			_bot_loads += 1
			bookmark_load(0)
			return false
	if _save_pending or (profile >= 0 and sim.now - _last_save_min >= Data.cfg_int("save_interval_minutes")):
		save_now()  # save_interval_minutes마다 (SV1)
	if _check_overlay():
		return false
	if not going:
		_end_day()
		return false
	return sim.now != before  # 집중 모드 대기 (FO3) — 시간이 멈춤


func _check_overlay() -> bool:
	if sim.cut != null or sim.talk != null:
		if overlay == "":
			_open_panel()
		return true
	return overlay != ""


# ── 입력 (버튼과 시험이 함께 씀) ──

func press_move(place: String) -> void:
	_result(sim.phil_go(place), "→ " + PlayNames.place(place))


func press_wait(until: int) -> void:
	_result(sim.phil_wait(until), "기다리기")


## 잠 시간 창 열기 (SL3) — 떠 있는 동안 시간 정지 · 칸 = 깰 시각 · [취소]
func open_sleep_window() -> void:
	if overlay != "" or day_over:
		return
	var why: String = sim.phil_block()
	var choices: PackedInt32Array = sim.phil_sleep_choices()
	if why == "" and choices.is_empty():
		why = "잘 수 없음 (RL6)"
	if why != "":
		_result(why, "잠")
		return
	overlay = "sleep"
	_cover.visible = true
	_panel_box.visible = true
	panel.visible = false
	_day_box.visible = true
	_clear_day_box()
	sleep_buttons.clear()
	var head: Label = Label.new()
	head.add_theme_font_size_override("font_size", 22)
	head.text = "💤 언제 일어날까? (지금 %s)" % Sim.clock(sim.now)
	_day_box.add_child(head)
	var grid: GridContainer = GridContainer.new()  # 칸이 최대 25개 — 4열로 한 화면에
	grid.columns = 4 if choices.size() > 4 else 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_day_box.add_child(grid)
	for t: int in choices:
		var until: int = t
		var b: Button = Button.new()
		b.text = sleep_label(until)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: press_sleep(until))
		grid.add_child(b)
		sleep_buttons.append(b)
	var cancel: Button = Button.new()
	cancel.text = "취소"
	cancel.pressed.connect(close_sleep_window)
	_day_box.add_child(cancel)
	sleep_buttons.append(cancel)
	refresh()


## 칸 이름 — "1시간 30분 → 20:10" · day_end는 "06:00 = 그대로 마감" (SL3 — 24시를 넘는 시각은 05:30처럼)
func sleep_label(until: int) -> String:
	if until >= sim.day_end:
		return "%s = 그대로 마감" % Sim.clock(sim.day_end % 1440)
	var m: int = until - sim.now
	var dur: String = ("%d시간" % (m / 60) if m >= 60 else "") + (" %d분" % (m % 60) if m % 60 != 0 else "")
	return "%s → %s" % [dur.strip_edges(), Sim.clock(until % 1440)]


func close_sleep_window() -> void:
	if overlay != "sleep":
		return
	overlay = ""
	_cover.visible = false
	_panel_box.visible = false
	_day_box.visible = false
	sleep_buttons.clear()
	refresh()


## 잠 — 고른 깰 시각까지 한 번에 경과 (SL4 · 2026-12-18 사용자 결정: 빨리 감기 대신)
func press_sleep(until: int) -> void:
	close_sleep_window()
	var r: String = sim.phil_sleep(until)
	_result(r, "잠")
	if r == "":
		skip_blocked_time()
		refresh()


func press_talk(id: String) -> void:
	var r: String = sim.phil_talk(id)
	if r != "" and r not in ["집중 모드 (FO1)", "자는 중", "없는 인물", "대화 중", "곁에 없음", "거절"]:
		_say("%s: %s" % [PlayNames.person(id), r])  # 거절 bark (PT1)
		r = ""
	_result(r, "말 걸기")


## 그래픽 노블 엿듣기 (7.2 · OH) — 들어가는 순간 판정 · 들키면 끊김 · 열리면 시간 정지
func press_overhear(owner: String) -> void:
	var members: PackedStringArray = []
	var can_talk: bool = false
	for t: Dictionary in sim.overhear.targets():
		if str(t["owner"]) == owner:
			members = t["members"]
			can_talk = str(t["talk_id"]) != ""
	var r: String = sim.phil_overhear(owner)
	if r == "들킴":
		_say("❗ 엿듣다 들켰다 — 대화가 끊김", Color(1.0, 0.55, 0.45))
		_collect()
		refresh()
		return
	if r != "":
		_result(r, "엿듣기")
		return
	overlay = "overhear"
	_cover.visible = true
	_panel_box.visible = true
	panel.visible = true
	_day_box.visible = false
	panel.open_overhear(sim, members, can_talk)


## 타격 (PA4) — 전투 밖이면 맞은 반응 · 싸우는 상대면 공격 한 합
func press_strike(id: String, target: String) -> void:
	var r: String = sim.phil_strike(id, target)
	_result(r, "%s → %s" % [str(Data.row("player_action", id).get("name", id)), PlayNames.person(target)])
	_after_round()


## 전투 창 버튼 (CB3) — 한 합 · 이번 분의 합을 다 쓰거나 승부가 나면 1분 진행
func press_combat(choice: String) -> void:
	if sim == null or not sim.combat.active():
		return
	var r: String = sim.phil_combat(choice)
	if r != "" and r != "이번 분 끝":
		_result(r, "전투")
	_after_round()


func _after_round() -> void:
	_collect()
	if sim.combat.foe != "" and (sim.combat.result != "" or sim.combat.round_in_min >= Combat.rounds_per_min()):
		advance()  # 노드가 결과를 읽음 · 다음 분
	refresh()


## 3D 전투 (CB7) — 시계 combat_clock_pct% · 합마다 그때의 입력 ([F]·[Space]는 한 번 · [G]는 누르는 동안)
func _fight_3d(delta: float) -> void:
	var round_sec: float = Data.cfg_float("sec_per_min") / float(speed) * 100.0 / float(maxi(1, Data.cfg_int("combat_clock_pct"))) / float(Combat.rounds_per_min())
	_round_acc += delta
	var n: int = 0
	while _round_acc >= round_sec and n < MAX_STEPS_PER_FRAME and sim.combat.active():
		_round_acc -= round_sec
		n += 1
		var choice: String = combat_pending
		if choice == "":
			choice = "guard" if Input.is_action_pressed("guard") else "idle"
		combat_pending = ""
		sim.phil_combat(choice)
		_after_round()
	if not sim.combat.active():
		_round_acc = 0.0


## 3D 키 — 다음 합에 쓸 입력
func combat_key(choice: String) -> void:
	if sim != null and sim.combat.active() and overlay == "" and not list_open:
		combat_pending = choice


func press_act(id: String, target: String) -> void:
	_result(sim.phil_act(id, target), str(Data.row("player_action", id).get("name", id)))


func set_speed(s: int) -> void:
	var frac: float = minute_frac()
	speed = s
	if s > 0:
		_run_speed = s
	_acc = frac * _per_min()  # 속도를 바꿔도 분 안 진행률은 그대로 (3D 위치가 튀지 않게)
	refresh()


## 입력 결과 — "" = 됨 · turn_back·회색은 혼잣말로 보임 · 그 밖은 거절 이유를 회색 글씨로
func _result(r: String, what: String) -> void:
	if r == "" and mode_3d and list_open:
		list_open = false  # 목록에서 행동을 함 → 닫고 시간이 다시 흐름
	_collect()
	if r != "" and r != "turn_back" and r != "회색":
		_say("(%s — %s)" % [what, r], Color(0.6, 0.6, 0.6))
	_check_overlay()
	refresh()


# ── 기록 ──

func _collect() -> void:
	while _barks_seen < sim.barks.size():
		var b: String = sim.barks[_barks_seen]
		_barks_seen += 1
		var text: String = b.get_slice(" — ", 1)
		_say("💭 " + (text if text != "" else b), Color(0.75, 0.85, 1.0))
	while _talks_seen < sim.talks.size():
		var t: String = sim.talks[_talks_seen]
		_talks_seen += 1
		if t.contains(" 대화 끝 "):
			_say("💬 " + t.substr(6), Color(0.6, 0.6, 0.6))
	while _reacts_seen < sim.trade.reacts.size():
		var rc: String = sim.trade.reacts[_reacts_seen]
		_reacts_seen += 1
		_say("❗ %s: %s" % [PlayNames.person(rc.get_slice(" ", 1)), rc.get_slice(" — ", 1)], Color(1.0, 0.65, 0.45))  # 내장 반응 bark (ST8·WT7·WT11)
	while _bubbles_seen < sim.overhear.bubbles.size():
		var bb: Dictionary = sim.overhear.bubbles[_bubbles_seen]
		_bubbles_seen += 1
		_say("🗨 %s: %s" % [PlayNames.person(str(bb["who"])), bb["text"]], Color(0.65, 0.75, 0.65) if bool(bb["secret"]) else Color(0.8, 0.9, 0.8))  # 말풍선 (7.2)
	while _combat_seen < sim.combat.lines.size():
		var cl: String = sim.combat.lines[_combat_seen]
		_combat_seen += 1
		if cl.contains("−") or not cl.contains(" 합 "):
			for w: String in cl.split(" "):
				if Data.row("character", w).has("id"):
					cl = cl.replace(" %s " % w, " %s " % PlayNames.person(w))  # 기록은 id — 화면은 이름
			_say("⚔ " + cl, Color(1.0, 0.55, 0.45))  # 피해가 난 합과 끝만 (빈 합은 생략)
	while _notes_seen < sim.trade.notes.size():
		_say("💭 " + sim.trade.notes[_notes_seen].get_slice(" — ", 1), Color(0.75, 0.85, 1.0))  # 성장 한도 힌트 (GR2·GR4)
		_notes_seen += 1
	if not sim.phil.moving and sim.phil.place != _last_place:
		_last_place = sim.phil.place
		_say("%s 📍 %s" % [Sim.clock(sim.now), PlayNames.place(_last_place)], Color(0.85, 0.85, 0.85))


func _say(text: String, color: Color = Color(0.9, 0.9, 0.9)) -> void:
	said.append(text)
	if _log == null:
		return
	_log.push_color(color)
	_log.add_text(text + "\n")
	_log.pop()


# ── 덮는 창 ──

func _open_panel() -> void:
	overlay = "cut" if sim.cut != null else "talk"
	_cover.visible = true
	_panel_box.visible = true
	panel.visible = true
	_day_box.visible = false
	panel.open(sim)


func _on_panel_closed() -> void:
	if ending_active:
		overlay = ""
		_next_ending_cut()  # 엔딩 아침 — 다음 컷신 또는 크레디트 (ED5)
		return
	overlay = ""
	_cover.visible = false
	_panel_box.visible = false
	_collect()
	if not _check_overlay():  # 컷신 뒤 곧바로 대화가 이어질 수 있음
		skip_blocked_time()
		if _save_pending:
			save_now()  # 미뤘던 자동 저장 (SV5)
		if _reopen_trade != "" and overlay == "":
			var npc: String = _reopen_trade
			_reopen_trade = ""
			var n: Dictionary = sim.trade.negotiated
			if not n.is_empty():
				_say("(협상 %s)" % ("성공" if bool(n["ok"]) else "실패"), Color(0.6, 0.6, 0.6))
			open_trade(npc)  # 성공이면 상점 칸이 열린 채 · 실패면 개인 거래로 (SH10)
	refresh()


## 필이 아무것도 할 수 없는 시간은 한 번에 경과 — 1분 처리를 그 자리에서 돌림 (처리 횟수·순서는 그대로라 하루 결과는 같고 시계만 넘어감)
##  - 대화를 마친 뒤 대화 분 수만큼 (system 7.6 "마치면 그만큼 한 번에 경과")
##  - 봉인된 차 안 (VH3 — 차가 마을 밖으로 나감 · 중계차 12:30 → 18:00 복귀 컷신까지)
##  - 잠 (SL4 — 고른 깰 시각까지 · 침대 주인·깨우는 사건으로 일찍 깨면 거기서 멈춤)
## 다른 창(대화·컷신)이 뜨거나 하루가 끝나면 멈춤 (2026-12-18 사용자 발견: 전에는 평소 속도로 흘렀음)
func skip_blocked_time() -> void:
	var guard: int = 0
	while (sim.phil.talk_until > sim.now or phil_sealed() or sim.phil.sleeping or _overhearing()) and overlay == "" and not day_over and guard < Sim.DAY_LENGTH:
		guard += 1
		if sim.phil_wake_due():  # 고른 시각 = 깨어 있는 첫 분 — Sim이 그 분 처리 맨 앞에서 하는 깨우기와 같은 기록 (화면 시계가 고른 시각에 멈춤)
			break
		if not advance():
			break
	_acc = 0.0


## 그래픽 노블에서 나온 뒤 읽은 만큼 엿듣는 중 (7.2 — 한 번에 경과)
func _overhearing() -> bool:
	return sim.phil.action == "overhear" and sim.phil.busy_until > sim.now


## 필이 봉인된 장소(떠난 차) 안에 있는가 (VH3)
func phil_sealed() -> bool:
	return sim != null and not sim.phil.moving and str(sim.world.doors.get(sim.phil.place, "open")) == "sealed"


func _end_day() -> void:
	day_over = true
	last_end = game.finish_day(sim)
	overlay = "day_end"
	_cover.visible = true
	_panel_box.visible = true
	panel.visible = false
	_day_box.visible = true
	_clear_day_box()
	_say("── 하루 끝: %s ──" % end_words(str(last_end["reason"])), Color(0.7, 0.8, 1.0))
	save_now(true)  # 다음 루프 06:00부터 (② 없음)
	_start_end_fx()
	refresh()


## 끝 방식 한 줄
static func end_words(reason: String) -> String:
	return {"slept": "잠든 채 아침이 옴", "stayed_up": "깨어 있는 채 아침이 옴", "passed_out": "쓰러진 채 아침이 옴",
		"suicide": "스스로 끝냄 — 화면이 끊기고 아침이 옴", "died": "죽음 — 화면이 끊기고 아침이 옴"}.get(reason, reason)


# ── 하루 끝 연출 (WK1·WK2 · LE2 · G6f-1) — 끝 효과 → 시계 05:59 → 06:00 → 요약(또는 엔딩 ED5) ──

const END_FX: Dictionary = {
	"stayed_up": [0.15, "— 툭. 화면이 갑자기 끊긴다. 　♪ (라디오 음악)"],
	"slept": [1.6, "조용히 어두워진다……"],
	"passed_out": [2.2, "눈앞이 흐려지며 어두워진다……"],
	"died": [0.15, "— 화면이 끊기고, 소리만 남는다."],
	"suicide": [0.15, "— 화면이 끊기고, 소리만 남는다."],
}
const CLOCK_SEC: float = 1.6


func _start_end_fx() -> void:
	var reason: String = str(last_end.get("reason", "slept"))
	end_fx_stage = 0
	_end_fx_t = 0.0
	end_caption = str(END_FX.get(reason, END_FX["slept"])[1])
	var cap: Label = Label.new()
	cap.name = "EndFx"
	cap.add_theme_font_size_override("font_size", 22)
	cap.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	cap.text = end_caption
	_day_box.add_child(cap)
	var clock: Label = Label.new()
	clock.name = "EndClock"
	clock.add_theme_font_size_override("font_size", 40)
	_day_box.add_child(clock)
	_end_fx_step(0.0)


func _end_fx_step(delta: float) -> void:
	_end_fx_t += delta
	var dur: float = float(END_FX.get(str(last_end.get("reason", "slept")), END_FX["slept"])[0])
	var clock: Label = _day_box.get_node_or_null("EndClock")
	if end_fx_stage == 0:
		_cover.color = Color(0, 0, 0, lerpf(0.55, 1.0, clampf(_end_fx_t / dur, 0.0, 1.0)))
		if _end_fx_t >= dur:
			end_fx_stage = 1
			_end_fx_t = 0.0
	if end_fx_stage == 1:
		_cover.color = Color(0, 0, 0, 1.0)
		if clock != null:
			clock.text = "🕰 " + ("05:59" if _end_fx_t < CLOCK_SEC * 0.6 else "06:00")  # WK1 시계 장면 (로직 시간 밖)
		if _end_fx_t >= CLOCK_SEC:
			finish_end_fx()


## 연출 끝 (시험은 바로 부름) → 엔딩이면 라디오·컷신, 아니면 요약
func finish_end_fx() -> void:
	if end_fx_stage < 0:
		return
	end_fx_stage = -1
	_cover.color = Color(0, 0, 0, 0.55)
	var ending: String = str(last_end.get("ending", ""))
	if ending != "":
		ending_active = true
		_ending_queue = ["end_radio", str(Data.row("ending", ending).get("cutscene", ""))]
		_next_ending_cut()
	else:
		_show_day_summary()


func _show_day_summary() -> void:
	_clear_day_box()
	var head: Label = Label.new()
	head.add_theme_font_size_override("font_size", 24)
	head.text = "하루 끝 — 루프 %d" % (game.loop - 1)
	_day_box.add_child(head)
	var lines: PackedStringArray = [end_words(str(last_end["reason"])), "레일 단계 %s → %s" % [str(sim.stage_at_start), str(game.mem.get("rail_stage", "?"))]]
	var body: Label = Label.new()
	body.text = "\n".join(lines)
	_day_box.add_child(body)
	var b: Button = Button.new()
	b.text = "다음 날 ▶"
	b.pressed.connect(next_day)
	_day_box.add_child(b)
	refresh()


## 엔딩 아침 (ED5) — end_radio(그림 없는 컷신) → 엔딩 컷신 → 크레디트 · 컷신은 끝난 하루의 상태로 판정 (CH9 기억 갈래)
func _next_ending_cut() -> void:
	while not _ending_queue.is_empty():
		var id: String = _ending_queue[0]
		_ending_queue.remove_at(0)
		if id != "" and not Data.cutscene(id).is_empty():
			sim.cut = DialogueRunner.new(sim, id, "", true)
			_open_panel()
			return
	_show_credits()


## 크레디트 (임시 글 — 이름은 나중에) → [이어서 놀기] 다음 루프 06:00 (ED6) · [처음부터] 타이틀 프로필 화면
func _show_credits() -> void:
	ending_active = false
	overlay = "day_end"
	_cover.visible = true
	_panel_box.visible = true
	panel.visible = false
	_day_box.visible = true
	_clear_day_box()
	var ending: String = str(last_end.get("ending", ""))
	var name: String = str(Data.row("ending", ending).get("name", ""))
	for t: Array in [["— 끝 —", 36], [name if name != "" else "엔딩 " + ending, 24], ["", 12], ["크레디트 (임시 — 이름은 나중에)", 16], ["펑서토니", 20]]:
		var l: Label = Label.new()
		l.text = str(t[0])
		l.add_theme_font_size_override("font_size", int(t[1]))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_day_box.add_child(l)
	var go: Button = Button.new()
	go.name = "Continue"
	go.text = "이어서 놀기 ▶"
	go.pressed.connect(next_day)
	_day_box.add_child(go)
	var again: Button = Button.new()
	again.name = "Restart"
	again.text = "처음부터"
	again.pressed.connect(func() -> void:
		SaveStore.open_profiles = true
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	_day_box.add_child(again)
	_say("── 엔딩: %s ──" % (name if name != "" else ending), Color(1.0, 0.9, 0.5))
	refresh()


func _clear_day_box() -> void:
	for c: Node in _day_box.get_children():
		_day_box.remove_child(c)
		c.queue_free()


func next_day() -> void:
	end_fx_stage = -1
	ending_active = false
	_ending_queue.clear()
	_cover.color = Color(0, 0, 0, 0.55)
	overlay = ""
	_cover.visible = false
	_panel_box.visible = false
	_start_day()
	_check_overlay()
	save_now()  # 06:00 자동 저장 (SV1)
	refresh()


# ── 화면 갱신 ──

func refresh() -> void:
	if sim == null or _clock == null:
		return
	_clock.text = Sim.clock(mini(sim.now, sim.day_end))
	_loop_label.text = "루프 %d" % game.loop if not day_over else "루프 %d 끝" % (game.loop - 1)
	_set_badge("list", "⏸ 목록 — 시간 멈춤" if mode_3d and list_open and not day_over else "")
	_set_badge("bot", "🤖 봇 조종 (%s)" % debug_bot.kind if debug_bot != null else "")
	_set_badge("debug", "🛠 디버그 세션 — 저장 안 함" if debug_mode else "")
	for i: int in _speed_btns.size():
		_speed_btns[i].button_pressed = SPEEDS[i] == speed
	var o: Dictionary = sim.phil_options()
	var focus: PackedStringArray = o["focus"]
	_focus_bar.visible = not focus.is_empty()
	if _focus_bar.visible:
		_focus_bar.text = "🎯 지금 할 일 — %s%s" % [_focus_words(focus), "  (시간이 멈춤)" if sim.rail.focus_waiting() else ""]
	_hint_label.text = "💭 " + str(o["hint"]) if str(o["hint"]) != "" else ""
	_hint_label.visible = _hint_label.text != ""
	var people: PackedStringArray = o["people"]
	var names: PackedStringArray = []
	for p: String in people:
		names.append(PlayNames.person(p))
	_place_label.text = "📍 %s%s" % [PlayNames.place(sim.phil.place), "" if names.is_empty() else "   ·   곁에: " + ", ".join(names)]
	_status_label.text = _status()
	focus_buttons.clear()
	_fill_moves(o)
	_fill_people(people, focus)
	_fill_acts(o, focus)
	_fill_things(o)
	if mode_3d:
		_moves.visible = false
		_people.visible = _people.visible and list_open
		_acts.visible = list_open
		_things.visible = _things.visible and list_open
	if debug_bot != null:
		for c: Control in [_moves, _people, _acts, _things]:
			c.visible = false  # 봇 조종 중 — 필 입력 잠금 (G6i)
	if debug_panel != null:
		debug_panel.refresh()
	if OS.is_debug_build():
		_warn_overflow.call_deferred()


func _status() -> String:
	var p: ActorState = sim.phil
	if p.moving:
		return "🚶 %s(으)로 걷는 중 %d%%%s" % [PlayNames.place(p.leg_to()), p.progress(sim.now), " (자동)" if p.action in ["auto", "hurry"] else ""]
	match p.action:
		"wait":
			return "🪑 기다리는 중 ~%s" % Sim.clock(p.busy_until)
		"sleep":
			return "💤 자는 중 ~%s" % Sim.clock(p.busy_until)
		"act", "execute":
			return "✋ 행동 중 ~%s" % Sim.clock(p.busy_until)
		"overhear":
			return "👂 엿듣는 중 ~%s" % Sim.clock(p.busy_until)
	if p.mirror_of != "":
		return "🚶 %s을(를) 따라가는 중" % PlayNames.person(p.mirror_of)
	return ""


func _focus_words(focus: PackedStringArray) -> String:
	var out: PackedStringArray = []
	for f: String in focus:
		if f == "bookmark_save":
			out.append("책갈피에 저장")
		elif f == "bookmark_load":
			out.append("책갈피 불러오기")
		elif f == "wait":
			out.append("기다리기")
		elif f.begins_with("sleep"):
			out.append("잠자기")
		elif f.begins_with("talk:"):
			out.append("%s에게 말 걸기" % PlayNames.person(f.substr(5)))
		elif f.begins_with("act:"):
			out.append(str(Data.row("player_action", f.substr(4)).get("name", f.substr(4))))
		else:
			out.append(f)
	return " · ".join(out)


func _fill_moves(o: Dictionary) -> void:
	_clear(_moves)
	_moves.add_child(_tag("갈 곳"))
	var locked: bool = sim.phil.moving or str(o["block"]) != "" or str(o["move_block"]).begins_with("자동")
	for m: Dictionary in o["moves"]:
		var dest: String = str(m["place"])
		var b: Button = _btn(_moves, "%s (%d분)" % [PlayNames.place(dest), int(m["minutes"])], func() -> void: press_move(dest))
		b.disabled = locked


func _fill_people(people: PackedStringArray, focus: PackedStringArray) -> void:
	_clear(_people)
	_people.visible = not people.is_empty()
	_people.add_child(_tag("사람"))
	var strikes: Array[Dictionary] = sim.phil_strikes() if focus.is_empty() else ([] as Array[Dictionary])
	var ovs: Array[Dictionary] = sim.overhear.targets() if focus.is_empty() and not sim.combat.active() else ([] as Array[Dictionary])
	for p: String in people:
		var id: String = p
		var b: Button = _btn(_people, "💬 " + PlayNames.person(id), func() -> void: press_talk(id))
		var off: bool = sim.phil_block() != "" or sim.phil.moving or sim.combat.active()  # 전투 중 말 걸기·거래 금지 (CB2)
		b.disabled = off
		_mark(b, focus.has("talk:" + id))
		if str(Data.row("character", id).get("kind", "")) == "npc" and focus.is_empty():
			_btn(_people, "💰 거래", func() -> void: open_trade(id)).disabled = off  # XC1 내장 인터랙션 (순위 말 걸기 > 거래 > 훔치기)
			_btn(_people, "🕶 훔치기", func() -> void: open_steal(id)).disabled = off
		for ov: Dictionary in ovs:
			if str(ov["owner"]) != id:
				continue
			var faces: PackedStringArray = []
			for m: String in ov["members"]:
				faces.append("%s%s" % ["🔴" if bool(ov["judge"][m]) else "🟢", PlayNames.person(m)])  # OH5 — 빨강이어도 들어갈 수 있음
			var ob: Button = _btn(_people, "👂 엿듣기 %s" % " ".join(faces), func() -> void: press_overhear(id))
			ob.set_meta("overhear", id)
		for st: Dictionary in strikes:
			if str(st["target"]) != id:
				continue
			var sid: String = str(st["id"])
			var sb: Button = _btn(_people, "%s %s" % ["👊" if sid == "punch" else "✋", st["name"]], func() -> void: press_strike(sid, id))
			sb.disabled = sim.phil_block() != "" or sim.phil.moving or (sim.combat.active() and sim.combat.foe != id)
			sb.set_meta("strike", sid)
			sb.set_meta("target", id)


func _fill_acts(o: Dictionary, focus: PackedStringArray) -> void:
	_clear(_acts)
	_acts.add_child(_tag("행동"))
	var p: ActorState = sim.phil
	var blocked: bool = str(o["block"]) != "" or p.moving
	combat_buttons.clear()
	if sim.combat.active():
		_fill_fight()
		return  # 전투 중에는 전투 버튼만 (기다리기·잠·행동 금지)
	# 기다리기 (G4b 결정 5)
	var wait: int = int(o["wait"])
	if wait != -1:
		if not bool(o["seat"]):
			var nb: Button = _btn(_acts, "🪑 기다리기 (앉을 곳 없음)", func() -> void: pass)
			nb.disabled = true
		elif wait >= 0:
			var far: bool = not seat_near and not focus.has("wait")
			_mark(_btn(_acts, "🪑 %s까지 기다리기%s" % [Sim.clock(wait), " (의자 가까이)" if far else ""], func() -> void: press_wait(wait)), focus.has("wait")).disabled = blocked or far
		else:
			for m: int in [10, 30, 60]:
				var until: int = sim.now + m
				_btn(_acts, "🪑 +%s%s" % ["%d분" % m if m < 60 else "1시간", "" if seat_near else " (의자 가까이)"], func() -> void: press_wait(until)).disabled = blocked or not seat_near
	elif focus.has("wait"):
		pass
	# 잠 (SL3 — 버튼 하나 → 시간 창 · 2026-12-18 결정: [일어나기] 없음 · 잠은 한 번에 경과)
	if not p.sleeping:
		var choices: PackedInt32Array = o["sleep_choices"]
		var bed_ok: bool = sim.eval.test(str(Data.row("player_action", "sleep").get("cond_x", "")), "phil", "", "player_action:sleep cond")
		var want: bool = false
		for f: String in focus:
			want = want or f.begins_with("sleep")
		if not choices.is_empty() and bed_ok:
			var far_bed: bool = not bed_near and not want
			_mark(_btn(_acts, "💤 잠자기…" + (" (침대 가까이)" if far_bed else ""), func() -> void: open_sleep_window()), want).disabled = blocked or far_bed
	# 책갈피 집중 모드 (단계 5·6 — 누르면 책갈피 창 · BM12)
	for f: String in ["bookmark_save", "bookmark_load"]:
		if focus.has(f):
			_mark(_btn(_acts, "📖 " + ("책갈피에 저장" if f == "bookmark_save" else "책갈피 불러오기"), func() -> void: open_bookmarks()), true)
	# 상호작용 행동 (G4b 결정 4)
	for a: Dictionary in sim.phil_actions():
		var id: String = str(a["id"])
		var t: String = str(a["target"])
		var label: String = str(a["name"])
		if t != "" and t != sim.phil.place:
			label += " → " + PlayNames.target(t)
		if int(a["minutes"]) > 0:
			label += " (%d분)" % int(a["minutes"])
		var gray: bool = str(a["gray"]) != ""
		var b: Button = _btn(_acts, ("🔒 " if gray else "✋ ") + label, func() -> void: press_act(id, t))
		b.disabled = blocked
		if gray:
			b.modulate = Color(0.65, 0.65, 0.65)
		_mark(b, focus.has("act:" + id))
	# 스스로 고르는 끝 (SD · 원형 메뉴는 G6f — 지금은 행동 줄 끝 + 확인 창)
	if focus.is_empty() and not sim.combat.active():
		for e: Dictionary in sim.phil_end_options():
			var eid: String = str(e["id"])
			var eb: Button = _btn(_acts, "⚠ " + str(e["name"]), func() -> void: open_end(eid))
			eb.disabled = blocked
			eb.modulate = Color(1.0, 0.7, 0.7)


## 전투 창 (CB3·G6d ⭐3) — 체력 바 + [공격]·[방어]·[피하기]·[가만히] · 이번 분의 남은 합
func _fill_fight() -> void:
	var c: Combat = sim.combat
	var head: Label = Label.new()
	head.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	head.text = "⚔ %s와(과) 싸우는 중   필 %s   %s %s   (이번 분 %d/%d합)" % [PlayNames.person(c.foe), hp_bar("phil"), PlayNames.person(c.foe), hp_bar(c.foe), c.round_in_min, Combat.rounds_per_min()]
	_acts.add_child(head)
	if mode_3d:
		return  # 3D는 키로 ([F]·[G]·[Space]) — 체력 바는 머리 위
	for pair: Array in [["attack", "👊 공격"], ["guard", "🛡 방어"], ["dodge", "💨 피하기"], ["idle", "… 가만히"]]:
		var ch: String = pair[0]
		combat_buttons[ch] = _btn(_acts, pair[1], func() -> void: press_combat(ch))


## 체력 바 "████░░░░░░ 40" (CB5 · 최대 = stat 시트 max)
func hp_bar(who: String) -> String:
	var hp: int = sim.stat(who, "health")
	var mx: int = maxi(1, int(Data.row("stat", "health").get("max", 100)))
	var n: int = clampi(int(ceil(10.0 * hp / mx)), 0, 10)
	return "%s%s %d" % ["█".repeat(n), "░".repeat(10 - n), hp]


## 집중 모드에서 허용된 버튼 — 강조하고 목록에 넣음 (나머지 버튼은 눌러도 거절 문구, G4b 결정 7)
func _mark(b: Button, on: bool) -> Button:
	if on:
		b.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		b.text = "🎯 " + b.text
		focus_buttons.append(b)
		_fit_button(b)
	return b


# ── 화면 만들기 (컨테이너 배치 — 창 크기가 바뀌어도 맞게, G4b 결정 9) ──

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_info_bg = bg
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.clip_contents = true  # 칸 밖으로 그리지 않음 — 넘치는 것은 줄바꿈으로 (경고로 잡음)
	_info_margin = margin
	if mode_3d:
		# 3D 위 — 왼쪽 반투명 정보 칸만, 나머지는 마우스가 3D로 (휠 확대) · 폭은 _layout이 정함
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.color = Color(0.06, 0.07, 0.09, 0.88)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.anchor_right = 0.0
		margin.anchor_right = 0.0
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(PANEL_PAD))
	margin.add_theme_constant_override("margin_top", 6)
	add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	_info_box = box

	# 상단 줄 — 화면 전체 폭 · 넘치면 둘째 줄로 (높이만 늘고 정보 칸이 그 아래에서 시작)
	_top_bg = ColorRect.new()
	_top_bg.color = Color(0.06, 0.07, 0.09, 0.78) if mode_3d else Color(0, 0, 0, 0)
	_top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bg.anchor_right = 1.0
	add_child(_top_bg)
	_top = HFlowContainer.new()
	_top.anchor_right = 1.0
	_top.offset_left = PANEL_PAD
	_top.offset_right = -PANEL_PAD
	_top.offset_top = 8
	_top.add_theme_constant_override("h_separation", 6)
	_top.add_theme_constant_override("v_separation", 4)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)
	var top: HFlowContainer = _top
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 32)
	top.add_child(_clock)
	_loop_label = Label.new()
	_loop_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_loop_label)
	for k: String in ["list", "bot", "debug"]:
		top.add_child(_new_badge(k))
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	for t: Array in [["bag", "🎒 소지품"], ["bookmarks", "📖 책갈피"], ["journal", "📔 일지"], ["stats", "📊 스탯"], ["menu", "☰ 메뉴"]]:
		var tab: String = t[0]
		_key_btns.append([_btn(top, "", func() -> void: open_menu("" if tab == "menu" else tab)), str(t[1]), tab])
	_relabel()
	for s: int in SPEEDS:
		var sp: int = s
		var b: Button = _btn(top, "⏸" if s == 0 else "×%d" % s, func() -> void: set_speed(sp))
		b.toggle_mode = true
		_speed_btns.append(b)
	_top.resized.connect(_layout)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()

	_focus_bar = Label.new()
	_focus_bar.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	_focus_bar.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_focus_bar)
	_place_label = Label.new()
	_place_label.add_theme_font_size_override("font_size", 22)
	_place_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_place_label)
	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)
	_hint_label = Label.new()
	_hint_label.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint_label)
	_moves = HFlowContainer.new()
	box.add_child(_moves)
	_people = HFlowContainer.new()
	box.add_child(_people)
	_acts = HFlowContainer.new()
	box.add_child(_acts)
	_things = HFlowContainer.new()
	box.add_child(_things)
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.custom_minimum_size = Vector2(0, 120)
	_log.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_log)
	for line: String in said:
		_log.add_text(line + "\n")

	# 덮는 창 — 대화·컷신·하루 끝 (떠 있는 동안 시간이 멈춤)
	_cover = ColorRect.new()
	_cover.color = Color(0, 0, 0, 0.55)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.visible = false
	add_child(_cover)
	_panel_box = PanelContainer.new()
	_panel_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_box.anchor_left = 0.1
	_panel_box.anchor_right = 0.9
	_panel_box.anchor_top = 0.12
	_panel_box.anchor_bottom = 0.88
	_panel_box.visible = false
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.14, 0.17)
	style.set_corner_radius_all(6)
	_panel_box.add_theme_stylebox_override("panel", style)
	add_child(_panel_box)
	var inner: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, 20)
	_panel_box.add_child(inner)
	var stack: VBoxContainer = VBoxContainer.new()
	inner.add_child(stack)
	panel = TalkPanel.new()
	panel.closed.connect(_on_panel_closed)
	stack.add_child(panel)
	_day_box = VBoxContainer.new()
	_day_box.add_theme_constant_override("separation", 12)
	stack.add_child(_day_box)
	# 책갈피 창 — 대화 창 위에도 뜸 (BM9)
	_bm_cover = ColorRect.new()
	_bm_cover.color = Color(0, 0, 0, 0.5)
	_bm_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bm_cover.visible = false
	add_child(_bm_cover)
	var bm_panel: PanelContainer = PanelContainer.new()
	bm_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bm_panel.anchor_left = 0.15
	bm_panel.anchor_right = 0.85
	bm_panel.anchor_top = 0.25
	bm_panel.anchor_bottom = 0.75
	var bm_style: StyleBoxFlat = StyleBoxFlat.new()
	bm_style.bg_color = Color(0.12, 0.15, 0.2)
	bm_style.set_corner_radius_all(6)
	bm_panel.add_theme_stylebox_override("panel", bm_style)
	_bm_cover.add_child(bm_panel)
	var bm_margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		bm_margin.add_theme_constant_override("margin_" + side, 20)
	bm_panel.add_child(bm_margin)
	_bm_box = VBoxContainer.new()
	_bm_box.add_theme_constant_override("separation", 10)
	bm_margin.add_child(_bm_box)
	# 소지품·보관함 창 (PI2·BX7)
	_it_cover = ColorRect.new()
	_it_cover.color = Color(0, 0, 0, 0.5)
	_it_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_it_cover.visible = false
	add_child(_it_cover)
	var it_panel: PanelContainer = PanelContainer.new()
	it_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	it_panel.anchor_left = 0.1
	it_panel.anchor_right = 0.9
	it_panel.anchor_top = 0.12
	it_panel.anchor_bottom = 0.88
	var it_style: StyleBoxFlat = StyleBoxFlat.new()
	it_style.bg_color = Color(0.13, 0.13, 0.11)
	it_style.set_corner_radius_all(6)
	it_panel.add_theme_stylebox_override("panel", it_style)
	_it_cover.add_child(it_panel)
	var it_margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		it_margin.add_theme_constant_override("margin_" + side, 18)
	it_panel.add_child(it_margin)
	var it_scroll: ScrollContainer = ScrollContainer.new()
	it_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	it_margin.add_child(it_scroll)
	_it_box = VBoxContainer.new()
	_it_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_it_box.add_theme_constant_override("separation", 8)
	it_scroll.add_child(_it_box)


## 상단 버튼 글자에 지금 키 (설정에서 바꾸면 따라감)
func _relabel() -> void:
	for kb: Array in _key_btns:
		(kb[0] as Button).text = "%s [%s]" % [kb[1], Settings.key_name(kb[2])]


func _btn(parent: Control, text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	if parent in [_moves, _people, _acts, _things]:
		_fit_button(b)  # 정보 칸 버튼 — 칸보다 길면 버튼 안에서 줄바꿈
	return b


# ── 화면 배치 (고칠 점 1) — 상단 줄 높이·정보 칸 폭 · 글자는 자르지 않고 줄바꿈 ──

## 상단 줄 높이·화면 폭이 바뀔 때마다 — 정보 칸을 상단 줄 바로 아래 · 3D면 폭 400~520px
func _layout() -> void:
	if _top == null:
		return
	var w: float = get_viewport().get_visible_rect().size.x if mode_3d or size.x <= 0.0 else size.x  # 3D는 화면 폭 (CanvasLayer 아래라 자기 크기가 늦게 맞춰짐)
	top_h = _top.offset_top + _top.get_combined_minimum_size().y + 6.0
	_top_bg.offset_bottom = top_h
	_info_margin.offset_top = top_h
	if mode_3d:
		panel_w = clampf(w * PANEL_RATIO, PANEL_MIN, PANEL_MAX)
		_info_bg.offset_top = top_h
		_info_bg.offset_right = panel_w
		_info_margin.offset_right = panel_w
	else:
		panel_w = 0.0
	for c: Control in [_moves, _people, _acts, _things]:
		for b: Node in c.get_children():
			if b is Button:
				_fit_button(b as Button)
	layout_changed.emit()


## 정보 칸 안쪽 폭 (글자·버튼이 넘으면 안 되는 폭)
func info_width() -> float:
	var w: float = panel_w if mode_3d else (size.x if size.x > 0.0 else get_viewport_rect().size.x)
	return w - PANEL_PAD * 2.0


## 버튼 글자가 정보 칸보다 길면 버튼 안에서 줄바꿈 (자르지 않음 — 버튼이 두 줄 높이가 됨)
func _fit_button(b: Button) -> void:
	var avail: float = info_width()
	if avail <= 0.0:
		return
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.custom_minimum_size.x = 0.0
	var font: Font = b.get_theme_font("font")
	var fs: int = b.get_theme_font_size("font_size")
	var tw: float = font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0
	if tw > avail:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = avail


func _new_badge(key: String) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.25, 0.2, 0.08, 0.9) if key != "bot" else Color(0.1, 0.2, 0.3, 0.9)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.visible = false
	var l: Label = Label.new()
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5) if key != "bot" else Color(0.7, 0.9, 1.0))
	pc.add_child(l)
	_badges[key] = l
	return pc


func _set_badge(key: String, text: String) -> void:
	var l: Label = _badges.get(key)
	if l == null:
		return
	l.text = text
	(l.get_parent() as Control).visible = text != ""


## 상단 줄에 보이는 상태 배지 글자 (시험·확인용)
func badge_text() -> String:
	var out: PackedStringArray = PackedStringArray()
	for k: String in ["list", "bot", "debug"]:
		var l: Label = _badges.get(k)
		if l != null and (l.get_parent() as Control).visible:
			out.append(l.text)
	return " · ".join(out)


## 정보 칸 폭을 넘으려는 항목 (자르지 않으므로 넘으면 안 됨 — 줄바꿈을 빠뜨린 곳)
func overflow_items() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if _info_box == null:
		return out
	var avail: float = info_width() + 1.0
	for c: Node in _info_box.get_children():
		var cc: Control = c as Control
		if cc == null or not cc.visible:
			continue
		var kids: Array = cc.get_children() if cc is FlowContainer else [cc]
		for k: Node in kids:
			var kc: Control = k as Control
			if kc != null and kc.visible and kc.get_combined_minimum_size().x > avail:
				var t: String = str(kc.get("text")) if kc.get("text") != null else ""
				out.append("%s(%s) %d>%dpx" % [kc.get_class(), t.left(30), int(kc.get_combined_minimum_size().x), int(avail)])
	return out


## 디버그 빌드 — 넘치는 항목을 출력 창에 한 번씩 알림 (새 줄에 줄바꿈을 빠뜨렸을 때 바로 찾게)
func _warn_overflow() -> void:
	for item: String in overflow_items():
		var key: String = item.get_slice(" ", 0)
		if not _overflow_warned.has(key):
			_overflow_warned[key] = true
			push_warning("정보 칸 폭을 넘는 항목 — 줄바꿈을 켤 것: " + item)


func _tag(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text + "  "
	l.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6))
	return l


func _clear(c: Control) -> void:
	for n: Node in c.get_children():
		c.remove_child(n)
		n.queue_free()


# ── 책갈피 (6.4 BM · G6a-2) — 임시 창 [B] (일시정지 메뉴 탭은 G6f) ──

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if (event as InputEventKey).physical_keycode == KEY_F12 and OS.is_debug_build():
		toggle_debug()  # 게임 디버그 창 (G6i — 디버그 빌드에서만 · 키 바꾸기 대상 아님)
		return
	if event.is_action_pressed("menu"):
		if menu_tab() != "" or item_open != "":
			close_menu()  # 보관함·교환 창도 [Esc]로 닫힘
		else:
			open_menu()
		return
	for tab: String in ["bag", "bookmarks", "journal", "stats"]:
		if event.is_action_pressed(tab):
			if menu_tab() == tab:
				close_menu()
			elif item_open != "" and menu_tab() == "":
				if tab == "bag":
					close_items()  # 보관함·교환 창은 [I]로도 닫힘 (예전처럼)
			else:
				open_menu(tab)
			return


func _fit_bookmarks() -> void:
	var n: int = Data.cfg_int("bookmark_slots")
	while bookmarks.size() < n:
		bookmarks.append({})
	if bookmarks.size() > n:
		bookmarks.resize(n)


## 저장할 수 없는 이유 — "" = 됨 (BM11·BM12)
func bookmark_save_block() -> String:
	if sim == null or day_over or overlay in ["rewind", "day_end"]:
		return "지금은 안 됨"
	if not bool(sim.world.mem.get("bookmark_unlocked", false)):
		return "잠김 (BM12)"
	if sim.cut != null:
		return "컷신 중 (BM11)"
	if sim.phil.action == "execute":
		return "상황 행동 중 (BM11)"
	if sim.combat.active():
		return "싸우는 중"
	return ""


## 불러올 수 없는 이유 — "" = 됨 (BM10·BM12·BM13)
func bookmark_load_block(slot: int) -> String:
	if sim == null or day_over or overlay in ["rewind", "day_end"]:
		return "지금은 안 됨"
	if not bool(sim.world.mem.get("bookmark_unlocked", false)):
		return "잠김 (BM12)"
	var bm: Dictionary = bookmarks[slot] if slot < bookmarks.size() else {}
	if bm.is_empty():
		return "빈 칸"
	if not Bookmarks.usable(bm):
		return "기억이 흐려짐 (BM13)"
	if sim.rail.is_on() and not sim.rail.focus_list().has("bookmark_load"):
		return "지금은 불러올 수 없음 (FO6)"
	return ""


func bookmark_save(slot: int) -> String:
	var why: String = bookmark_save_block()
	if why != "":
		return why
	sim.bookmark_save()
	bookmarks[slot] = Bookmarks.make(sim, day_game0, true)
	_write_bookmarks()
	_say("📖 책갈피 %d — %s" % [slot + 1, Bookmarks.label(bookmarks[slot])], Color(0.7, 0.9, 1.0))
	if bookmark_open:
		open_bookmarks()
	return ""


func bookmark_erase(slot: int) -> void:
	bookmarks[slot] = {}
	_write_bookmarks()
	if bookmark_open:
		open_bookmarks()


## 불러오기 (BM1·BM6) — 이 루프는 rewound로 끝 → 책갈피 순간까지 재현 → 되감기 연출 → 그 순간에서 조작
func bookmark_load(slot: int) -> String:
	var why: String = bookmark_load_block(slot)
	if why != "":
		return why
	close_bookmarks()
	if overlay in ["talk", "cut"]:
		_cover.visible = false
		_panel_box.visible = false
		overlay = ""
	var bm: Dictionary = bookmarks[slot]
	var res: Dictionary = Bookmarks.rewind(game, sim, bm, debug_bot.act if debug_bot != null else Callable(), debug_bot.choose if debug_bot != null else Callable())
	sim = res["sim"]
	sim.talk_auto = false
	last_end = res["end"]
	day_game0 = (bm["game0"] as Dictionary).duplicate(true)
	day_over = false
	load_notes = res["notes"]
	_barks_seen = sim.barks.size()
	_talks_seen = sim.talks.size()
	_last_place = sim.phil.place
	_last_save_min = sim.now
	_acc = 0.0
	_say("── ⏪ 되감기 · 루프 %d · %s · %s ──" % [game.loop, Sim.clock(sim.now), PlayNames.place(sim.phil.place)], Color(0.7, 0.8, 1.0))
	for n: String in load_notes:
		_say("⚠ " + n, Color(1.0, 0.7, 0.4))
	if not load_notes.is_empty():
		push_error("책갈피 불러오기: " + " · ".join(load_notes))
	rewound.emit()
	_start_montage()
	save_now()
	return ""


signal rewound  # 3D가 필을 새 자리에 세움


func _write_bookmarks() -> void:
	if profile < 0:
		return
	var d: Dictionary = SaveStore.read(profile)
	if d.is_empty():
		save_now(true)
		return
	d["bookmarks"] = bookmarks.duplicate(true)
	SaveStore.write(profile, d)


func open_bookmarks() -> void:
	if sim == null:
		return
	bookmark_open = true
	_bm_cover.visible = true
	for c: Node in _bm_box.get_children():
		_bm_box.remove_child(c)
		c.queue_free()
	bookmark_buttons.clear()
	var head: Label = Label.new()
	head.add_theme_font_size_override("font_size", 22)
	head.text = "📖 책갈피"
	_bm_box.add_child(head)
	var save_why: String = bookmark_save_block()
	if save_why != "":
		var l: Label = Label.new()
		l.text = "저장할 수 없음 — " + save_why
		l.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		_bm_box.add_child(l)
	var focus: PackedStringArray = sim.rail.focus_list()
	for i: int in bookmarks.size():
		var slot: int = i
		var row: HBoxContainer = HBoxContainer.new()
		var name_label: Label = Label.new()
		name_label.text = "%d. %s" % [i + 1, Bookmarks.label(bookmarks[i])]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var sb: Button = _btn(row, "저장" if (bookmarks[i] as Dictionary).is_empty() else "덮어쓰기", func() -> void: bookmark_save(slot))
		sb.disabled = save_why != ""
		if focus.has("bookmark_save") and save_why == "":
			sb.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		var load_why: String = bookmark_load_block(i)
		var lb: Button = _btn(row, "불러오기", func() -> void: bookmark_load(slot))
		lb.disabled = load_why != ""
		lb.tooltip_text = load_why
		if focus.has("bookmark_load") and load_why == "":
			lb.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		var eb: Button = _btn(row, "지우기", func() -> void: bookmark_erase(slot))
		eb.disabled = (bookmarks[i] as Dictionary).is_empty()
		bookmark_buttons["save%d" % i] = sb
		bookmark_buttons["load%d" % i] = lb
		bookmark_buttons["erase%d" % i] = eb
		_bm_box.add_child(row)
	_menu_bar(_bm_box)
	_menu_foot(_bm_box)
	refresh()


func close_bookmarks() -> void:
	bookmark_open = false
	if _bm_cover != null:
		_bm_cover.visible = false
	refresh()


## 되감기 연출 (BM6 · G6a ⭐5 — 그림 없이) — 되감기 → 기상 혼잣말(mo001_wake rewound 줄) → 시계가 bookmark_montage_sec초 동안 06:00 → 그 순간
func _start_montage() -> void:
	overlay = "rewind"
	_montage_t = 0.0
	_cover.visible = true
	_panel_box.visible = true
	panel.visible = false
	_day_box.visible = true
	_clear_day_box()
	var head: Label = Label.new()
	head.add_theme_font_size_override("font_size", 24)
	head.text = "⏪ 되감기 — 루프 %d 끝" % (game.loop - 1)
	_day_box.add_child(head)
	var wake: Label = Label.new()
	wake.text = "필: " + _wake_line()
	_day_box.add_child(wake)
	var clock: Label = Label.new()
	clock.name = "MontageClock"
	clock.add_theme_font_size_override("font_size", 32)
	_day_box.add_child(clock)
	var note: Label = Label.new()
	note.text = "기억을 따라 같은 하루를 보낸다……"
	note.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	_day_box.add_child(note)
	var mem: Label = Label.new()  # 몽타주 — 재현한 구간의 일지 줄이 시계와 함께 지나감 (G6a ⭐5 · JN15)
	mem.name = "MontageJournal"
	mem.add_theme_color_override("font_color", Color(0.85, 0.85, 0.75))
	_day_box.add_child(mem)
	_montage_step(0.0)


func _wake_line() -> String:
	if Data.has_dialogue("mo001_wake"):
		for r: Dictionary in Data.dialogue("mo001_wake"):
			if str(r.get("cond", "")).contains("rewound"):
				return str(r.get("text", ""))
	return "……다시, 그 순간으로."


func _montage_step(delta: float) -> void:
	_montage_t += delta
	var total: float = maxf(0.01, Data.cfg_float("bookmark_montage_sec"))
	var t: float = clampf(_montage_t / total, 0.0, 1.0)
	var c: Label = _day_box.get_node_or_null("MontageClock")
	var at: int = int(lerpf(float(sim.day_start), float(sim.now), t))
	if c != null:
		c.text = "🕰 " + Sim.clock(at)
	var mj: Label = _day_box.get_node_or_null("MontageJournal")
	if mj != null:
		var shown: PackedStringArray = []
		for j: Dictionary in sim.journal_replayed:
			if int(j["time"]) <= at:
				shown.append("%s  %s" % [Sim.clock(int(j["time"])), j["text"]])
		mj.text = "\n".join(shown.slice(maxi(0, shown.size() - 5)))
	if t >= 1.0:
		finish_montage()


func finish_montage() -> void:
	if overlay != "rewind":
		return
	overlay = ""
	_montage_t = -1.0
	_cover.visible = false
	_panel_box.visible = false
	_day_box.visible = false
	_check_overlay()  # 대화 중 책갈피면 그 메뉴에서 (BM9)
	refresh()


# ── 아이템 (5.4 · G6b-2) — "놓인 것" 줄 · 소지품 창 [I] (PI2) · 보관함 창 (BX7 · 교환 화면 뼈대 — 거래·훔치기는 G6c) ──

## 놓인 것 — 이 장소 바닥 아이템 [줍기] (PI1) · 손 닿는 보관함 [열기] (BX7)
func _fill_things(o: Dictionary) -> void:
	_clear(_things)
	_things.add_child(_tag("놓인 것"))
	var blocked: bool = str(o["block"]) != "" or sim.phil.moving
	var ground: Dictionary = sim.items.on_ground(sim.phil.place)
	for it: Variant in ground:
		var item: String = str(it)
		var n: int = int(ground[it])
		_btn(_things, "✋ 줍기 — %s%s" % [PlayNames.target(item), "" if n == 1 else " ×%d" % n], func() -> void: press_pickup(item)).disabled = blocked
	var boxes: PackedStringArray = near_boxes()
	for box: String in boxes:
		var b: String = box
		var lock: String = "🔒 " if sim.world.doors.get(box, "open") != "open" else "🗄 "
		_btn(_things, lock + PlayNames.target(box) + " 열기", func() -> void: open_box(b)).disabled = blocked
	_things.visible = not ground.is_empty() or not boxes.is_empty()


## 손 닿는 보관함 (BX6 — 차 안은 열린 차 문 앞에서도)
func near_boxes() -> PackedStringArray:
	var out: PackedStringArray = []
	for r: Dictionary in Data.sheet("container"):
		if sim.box_near(str(r["id"]), sim.phil.place, sim.phil.id):
			out.append(str(r["id"]))
	return out


func press_pickup(item: String) -> void:
	_result(sim.phil_pickup(item), "줍기")


static func money_text(n: int) -> String:
	return "0원" if n == 0 else "%d,000원" % n  # MO2 한국어 표시 (다른 언어는 로컬라이징 때)


func open_bag() -> void:
	if sim == null or overlay != "" or day_over:
		return
	item_open = "bag"
	_render_items()


func open_box(box: String) -> void:
	if sim == null or overlay != "" or day_over:
		return
	item_open = box
	box_take.clear()
	box_put.clear()
	_render_items()


func close_items() -> void:
	item_open = ""
	box_take.clear()
	box_put.clear()
	xc_moves.clear()
	xc_preview = {}
	if _it_cover != null:
		_it_cover.visible = false
	refresh()


func _render_items() -> void:
	_it_cover.visible = true
	_clear(_it_box)
	item_buttons.clear()
	if item_open == "bag":
		_render_bag()
	elif item_open.begins_with("trade:"):
		_render_trade(item_open.substr(6))
	elif item_open.begins_with("steal:"):
		_render_steal(item_open.substr(6))
	elif item_open.begins_with("end:"):
		_render_end(item_open.substr(4))
	elif item_open == "journal":
		_render_journal()
	elif item_open == "stats":
		_render_stats()
	elif item_open == "settings":
		var sp: SettingsPanel = SettingsPanel.new()
		sp.name = "Settings"
		sp.changed.connect(func() -> void:
			_relabel()
			refresh())
		_it_box.add_child(sp)
	else:
		_render_box(item_open)
	if menu_tab() != "":
		_menu_bar(_it_box)
		_menu_foot(_it_box)
	else:
		item_buttons["close"] = _btn(_it_box, "닫기", func() -> void: close_items())
	refresh()


# ── 일시정지 메뉴 (G6f-2 · godot.md 8장) — 탭 일지·스탯·소지품·책갈피·설정 · [Esc]·[☰] · I·B·J·K는 그 탭 · 떠 있는 동안 시간 멈춤 ──

## 지금 떠 있는 메뉴 탭 ("" = 메뉴 아님 — 보관함·교환 창 등)
func menu_tab() -> String:
	if bookmark_open:
		return "bookmarks"
	for t: Array in MENU_TABS:
		if item_open == t[0]:
			return item_open
	return ""


func open_menu(tab: String = "") -> void:
	if sim == null or overlay != "" or day_over or radial_open or (item_open != "" and menu_tab() == ""):
		return
	var t: String = tab if tab != "" else last_menu_tab
	last_menu_tab = t
	if bookmark_open:
		bookmark_open = false
		_bm_cover.visible = false
	item_open = ""
	match t:
		"bookmarks":
			open_bookmarks()
		"bag":
			open_bag()
		"journal":
			open_journal()
		"stats":
			open_stats()
		_:
			item_open = "settings"
			_render_items()


func close_menu() -> void:
	if bookmark_open:
		close_bookmarks()
	if item_open != "":
		close_items()


## 탭 줄 — 창 맨 위에
func _menu_bar(box: VBoxContainer) -> void:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.name = "MenuBar"
	var cur: String = menu_tab()
	for t: Array in MENU_TABS:
		var id: String = t[0]
		var key: String = "" if id == "settings" else " [%s]" % Settings.key_name(id)
		var b: Button = _btn(bar, str(t[1]) + key, func() -> void: open_menu(id))
		b.toggle_mode = true
		b.button_pressed = id == cur
	box.add_child(bar)
	box.move_child(bar, 0)


## 아래 줄 — [계속하기] · [타이틀로](저장) · [끝내기](저장)
func _menu_foot(box: VBoxContainer) -> void:
	var foot: HBoxContainer = HBoxContainer.new()
	foot.name = "MenuFoot"
	var go: Button = _btn(foot, "계속하기 [%s]" % Settings.key_name("menu"), func() -> void: close_menu())
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_buttons["close"] = go
	bookmark_buttons["close"] = go
	_btn(foot, "타이틀로", func() -> void: leave_to_title())
	_btn(foot, "끝내기", func() -> void:
		save_now(true)
		get_tree().quit())
	box.add_child(foot)


# ── 게임 디버그 창 (G6i) — [F12] 별도 OS 창 · 같은 세상 · 봇 조종 · 바로 이동 ──

func toggle_debug() -> void:
	if debug_panel != null and (debug_win == null or debug_win.visible):
		close_debug()
	else:
		open_debug()


## 연다 — 화면이 있으면 별도 OS 창(force_native), 화면 없는 시험이면 창 없이 패널만
func open_debug() -> void:
	if debug_panel == null:
		debug_panel = GameDebugPanel.new(self)
		if DisplayServer.get_name() == "headless":
			debug_panel.visible = false
			add_child(debug_panel)
		else:
			debug_win = Window.new()
			debug_win.visible = false  # 보이는 창은 force_native를 못 바꿈 — 숨긴 채 정하고 add_child 뒤에 보임
			debug_win.title = "펑서토니 디버그 (F12)"
			# 별도 OS 창을 만들 수 있을 때만 (편집기 Game 탭에 임베드되어 돌면 못 만듦 → 게임 창 안에 맞춰 그림)
			debug_native = DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS) and not OS.get_cmdline_user_args().has("--debug-embed")
			debug_win.force_native = debug_native
			print("디버그 창: %s (화면 서버 %s)" % ["별도 OS 창" if debug_native else "게임 창 안", DisplayServer.get_name()])
			debug_win.wrap_controls = false
			var r: Array = Settings.values.get("debug_rect", [])
			if not debug_native:
				var vp: Vector2 = get_viewport().get_visible_rect().size  # 게임 창 안 좌표 — 오른쪽에 잘리지 않게
				debug_win.size = Vector2i(int(minf(820.0, vp.x * 0.64)), int(maxf(300.0, vp.y - 100.0)))
				debug_win.position = Vector2i(int(vp.x) - debug_win.size.x - 8, 70)
			elif r.size() == 4:
				debug_win.position = Vector2i(int(r[0]), int(r[1]))
				debug_win.size = Vector2i(int(r[2]), int(r[3]))
			else:
				debug_win.size = Vector2i(980, 680)
				debug_win.position = DisplayServer.window_get_position() + Vector2i(60, 60)
			debug_win.close_requested.connect(close_debug)
			debug_win.title = "펑서토니 디버그 (F12)" if debug_native else "펑서토니 디버그 (F12) — 게임 창 안"
			var bg: ColorRect = ColorRect.new()
			bg.color = Color(0.11, 0.12, 0.14)
			bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			debug_win.add_child(bg)
			var margin: MarginContainer = MarginContainer.new()
			margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			for side: String in ["left", "right", "top", "bottom"]:
				margin.add_theme_constant_override("margin_" + side, 10)
			debug_win.add_child(margin)
			margin.add_child(debug_panel)
			add_child(debug_win)
			debug_win.show()
	elif debug_win != null:
		debug_win.show()
	debug_panel.refresh(true)


## 닫는다 — 창 자리를 설정에 기억 · 봇은 그대로 (끄려면 봇 칸에서 "끔")
func close_debug() -> void:
	if debug_win != null:
		if debug_native:
			Settings.values["debug_rect"] = [debug_win.position.x, debug_win.position.y, debug_win.size.x, debug_win.size.y]  # 화면 좌표 — 별도 창일 때만 기억
			Settings.save_file()
		debug_win.hide()
	elif debug_panel != null:
		debug_panel.queue_free()
		debug_panel = null


## 봇 조종 — kind "" = 끔 · 켜면 그 세션은 디버그(저장 안 함)
func set_debug_bot(kind: String, seed: int = -1) -> void:
	if kind == "":
		debug_bot = null
	else:
		_enter_debug()
		debug_bot = RailBot.new(kind, PackedStringArray(), seed)
		_bot_loads = 0
	_apply_bot()
	refresh()


func _apply_bot() -> void:
	if sim == null:
		return
	sim.phil_bot = debug_bot.act if debug_bot != null else Callable()
	sim.talk_choose = debug_bot.choose if debug_bot != null else Callable()


func _enter_debug() -> void:
	if debug_mode:
		return
	debug_mode = true
	profile = -1  # 이 세션은 자동 저장·책갈피 기록을 하지 않음 — 타이틀에서 이어하면 마지막 정상 저장부터
	_say("🛠 디버그 세션 — 지금부터 저장하지 않음 (봇·바로 이동)", Color(1.0, 0.8, 0.4))


## 단계·시각 골라 바로 이동 (RL14-5) — 새 하루를 06:00부터 그 시각까지 실제로 돌림 · 3D는 rewound로 다시 세움
func debug_jump(stage: int, until: int) -> String:
	_enter_debug()
	close_menu()
	list_open = false
	radial_open = false
	_cover.visible = false
	_panel_box.visible = false
	_day_box.visible = false
	_cover.color = Color(0, 0, 0, 0.55)
	overlay = ""
	end_fx_stage = -1
	ending_active = false
	game = GameState.new()
	game.mem["rail_stage"] = stage
	_start_day()
	var why: String = RailBot.fast_forward(sim, clampi(until, sim.day_start, sim.day_end))
	sim.talk_auto = false
	_barks_seen = sim.barks.size()  # 지나간 기록은 화면 기록에 쏟지 않음 (디버그 창 기록에 있음)
	_talks_seen = sim.talks.size()
	_reacts_seen = sim.trade.reacts.size()
	_bubbles_seen = sim.overhear.bubbles.size()
	_combat_seen = sim.combat.lines.size()
	_notes_seen = sim.trade.notes.size()
	_last_place = sim.phil.place
	_acc = 0.0
	_say("── ⏩ 바로 이동 · 단계 %d · %s · %s%s ──" % [stage, Sim.clock(sim.now), PlayNames.place(sim.phil.place), "" if why == "" else " (멈춤: %s)" % why], Color(0.6, 0.85, 1.0))
	rewound.emit()  # 3D — 필·NPC를 새 자리에
	if sim.now >= sim.day_end:
		_end_day()
	refresh()
	return why


func leave_to_title() -> void:
	save_now(true)  # 메뉴는 대화·컷신 밖에서만 열림
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _it_head(text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	_it_box.add_child(l)


func _it_note(parent: Control, text: String, c: Color = Color(0.7, 0.7, 0.7)) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _item_row(label: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	_it_box.add_child(row)
	return row


func _item_btn(row: Control, key: String, text: String, on_press: Callable, off: bool) -> Button:
	var b: Button = _btn(row, text, on_press)
	b.disabled = off
	item_buttons[key] = b
	return b


## 소지품 창 (PI2) — 장착품 · 소지품 (장착/해제 · 사용 · 그 아이템을 쓰는 행동 · 버리기)
func _render_bag() -> void:
	var it: Items = sim.items
	var me: String = sim.phil.id
	_it_head("🎒 소지품 — %d / %d칸 · 돈 %s" % [it.slots_used(me), it.capacity(me), money_text(int(sim.world.stats[me].get("money", 0)))])
	var why: String = sim.phil_block()
	if why == "" and sim.phil.moving:
		why = "걷는 중"
	if why != "":
		_it_note(_it_box, "지금은 다룰 수 없음 — " + why)
	var off: bool = why != ""
	var worn: Dictionary = it.worn.get(me, {})
	if not worn.is_empty():
		_it_note(_it_box, "장착", Color(0.9, 0.85, 0.6))
	for slot: Variant in worn:
		var item: String = str(worn[slot])
		var row: HBoxContainer = _item_row("🛡 %s (%s)%s" % [PlayNames.target(item), str(slot), _bonus_text(item)])
		_item_btn(row, "unequip:" + item, "해제", func() -> void: _bag_do(sim.phil_unequip(item), "장착 해제", false), off)
		_item_btn(row, "drop:" + item, "버리기", func() -> void: _bag_drop(item), off)
	var bag: Dictionary = it.bag.get(me, {})
	_it_note(_it_box, "소지품" if not bag.is_empty() else "소지품 — 비어 있음", Color(0.9, 0.85, 0.6))
	for k: Variant in bag:
		var item: String = str(k)
		var info: Dictionary = Items.info(item)
		var row: HBoxContainer = _item_row("%s%s%s" % [PlayNames.target(item), "" if int(bag[k]) == 1 else " ×%d" % int(bag[k]), _bonus_text(item)])
		if str(info.get("slot", "none")) not in ["", "none"]:
			_item_btn(row, "equip:" + item, "장착", func() -> void: _bag_do(sim.phil_equip(item), "장착", false), off)
		if not (info.get("use_effect_x", []) as Array).is_empty():
			var m: int = int(info.get("use_minutes", 0))
			_item_btn(row, "use:" + item, "사용" + ("" if m == 0 else " (%d분)" % m), func() -> void: _bag_do(sim.phil_use(item), "사용", true), off)
		for a: Dictionary in sim.phil_actions():
			if str(Data.row("player_action", str(a["id"])).get("item", "")) == item:
				var id: String = str(a["id"])
				var t: String = str(a["target"])
				_item_btn(row, "act:" + id, "✋ " + str(a["name"]), func() -> void:
					close_items()
					press_act(id, t), off or str(a["gray"]) != "")
		_item_btn(row, "drop:" + item, "버리기", func() -> void: _bag_drop(item), off)


func _bonus_text(item: String) -> String:
	var parts: PackedStringArray = []
	for b: Variant in Items.info(item).get("bonus_x", []):
		parts.append("%s %+d" % [str(b[0]), int(b[1])])
	return "" if parts.is_empty() else "  [" + " · ".join(parts) + "]"


## 소지품 창 버튼 결과 — 시간이 드는 것(사용)은 창을 닫고 흐름 (PI3)
func _bag_do(r: String, what: String, close_after: bool) -> void:
	if r != "" or close_after:
		close_items()
		_result(r, what)
		return
	_render_items()


func _bag_drop(item: String) -> void:
	var r: String
	if mode_3d and phil3d_get.is_valid():
		var d: Dictionary = phil3d_get.call()
		r = sim.phil_drop(item, float(d["x"]), float(d["z"]))  # 발밑 (SP8-4)
	else:
		r = sim.phil_drop(item)
	_bag_do(r, "버리기", false)


## 보관함 창 (BX7 · 교환 화면 뼈대) — 잠김이면 열기 방법 · 아니면 왼쪽 필 · 가운데 옮길 것 · 오른쪽 보관함
func _render_box(box: String) -> void:
	var row: Dictionary = Data.row("container", box)
	var owner: String = str(row.get("owner", ""))
	_it_head("%s %s%s" % ["🗄", PlayNames.target(box), "" if owner == "" or owner == sim.phil.id else " (%s의 것)" % PlayNames.person(owner)])
	var why: String = sim.box_block(box)
	var busy: String = sim.phil_block()
	if busy == "" and sim.phil.moving:
		busy = "걷는 중"
	if why == "잠김":
		_render_lock(box, row, busy)
		return
	if why != "" or busy != "":
		_it_note(_it_box, "지금은 열 수 없음 — " + (why if why != "" else busy))
		return
	var it: Items = sim.items
	var me: String = sim.phil.id
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_it_box.add_child(cols)
	var left: VBoxContainer = _col(cols, "필의 소지품")
	var mid: VBoxContainer = _col(cols, "옮길 것")
	var right: VBoxContainer = _col(cols, PlayNames.target(box))
	var mine: Dictionary = (it.bag.get(me, {}) as Dictionary).duplicate()
	for s: Variant in it.worn.get(me, {}):
		var w: String = str(it.worn[me][s])
		mine[w] = int(mine.get(w, 0)) + 1
	var persist: bool = Items.is_persist(box)
	for k: Variant in mine:
		var item: String = str(k)
		var left_n: int = int(mine[k]) - int(box_put.get(item, 0))
		if left_n <= 0:
			continue
		var no_keep: bool = persist and bool(Items.info(item).get("no_keep", false))
		var b: Button = _btn(left, "%s%s%s →" % [PlayNames.target(item), " ×%d" % left_n if left_n > 1 else "", " (장착)" if it.is_worn(me, item) else ""], func() -> void: _box_pick(box_put, item))
		b.disabled = no_keep
		if no_keep:
			b.tooltip_text = "넣을 수 없음 (PB6)"
		item_buttons["put:" + item] = b
	var inside: Dictionary = it.bag.get(box, {})
	for k: Variant in inside:
		var item: String = str(k)
		var left_n: int = int(inside[k]) - int(box_take.get(item, 0))
		if left_n > 0:
			item_buttons["take:" + item] = _btn(right, "← %s%s" % [PlayNames.target(item), " ×%d" % left_n if left_n > 1 else ""], func() -> void: _box_pick(box_take, item))
	if inside.is_empty():
		_it_note(right, "(비어 있음)")
	for k: Variant in box_put:
		var item: String = str(k)
		_btn(mid, "→ 넣기 %s ×%d  ✕" % [PlayNames.target(item), int(box_put[k])], func() -> void: _box_unpick(box_put, item))
	for k: Variant in box_take:
		var item: String = str(k)
		_btn(mid, "← 꺼내기 %s ×%d  ✕" % [PlayNames.target(item), int(box_take[k])], func() -> void: _box_unpick(box_take, item))
	var dp: Dictionary = {}
	var db: Dictionary = {}
	for k: Variant in box_take:
		dp[k] = int(dp.get(k, 0)) + int(box_take[k])
		db[k] = int(db.get(k, 0)) - int(box_take[k])
	for k: Variant in box_put:
		dp[k] = int(dp.get(k, 0)) - int(box_put[k])
		db[k] = int(db.get(k, 0)) + int(box_put[k])
	var cap_b: int = it.capacity(box)
	_it_note(mid, "필 %d / %d칸%s" % [it.slots_used(me, dp), it.capacity(me), "" if cap_b < 0 else " · 보관함 %d / %d칸" % [it.slots_used(box, db), cap_b]])
	var fit: bool = it.fits(me, dp) and it.fits(box, db)
	if not fit:
		_it_note(mid, "칸이 모자람", Color(1.0, 0.5, 0.4))
	if owner != "" and owner != me:
		var o: ActorState = sim.actor(owner)
		var watching: bool = o != null and o.shown and not o.sleeping and sim._spot(o.public_state()) == sim._spot(sim.phil.public_state())
		_gauge(mid, owner if watching else "", box_take, box_put)  # BX9 — 주인 앞이면 경계 게이지 · 목격자는 늘
	var ok: Button = _btn(mid, "확정 (%d분)" % Data.cfg_int("box_minutes"), func() -> void: _box_confirm(box))
	ok.disabled = not fit or (box_take.is_empty() and box_put.is_empty())
	item_buttons["confirm"] = ok


func _col(parent: Control, title: String) -> VBoxContainer:
	var c: VBoxContainer = VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	_it_note(c, title, Color(0.9, 0.85, 0.6))
	return c


func _box_pick(d: Dictionary, item: String) -> void:
	d[item] = int(d.get(item, 0)) + 1
	_render_items()


func _box_unpick(d: Dictionary, item: String) -> void:
	d[item] = int(d.get(item, 0)) - 1
	if int(d[item]) <= 0:
		d.erase(item)
	_render_items()


func _box_confirm(box: String) -> void:
	var r: String = sim.phil_box_move(box, box_take.duplicate(), box_put.duplicate())
	close_items()
	_result(r, "보관함")


## 잠긴 보관함 (BX8·PB2) — 열쇠 · 자물쇠 따기 · 비밀번호
func _render_lock(box: String, row: Dictionary, busy: String) -> void:
	_it_note(_it_box, "🔒 잠겨 있음")
	var code: String = str(row.get("unlock_cond_x", ""))
	var r: HBoxContainer = HBoxContainer.new()
	_it_box.add_child(r)
	var off: bool = busy != ""
	if code != "":
		var known: bool = sim.eval.test(code, "phil", box, "container:%s unlock_cond" % box)
		_item_btn(r, "unlock:code", "🔢 비밀번호 입력 (%d분)" % Data.cfg_int("box_minutes") if known else "🔢 비밀번호를 모름", func() -> void: _box_unlock(box, "code"), off or not known)
		return
	var has_key: bool = sim.items.has_key(sim.phil.id, box)
	_item_btn(r, "unlock:key", "🔑 열쇠로 열기" if has_key else "🔑 열쇠 없음", func() -> void: _box_unlock(box, "key"), off or not has_key)
	if row.has("lock_level"):
		var dex: int = sim.stat(sim.phil.id, "dexterity")
		var need: int = int(row["lock_level"])
		_item_btn(r, "unlock:pick", "🔧 자물쇠 따기 (손재주 %d / %d · %d분)%s" % [dex, need, Data.cfg_int("pick_minutes"), "" if dex >= need else " — 손재주 부족"], func() -> void: _box_unlock(box, "pick"), off or dex < need)
		_it_note(_it_box, _witness_line(sim.trade.witnesses(Data.cfg_int("pick_witness_cost"), "")))  # WT6 — 버튼 옆 목격자
	else:
		_it_note(_it_box, "자물쇠를 딸 수 없는 보관함")
	if off:
		_it_note(_it_box, "지금은 안 됨 — " + busy)


## 열쇠는 바로 열려 창이 그대로 · 시간이 드는 것(따기·비밀번호)은 창을 닫고 흐름 → 끝나면 다시 열기
func _box_unlock(box: String, how: String) -> void:
	var r: String = sim.phil_box_unlock(box, how)
	if r == "" and sim.phil.action != "act":
		_render_items()
		return
	close_items()
	_result(r, "보관함 열기")


# ── 교환 화면 — 거래·훔치기 (5.4 XC·TD·ST·SH9 · 5.5 WT6 · G6c-2) ──

## 거래 열기 — 열 수 없으면 이유 · 신뢰가 낮으면 거절 bark (TD6)
# ── 일지 (4.13 JN7 · WK12 · G6e-3) ──

## 일지 창 — 떠 있는 동안 시간 멈춤 · 탭 = 루프 ("N번째 아침" · 오늘이 맨 앞) · 시간 순 "HH:MM 장소 — 문장"
func open_journal() -> void:
	if sim == null or overlay != "" or day_over:
		return
	item_open = "journal"
	journal_tab = -1
	_render_items()


## 탭 목록 — [-1(오늘), 지난 루프들 최근 것부터]
func journal_tabs() -> Array[int]:
	var out: Array[int] = [-1]
	var seen: Dictionary = {}
	for j: Dictionary in game.journal:
		seen[int(j["loop"])] = true
	var loops: Array = seen.keys()
	loops.sort()
	loops.reverse()
	for l: Variant in loops:
		out.append(int(l))
	return out


## 그 탭의 줄 (오늘 = 지금 루프 진행 중인 일지)
func journal_lines(tab: int) -> Array[Dictionary]:
	if tab < 0:
		return Sim.journal_sorted(sim.journal_today)
	var out: Array[Dictionary] = []
	for j: Dictionary in game.journal:
		if int(j["loop"]) == tab:
			out.append(j)
	return out


func _render_journal() -> void:
	_it_head("📔 일지")
	var tabs: HFlowContainer = HFlowContainer.new()
	_it_box.add_child(tabs)
	for t: int in journal_tabs():
		var tab: int = t
		var b: Button = _btn(tabs, "%d번째 아침%s" % [game.loop if t < 0 else t, " (오늘)" if t < 0 else ""], func() -> void:
			journal_tab = tab
			_render_items())
		b.toggle_mode = true
		b.button_pressed = t == journal_tab
		item_buttons["tab:%d" % t] = b
	var lines: Array[Dictionary] = journal_lines(journal_tab)
	if lines.is_empty():
		_it_note(_it_box, "아직 적은 것이 없다.")
	for j: Dictionary in lines:
		_it_note(_it_box, "%s  %s — %s" % [Sim.clock(int(j["time"])), PlayNames.place(str(j["place"])), j["text"]], Color(0.9, 0.9, 0.85))


# ── 스탯 화면 (4.17 · GR4 · G6e-3) ──

## 필 스탯만 (관계 = NPC 마음은 보이지 않음) · 값 / 상한 · 성장 한도가 있는 것(전투·기술)은 오늘 +n/루프 한도
func open_stats() -> void:
	if sim == null or overlay != "" or day_over:
		return
	item_open = "stats"
	_render_items()


func _render_stats() -> void:
	_it_head("📊 필의 스탯")
	var groups: Array = [["mind", "마음"], ["body", "몸"], ["combat", "전투"], ["skill", "기술"], ["asset", "자산"]]
	for g: Array in groups:
		var lines: PackedStringArray = []
		for r: Dictionary in Data.sheet("stat"):
			if str(r.get("kind", "")) != "stat" or str(r.get("group", "")) != str(g[0]):
				continue
			lines.append(stat_line(str(r["id"])))
		if lines.is_empty():
			continue
		var head: Label = _it_note(_it_box, str(g[1]), Color(0.7, 0.8, 1.0))
		head.add_theme_font_size_override("font_size", 18)
		_it_note(_it_box, "   ".join(lines), Color(0.9, 0.9, 0.85))


## 한 줄 "화술 35 / 60 (오늘 +2/3)" — 상한 = phil_cap (GR3) · 오늘 성장은 전투·기술만 (GR1·GR2)
func stat_line(id: String) -> String:
	var r: Dictionary = Data.row("stat", id)
	var out: String = "%s %d" % [str(r.get("name", id)), sim.stat("phil", id)]
	if str(r.get("group", "")) == "asset":
		return out
	if sim.trade.cap(id) <= 0:
		return "%s — 아직 배우지 않음" % str(r.get("name", id))  # 상한 0 = 누군가 가르쳐 줘야 열림 (GR3)
	out += " / %d" % sim.trade.cap(id)
	if str(r.get("group", "")) in ["combat", "skill"]:
		var g: int = int(sim.trade.grown.get(id, 0))
		if g > 0:
			out += " (오늘 +%d/%d)" % [g, Data.cfg_int("grow_cap_per_loop")]
	return out


# ── 스스로 고르는 끝 (SD1~SD6 · G6d-2) ──

## 확인 창 한 번 (SD2) — 떠 있는 동안 시간 멈춤
func open_end(id: String) -> void:
	if sim == null or overlay != "" or day_over:
		return
	item_open = "end:" + id
	_render_items()


func _render_end(id: String) -> void:
	var row: Dictionary = Data.row("player_action", id)
	_it_head("⚠ " + str(row.get("name", id)))
	_it_note(_it_box, "이 하루가 지금 끝납니다. 남은 시간은 흐르지 않고 다음 루프의 06:00으로 돌아갑니다.", Color(1.0, 0.8, 0.7))
	var b: Button = _btn(_it_box, "정말 한다", func() -> void: confirm_end(id))
	b.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
	item_buttons["confirm"] = b


func confirm_end(id: String) -> void:
	close_items()
	var r: String = sim.phil_end(id)
	if r != "":
		_result(r, str(Data.row("player_action", id).get("name", id)))
		return
	_say("…… %s" % str(Data.row("player_action", id).get("journal", "")), Color(1.0, 0.6, 0.55))
	_end_day()


func open_trade(npc: String) -> void:
	if sim == null or overlay != "" or day_over:
		return
	var why: String = sim.trade.target_block(npc, false)
	if why != "":
		_result(why, "거래")
		return
	var r: String = sim.trade_open(npc)
	if r != "":
		_say("%s: %s" % [PlayNames.person(npc), r])
		_result("", "거래")
		return
	item_open = "trade:" + npc
	xc_moves.clear()
	_render_items()


func open_steal(npc: String) -> void:
	if sim == null or overlay != "" or day_over:
		return
	var why: String = sim.trade.target_block(npc, true)
	if why != "":
		_result(why, "훔치기")
		return
	item_open = "steal:" + npc
	box_take.clear()
	box_put.clear()
	_render_items()


## 사람이 가진 것 = 소지품 + 장착품 {아이템: 개수}
func _holding(who: String) -> Dictionary:
	var it: Items = sim.items
	var out: Dictionary = (it.bag.get(who, {}) as Dictionary).duplicate()
	for s: Variant in it.worn.get(who, {}):
		var w: String = str(it.worn[who][s])
		out[w] = int(out.get(w, 0)) + 1
	return out


func _xc_count(item: String, dirs: PackedStringArray, shop: String = "*") -> int:
	var n: int = 0
	for m: Dictionary in xc_moves:
		if str(m["item"]) == item and dirs.has(str(m["dir"])) and (shop == "*" or str(m["shop"]) == shop):
			n += int(m["n"])
	return n


func _xc_add(item: String, dir: String, shop: String) -> void:
	for m: Dictionary in xc_moves:
		if str(m["item"]) == item and str(m["dir"]) == dir and str(m["shop"]) == shop:
			m["n"] = int(m["n"]) + 1
			_render_items()
			return
	xc_moves.append({"item": item, "n": 1, "dir": dir, "shop": shop})
	_render_items()


func _xc_remove(i: int) -> void:
	xc_moves[i]["n"] = int(xc_moves[i]["n"]) - 1
	if int(xc_moves[i]["n"]) <= 0:
		xc_moves.remove_at(i)
	_render_items()


## 팔기 ↔ 선물 (PI5)
func _xc_toggle_gift(i: int) -> void:
	var m: Dictionary = xc_moves[i]
	m["dir"] = "sell" if str(m["dir"]) == "gift" else "gift"
	m["shop"] = "" if str(m["dir"]) == "gift" else _sell_shop(item_open.substr(6), str(m["item"]))
	_render_items()


## 그 상대의 열린 상점 중 이 아이템을 사들이는 곳 (TD5) — 없으면 "" = 개인에게 팖
func _sell_shop(npc: String, item: String) -> String:
	for s: Dictionary in sim.trade.shops_of(npc):
		if bool(s["open"]) and sim.trade.shop_buys(str(s["id"]), item):
			return str(s["id"])
	return ""


## 이동 목록의 돈 — [필이 내는 돈, NPC가 개인 돈으로 내는 돈] (TD2·TD5)
func _xc_pay(npc: String) -> Array[int]:
	var phil_pay: int = 0
	var npc_pay: int = 0
	for m: Dictionary in xc_moves:
		var item: String = str(m["item"])
		var n: int = int(m["n"])
		match str(m["dir"]):
			"buy":
				var p: int = sim.trade.shop_price(str(m["shop"]), item) if str(m["shop"]) != "" else sim.trade.buy_price(npc, item)
				phil_pay += p * n
				if str(m["shop"]) == "":
					npc_pay -= p * n
			"sell":
				phil_pay -= sim.trade.sell_price(item) * n
				if str(m["shop"]) == "":
					npc_pay += sim.trade.sell_price(item) * n
	return [phil_pay, npc_pay]


## 거래 창 (XC3·XC5·TD·PI5·SH9) — 왼쪽 필(팔기) · 가운데 이동 목록 · 오른쪽 상대 소지품 + 상점 칸
func _render_trade(npc: String) -> void:
	var tr: Trade = sim.trade
	var it: Items = sim.items
	var me: String = sim.phil.id
	var name: String = PlayNames.person(npc)
	_it_head("💰 %s와 거래 — 필 %s · %s %s" % [name, money_text(tr.money(me)), name, money_text(tr.money(npc))])
	var why: String = tr.target_block(npc, false)
	if why != "":
		_it_note(_it_box, "지금은 거래할 수 없음 — " + why)
		return
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_it_box.add_child(cols)
	var left: VBoxContainer = _col(cols, "필의 소지품")
	var mid: VBoxContainer = _col(cols, "옮길 것")
	var right: VBoxContainer = _col(cols, name)
	var mine: Dictionary = _holding(me)
	for k: Variant in mine:
		var item: String = str(k)
		var n: int = int(mine[k]) - _xc_count(item, ["sell", "gift"])
		if n <= 0:
			continue
		var sp: int = tr.sell_price(item)
		var no_sell: bool = bool(Items.info(item).get("no_sell", false))
		var tag: String = "불가" if no_sell else ("팔기 %s" % money_text(sp) if sp >= 0 else "선물만")
		var dir: String = "sell" if sp >= 0 else "gift"
		var b: Button = _btn(left, "%s%s%s → %s" % [PlayNames.target(item), " ×%d" % n if n > 1 else "", " (장착)" if it.is_worn(me, item) else "", tag],
			func() -> void: _xc_add(item, dir, _sell_shop(npc, item) if dir == "sell" else ""))
		b.disabled = no_sell  # TD3 — 넘기려면 몰래 넣기뿐
		item_buttons["sell:" + item] = b
	var theirs: Dictionary = _holding(npc)
	for k: Variant in theirs:
		var item: String = str(k)
		var n: int = int(theirs[k]) - _xc_count(item, ["buy"], "")
		if n <= 0:
			continue
		var p: int = tr.buy_price(npc, item)
		var b: Button = _btn(right, "← %s%s%s %s" % [PlayNames.target(item), " ×%d" % n if n > 1 else "", " (장착)" if it.is_worn(npc, item) else "", money_text(p) if p >= 0 else "— 팔지 않음"],
			func() -> void: _xc_add(item, "buy", ""))
		b.disabled = p < 0
		item_buttons["buy:" + item] = b
	if theirs.is_empty():
		_it_note(right, "(가진 것 없음)")
	for s: Dictionary in tr.shops_of(npc):
		var shop: String = str(s["id"])
		_it_note(right, "[상점] " + str(s["name"]), Color(0.9, 0.85, 0.6))
		if not bool(s["open"]):
			_it_note(right, "영업 종료")
			if str(s["closed_talk"]) != "":
				item_buttons["negotiate:" + shop] = _btn(right, "💬 협상하기", func() -> void: _negotiate(npc, shop))
			continue
		for g: Dictionary in s["goods"]:
			var item: String = str(g["item"])
			var left_n: int = int(g["left"]) - _xc_count(item, ["buy"], shop) if int(g["left"]) >= 0 else -1
			var b: Button = _btn(right, "← %s %s%s" % [PlayNames.target(item), money_text(int(g["price"])), "" if left_n < 0 else " (남은 %d)" % left_n],
				func() -> void: _xc_add(item, "buy", shop))
			b.disabled = left_n == 0
			item_buttons["shop:" + item] = b
	for i: int in xc_moves.size():
		var m: Dictionary = xc_moves[i]
		var idx: int = i
		var item: String = str(m["item"])
		var row: HBoxContainer = HBoxContainer.new()
		mid.add_child(row)
		var word: String = {"buy": "← 사기", "sell": "→ 팔기", "gift": "→ 🎁 선물"}[str(m["dir"])]
		_btn(row, "%s %s ×%d%s  ✕" % [word, PlayNames.target(item), int(m["n"]), "" if str(m["shop"]) == "" else " [상점]"], func() -> void: _xc_remove(idx))
		if str(m["dir"]) != "buy" and tr.sell_price(item) >= 0:
			item_buttons["gift:" + item] = _btn(row, "💰 팔기로" if str(m["dir"]) == "gift" else "🎁 선물로", func() -> void: _xc_toggle_gift(idx))
	var pay: Array[int] = _xc_pay(npc)
	var dp: Dictionary = {}
	for m: Dictionary in xc_moves:
		dp[m["item"]] = int(dp.get(m["item"], 0)) + (int(m["n"]) if str(m["dir"]) == "buy" else -int(m["n"]))
	_it_note(mid, "필이 %s %s · 필 %d / %d칸" % ["냄" if pay[0] >= 0 else "받음", money_text(absi(pay[0])), it.slots_used(me, dp), it.capacity(me)])
	var problem: String = ""
	if pay[0] > tr.money(me):
		problem = "돈이 모자람"
	elif pay[1] > tr.money(npc):
		problem = "%s의 돈이 모자람" % name
	elif not it.fits(me, dp):
		problem = "칸이 모자람"
	if problem != "":
		_it_note(mid, problem, Color(1.0, 0.5, 0.4))
	var ok: Button = _btn(mid, "확정 (%d분)" % Data.cfg_int("trade_minutes"), func() -> void: _xc_confirm(npc))
	ok.disabled = xc_moves.is_empty() or problem != ""
	item_buttons["confirm"] = ok


func _xc_confirm(npc: String) -> void:
	var r: String = sim.phil_trade(npc, xc_moves.duplicate(true))
	close_items()
	_result(r, "거래")


## 영업 외 협상 (SH9) — 창을 닫고 대화 → 끝나면 거래 창을 다시 엶 (_on_panel_closed)
func _negotiate(npc: String, shop: String) -> void:
	close_items()
	var r: String = sim.phil_negotiate(npc, shop)
	if r == "":
		_reopen_trade = npc
	_result(r, "협상")


## 훔치기 창 (ST1·ST5·WT6) — 오른쪽 상대 것(훔치기) · 왼쪽 필 것(몰래 넣기) · 가운데 경계 게이지·목격자
func _render_steal(npc: String) -> void:
	var it: Items = sim.items
	var me: String = sim.phil.id
	var name: String = PlayNames.person(npc)
	_it_head("🕶 %s에게서 훔치기 · 몰래 넣기%s" % [name, " (자는 중)" if sim.actor(npc).sleeping else ""])
	var why: String = sim.trade.target_block(npc, true)
	if why != "":
		_it_note(_it_box, "지금은 할 수 없음 — " + why)
		return
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_it_box.add_child(cols)
	var left: VBoxContainer = _col(cols, "필의 소지품 (몰래 넣기)")
	var mid: VBoxContainer = _col(cols, "옮길 것")
	var right: VBoxContainer = _col(cols, name + " (훔치기)")
	var mine: Dictionary = _holding(me)
	for k: Variant in mine:
		var item: String = str(k)
		var n: int = int(mine[k]) - int(box_put.get(item, 0))
		if n > 0:
			item_buttons["slip:" + item] = _btn(left, "%s%s →" % [PlayNames.target(item), " ×%d" % n if n > 1 else ""], func() -> void: _box_pick(box_put, item))
	var theirs: Dictionary = _holding(npc)
	for k: Variant in theirs:
		var item: String = str(k)
		var n: int = int(theirs[k]) - int(box_take.get(item, 0))
		if n > 0:
			var b: Button = _btn(right, "← %s%s%s" % [PlayNames.target(item), " ×%d" % n if n > 1 else "", " (장착 — 어려움)" if it.is_worn(npc, item) else ""], func() -> void: _box_pick(box_take, item))
			if it.is_worn(npc, item):
				b.modulate = Color(0.75, 0.75, 0.75)  # XC7 장착 중 = 회색 (고를 수 있음)
			item_buttons["steal:" + item] = b
	if theirs.is_empty():
		_it_note(right, "(가진 것 없음)")
	for k: Variant in box_take:
		var item: String = str(k)
		_btn(mid, "← 훔치기 %s ×%d  ✕" % [PlayNames.target(item), int(box_take[k])], func() -> void: _box_unpick(box_take, item))
	for k: Variant in box_put:
		var item: String = str(k)
		_btn(mid, "→ 몰래 넣기 %s ×%d  ✕" % [PlayNames.target(item), int(box_put[k])], func() -> void: _box_unpick(box_put, item))
	var dp: Dictionary = {}
	for k: Variant in box_take:
		dp[k] = int(dp.get(k, 0)) + int(box_take[k])
	for k: Variant in box_put:
		dp[k] = int(dp.get(k, 0)) - int(box_put[k])
	var fit: bool = it.fits(me, dp)
	if not fit:
		_it_note(mid, "칸이 모자람", Color(1.0, 0.5, 0.4))
	_gauge(mid, npc, box_take, box_put)
	var caught: bool = bool(xc_preview.get("caught", false))
	var ok: Button = _btn(mid, "%s (%d분)" % ["확정 — 들킴" if caught else "확정", Data.cfg_int("steal_minutes")], func() -> void: _steal_confirm(npc))
	ok.disabled = not fit or (box_take.is_empty() and box_put.is_empty())
	if caught:
		ok.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	item_buttons["confirm"] = ok


func _steal_confirm(npc: String) -> void:
	var r: String = sim.phil_steal(npc, box_take.duplicate(), box_put.duplicate())
	close_items()
	_result(r, "훔치기")


## 경계 게이지 + 목격자 (ST5·ST7·WT6) — victim = "" 이면 목격자만
func _gauge(parent: Control, victim: String, take: Dictionary, slip: Dictionary) -> void:
	var pv: Dictionary = sim.trade.preview(victim, take, slip)
	xc_preview = pv
	if victim != "":
		var bar: ProgressBar = ProgressBar.new()
		bar.max_value = 100
		bar.value = int(pv["alert_eff"])
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.modulate = Color(1.0, 0.45, 0.4) if bool(pv["caught"]) else Color(0.5, 0.9, 0.6)
		parent.add_child(bar)
		var asleep: String = " (자는 중 × %d%%)" % Data.cfg_int("asleep_alert_pct") if int(pv["alert_eff"]) != int(pv["alert_new"]) else ""
		_it_note(parent, "경계 %d → %d%s / 필의 능력 %d" % [int(pv["alert_now"]), int(pv["alert_eff"]), asleep, int(pv["ability"])],
			Color(1.0, 0.5, 0.4) if bool(pv["caught"]) else Color(0.7, 0.9, 0.7))
		if bool(pv["caught"]):
			_it_note(parent, "능력을 넘음 — 확정하면 아이템은 옮겨지고 들킴 (ST7)", Color(1.0, 0.5, 0.4))
	_it_note(parent, _witness_line(pv["witnesses"]))


## 목격자 얼굴 줄 — 🟢 못 봄 · 🔴 봄 (WT6) · 필 은신
func _witness_line(wit: Array) -> String:
	if wit.is_empty():
		return "목격자 없음 (은신 %d)" % sim.stat(sim.phil.id, "stealth")
	var parts: PackedStringArray = []
	for w: Dictionary in wit:
		parts.append("%s %s" % ["🔴" if bool(w["sees"]) else "🟢", PlayNames.person(str(w["id"]))])
	return "목격자 %s (은신 %d)" % [" · ".join(parts), sim.stat(sim.phil.id, "stealth")]
