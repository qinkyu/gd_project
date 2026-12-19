extends Node
## G5b 3D 플레이 시험 — 화면 없이 실행:
##   Godot --headless --path game res://tests/test_play3d.tscn
## 1. 3D + idle 봇 단계 1 하루 끝까지 (⭐12) — 집중 모드는 [E] 대표 행동으로 · 필·NPC 자리가 늘 시뮬레이션 장소 안 · 텍스트 idle 하루와 기록 비교(보고)
## 2. 직접 걷기: 경계 넘기 → 도착 기록 · 잠긴 문 막힘 · 레일 밖 문턱 되돌림 + 혼잣말 · 조작 잠금 · [E] 말 걸기·기다리기 · 자동 이동 보간 · 순간 이동
## 틀리면 종료 코드 1

const SCENE: String = "res://scenes/play_3d.tscn"
const DT: float = 1.0 / 30.0

var _fails: int = 0
var _passes: int = 0


func _check(cond: bool, what: String) -> void:
	if cond:
		_passes += 1
		print("  통과 %s" % what)
	else:
		_fails += 1
		print("  실패 %s" % what)


func _ready() -> void:
	await _bot_day()
	await _walking()
	await _list_pause()
	await _sleep_e()
	await _items_3d()
	await _combat_3d()
	await _bubble_3d()
	await _radial_3d()
	await _debug_bot_3d()
	await _layout_3d()
	await _marks_3d()
	print("3D 플레이 시험: 통과 %d · 실패 %d" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _open(opening: bool) -> Play3D:
	var p3: Play3D = load(SCENE).instantiate()
	p3.auto_input = true
	p3.play_opening = opening
	p3.play_wake = opening
	add_child(p3)
	p3.play.speed = 0  # 시간은 시험이 직접 넘김
	await get_tree().physics_frame
	return p3


func _close(p3: Play3D) -> void:
	remove_child(p3)
	p3.free()


func _press_panel(play: PlayText) -> bool:
	for b: Button in play.panel.buttons():
		if bool(b.get_meta("open", false)):
			b.pressed.emit()
			return true
	return false


# ── 1. 3D + idle 봇 단계 1 ──

func _bot_day() -> void:
	print("1. 3D + idle 봇 단계 1")
	var p3: Play3D = await _open(true)
	var play: PlayText = p3.play
	var presses: int = 0
	var guard: int = 0
	var phil_off: PackedStringArray = []
	var npc_off: PackedStringArray = []
	var moved_checked: int = 0
	while play.overlay != "day_end" and guard < 20000:
		guard += 1
		if play.overlay == "sleep":
			play.sleep_buttons[play.sleep_buttons.size() - 2].pressed.emit()  # 가장 긴 칸 (봇과 같음)
		elif play.overlay in ["talk", "cut"]:
			if not _press_panel(play):
				break
		elif play.sim.rail.focus_waiting():
			var r: Dictionary = p3.rep_action()
			if r.is_empty() or str(r["kind"]) != "focus":
				print("      집중 모드인데 [E] 대표 행동이 아님 — %s %s" % [Sim.clock(play.sim.now), str(r)])
				break
			p3.press_e()
			presses += 1
		else:
			play.advance()
			play.refresh()
		p3._update_view(DT)
		var s: Sim = play.sim
		if s == null or play.day_over:
			continue
		if not s.phil.moving:
			var at: String = p3.town.layout.place_at_3d(p3.phil_body.position)
			if at != s.phil.place and phil_off.size() < 5:
				phil_off.append("%s %s≠%s" % [Sim.clock(s.now), at, s.phil.place])
		else:
			moved_checked += 1
		for a: ActorState in s.actors:
			if a.is_event or not a.shown or a.moving:
				continue
			var stay: String = p3.town.layout.place_at_3d(p3._stay_pos(a))
			if stay != a.place and npc_off.size() < 5:
				npc_off.append("%s %s %s≠%s" % [Sim.clock(s.now), a.id, stay, a.place])
	var sim: Sim = play.sim
	_check(play.overlay == "day_end" and str(play.last_end.get("reason", "")) == "slept" and int(play.game.mem.get("rail_stage", 0)) == 2,
		"3D로 단계 1 끝까지 — slept · 단계 1 → 2 (%s · [E] 집중 모드 %d번)" % [str(play.last_end.get("reason", "?")), presses])
	var errors: PackedStringArray = sim.errors + sim.eval.errors
	_check(sim.rail.stuck.is_empty() and errors.is_empty(), "막힘 0 · 오류 0 (%s)" % ", ".join(errors.slice(0, 3)))
	_check(phil_off.is_empty() and moved_checked > 0, "필 3D 자리 = 시뮬레이션 장소 (자동 이동 %d분 보간 · 어긋남 %s)" % [moved_checked, ",".join(phil_off)])
	_check(npc_off.is_empty(), "NPC 머무는 자리(노드 spot·entry)가 그 장소 안 (%s)" % ",".join(npc_off))
	# 텍스트 idle 봇 하루와 비교 (⭐12 — 보고만, 같아야 정상)
	var g: GameState = GameState.new()
	var ref: Sim = g.start_day("player")
	var bot: RailBot = RailBot.new("idle")
	ref.phil_bot = bot.act
	ref.run_day()
	var a3: PackedStringArray = _phil_arrivals(sim.arrivals)
	var at: PackedStringArray = _phil_arrivals(ref.arrivals)
	var diff: int = 0
	for i: int in maxi(a3.size(), at.size()):
		if i >= a3.size() or i >= at.size() or a3[i] != at[i]:
			diff += 1
	print("    보고: 필 도착 3D %d · 텍스트 봇 %d · 다른 줄 %d" % [a3.size(), at.size(), diff])
	ref.close()
	_close(p3)


func _phil_arrivals(lines: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for l: String in lines:
		if l.contains(" phil "):
			out.append(l.get_slice(" @", 0))
	return out


# ── 2. 직접 걷기 ──

## 내비게이션 경로를 따라 walk_step으로 걸음 — 닿으면 true
func _walk_to(p3: Play3D, goal: Vector2, max_steps: int = 900) -> bool:
	var path: PackedVector3Array = p3.town.nav_path(Vector2(p3.phil_body.position.x, p3.phil_body.position.z), goal)
	if path.is_empty():
		path = PackedVector3Array([Town.to3(goal)])
	var i: int = 0
	for n: int in range(max_steps):
		var pos: Vector2 = Vector2(p3.phil_body.position.x, p3.phil_body.position.z)
		while i < path.size() and pos.distance_to(Vector2(path[i].x, path[i].z)) < 0.2:
			i += 1
		if i >= path.size():
			return true
		var dir: Vector2 = (Vector2(path[i].x, path[i].z) - pos).normalized()
		if not p3.can_walk():
			return false
		p3.walk_step(dir, DT)
	return false


## 곧장 밀기 (문·문턱 시험)
func _push(p3: Play3D, dir: Vector2, steps: int) -> void:
	for n: int in range(steps):
		p3.walk_step(dir.normalized(), DT)


func _rail_row(places: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"_line": 1, "rail": "t", "step": 1, "label": "t1", "late": "none", "sleep": "none", "start_x": "true", "goal_x": "", "places": places}
	r.merge(extra, true)
	return r


func _walking() -> void:
	print("2. 직접 걷기")
	var p3: Play3D = await _open(false)
	var s: Sim = p3.play.sim
	var lay: TownLayout = p3.town.layout
	s.rail.use_rows([])  # 레일 끔 — 자유
	p3.play.refresh()
	_check(p3.can_walk() and s.phil.place == "lodg_rm1", "06:00 숙소1에서 걸을 수 있음 (레일 끔)")
	# 문을 지나 복도 → 도착 기록
	var ok: bool = _walk_to(p3, lay.ref_point("lodg_hall"))
	_check(ok and s.phil.place == "lodg_hall" and s.arrivals[s.arrivals.size() - 1].contains("phil lodg_hall"),
		"숙소1 → 복도 걸어서 넘음 → 도착 기록 (%s · %s)" % [s.phil.place, ",".join(p3.crossings)])
	p3._update_view(DT)
	_check(p3.town.is_locked("lodg_rm2") and not p3.town.is_locked("lodg_rm1"), "문 잠금 동기화 — 방 2 잠김 · 방 1은 열쇠 있음 (%s)" % str(s.world.has_key("phil", "lodg_rm1")))
	# 잠긴 방 2 문으로 밀어도 못 들어감
	var d2: Dictionary = {}
	for d: Dictionary in lay.doors:
		if d["place"] == "lodg_rm2" and not d["ignored"]:
			d2 = d
	_walk_to(p3, (d2["mid"] as Vector2) + (d2["normal"] as Vector2) * 0.8)
	_push(p3, -(d2["normal"] as Vector2), 60)
	_check(s.phil.place == "lodg_hall" and lay.place_at_3d(p3.phil_body.position) == "lodg_hall", "잠긴 방 2 문은 막힘 (%s)" % lay.place_at_3d(p3.phil_body.position))
	# 레일 밖: 복도까지만 → 로비로 가면 문턱에서 되돌림 + 혼잣말
	s.rail.use_rows([_rail_row("lodg_rm1|lodg_hall")])
	s.rail.update()
	var barks0: int = s.barks.size()
	_walk_to(p3, lay.ref_point("lodg_lobby"), 300)
	_check(s.phil.place == "lodg_hall" and p3.turn_backs >= 1 and s.barks.size() > barks0 and lay.place_at_3d(p3.phil_body.position) == "lodg_hall",
		"레일 밖 로비 — 문턱에서 되돌림 · 돌아서기 혼잣말 (%d번 · %s)" % [p3.turn_backs, s.barks[s.barks.size() - 1] if s.barks.size() > 0 else "-"])
	# 집중 모드(기다리기만)면 이동 키 잠금
	s.rail.use_rows([_rail_row("lodg_rm1|lodg_hall", {"only": "wait", "wait_until": 6 * 60 + 40})])
	s.rail.update()
	p3.play.refresh()
	_check(not p3.can_walk() and s.rail.move_block() != "", "집중 모드면 이동 키 잠금 (%s)" % s.rail.move_block())
	s.rail.use_rows([])
	s.rail.update()
	# [E] 말 걸기: 숙소1의 라디오 곁
	_walk_to(p3, lay.ref_point("lodg_rm1"))
	p3._update_view(DT)
	var radio: Node3D = p3.npc_nodes.get("radio", null)
	var talk_kind: String = ""
	if radio != null:
		_walk_to(p3, Vector2(radio.position.x, radio.position.z) + Vector2(0.9, 0.0))
		talk_kind = str(p3.rep_action().get("kind", ""))
	_check(talk_kind == "talk" and p3.nearest_person() == "radio", "라디오 곁 [E] = 말 걸기 (%s)" % talk_kind)
	# [E] 기다리기: 의자 근처에서만
	var seat: Vector2 = lay.spot_pos("lodg_rm1", "seat_chair")
	_walk_to(p3, seat + Vector2(0.0, 0.8))
	p3.update_near()
	var rep: Dictionary = p3.rep_action()
	_check(p3.play.seat_near and str(rep.get("kind", "")) == "wait", "의자 근처 [E] = 기다리기 (%s)" % str(rep.get("label", "-")))
	p3.press_e()
	_check(s.phil.action == "wait" and not p3.can_walk(), "기다리는 중 — 이동 키 잠금 (%s)" % s.phil.action)
	p3.move_input = Vector2(1, 0)
	p3._physics_process(DT)
	p3.move_input = Vector2.ZERO
	_check(s.phil.action == "idle", "기다리다 이동 키 → 기다리기 멈춤")
	_walk_to(p3, lay.ref_point("lodg_rm1") + Vector2(0.0, 3.5))
	p3.update_near()
	p3.play.refresh()
	var far_wait: bool = false
	for c: Node in p3.play._acts.get_children():
		if c is Button and (c as Button).text.contains("의자 가까이"):
			far_wait = (c as Button).disabled
	_check(not p3.play.seat_near and far_wait, "의자에서 멀면 목록의 기다리기 버튼이 꺼짐 (의자 가까이)")
	# 자동 이동 보간 (레일 go = auto와 같은 phil_walk) — 걷는 동안 이동 키 잠금 · 끝나면 도착 장소 안
	# 시작: 1분 처리 안에서 phil_walk(레일 자동 이동과 같음) → 처리가 끝나면 now = 시작 분 + 1 — 이때 화면은 아직 출발점이어야 함 (1분 점프 없음)
	var p0: Vector3 = p3.phil_body.position
	s.phil_walk("lodg_lobby", "auto")
	s.step()
	p3._update_view(DT)
	var jump0: float = p3.phil_body.position.distance_to(p0)
	_check(jump0 < 0.05, "자동 이동 첫 분 — 출발점에서 시작 (처음 위치와 %.2f m)" % jump0)
	# 분 사이: 진행률 0.5면 이번 분 위치와 다음 분 위치 사이 (분마다 멈췄다 뛰지 않음)
	var spm: float = Data.cfg_float("sec_per_min")
	p3.play.speed = 1
	p3.play._acc = spm * 0.5
	p3._update_view(DT)
	var half: Vector3 = p3.phil_body.position
	p3.play._acc = spm * 0.999
	p3._update_view(DT)
	var end1: Vector3 = p3.phil_body.position
	var ha: float = p0.distance_to(half)
	var hb: float = half.distance_to(end1)
	_check(ha > 0.2 and hb > 0.2 and absf(ha - hb) < 0.25 * (ha + hb), "분 사이 보간 — 진행률 0.5 위치가 그 분 처음과 끝 사이 가운데쯤 (%.2f m · %.2f m)" % [ha, hb])
	p3.play._acc = 0.0
	p3.play.speed = 0
	var mid_ok: bool = false
	var steps: int = 0
	var goal: Vector2 = lay.ref_point("lodg_lobby")
	var last_d: float = INF
	var closer: bool = true
	while s.phil.moving and steps < 30:
		steps += 1
		var d: float = Vector2(p3.phil_body.position.x, p3.phil_body.position.z).distance_to(goal)
		closer = closer and d <= last_d + 0.01
		last_d = d
		mid_ok = mid_ok or (not p3.can_walk())
		s.step()
		p3._update_view(DT)
	p3._update_view(DT)
	_check(mid_ok and closer and s.phil.place == "lodg_lobby" and lay.place_at_3d(p3.phil_body.position) == "lodg_lobby",
		"자동 이동 — 걷는 동안 잠금 · 경로 보간 · 끝나면 로비 안 (%d분)" % steps)
	# 순간 이동 (효과 인물.place = 장소와 같음) → entry로 옮김
	s.phil.place = "police_station"
	p3._update_view(DT)
	_check(lay.place_at_3d(p3.phil_body.position) == "police_station", "순간 이동 → 그 장소 entry (%s)" % lay.place_at_3d(p3.phil_body.position))
	_close(p3)

# ── 3. 목록 창 ──

func _list_pause() -> void:
	print("3. 목록 창")
	var p3: Play3D = await _open(false)
	var s: Sim = p3.play.sim
	s.rail.use_rows([])
	var seat: Vector2 = p3.town.layout.spot_pos("lodg_rm1", "seat_chair")
	# 목록 창 (2026-12-18 사용자 의견): 떠 있는 동안 시간 멈춤 · 이동 잠금 · 목록에서 행동하면 닫히고 다시 흐름
	_walk_to(p3, seat + Vector2(0.0, 0.8))
	p3.update_near()
	var spm0: float = Data.cfg_float("sec_per_min")
	p3.play.speed = 1
	p3.play._acc = spm0 * 0.4
	var t_before: int = s.now
	var frac_before: float = p3.play.minute_frac()
	# [E]는 할 것이 없으면 아무것도 안 함 — 목록을 열지 않음 (2026-12-18: E 길게 → R로 나눔)
	var away: Vector2 = p3.town.layout.ref_point("lodg_rm1") + Vector2(0.0, 3.5)
	var here0: Vector3 = p3.phil_body.position
	p3.phil_body.position = Town.to3(away)
	p3.update_near()
	var nothing: bool = p3.rep_action().is_empty()
	p3.press_e()
	_check(nothing and not p3.play.list_open and p3.prompt.text.begins_with("[R]"), "할 것이 없을 때 [E] → 목록 안 열림 · 안내 「%s」" % p3.prompt.text)
	p3.phil_body.position = here0
	p3.update_near()
	p3.press_r()
	p3.play._process(spm0 * 5.0)
	_check(p3.play.list_open and s.now == t_before and absf(p3.play.minute_frac() - frac_before) < 0.001 and not p3.can_walk() and p3.play.badge_text().contains("시간 멈춤"),
		"[R] 목록 창이 떠 있으면 시간 멈춤 (%s 그대로 · 분 안 %.1f 그대로) · 이동 잠금 · 표시" % [Sim.clock(s.now), frac_before])
	p3.press_r()
	p3.play._process(spm0 * 1.0)
	_check(not p3.play.list_open and s.now == t_before + 1 and p3.can_walk(), "[R]로 목록을 닫으면 다시 흐름 (%s)" % Sim.clock(s.now))
	p3.press_r()
	var wait_btn: Button = null
	for c: Node in p3.play._acts.get_children():
		if c is Button and (c as Button).text.contains("+10분") and not (c as Button).disabled:
			wait_btn = c
	if wait_btn != null:
		wait_btn.pressed.emit()
	_check(wait_btn != null and s.phil.action == "wait" and not p3.play.list_open, "목록에서 행동(기다리기 +10분) → 목록 닫힘 · 시간 다시 흐름")
	_close(p3)


# ── 4. 침대 근처 [E] 잠자기 → 시간 창 (SL3 · 2026-12-18 결정 — [일어나기] 없음) ──

func _sleep_e() -> void:
	print("4. 침대 [E] → 잠 시간 창")
	var p3: Play3D = await _open(false)
	var play: PlayText = p3.play
	var s: Sim = play.sim
	s.rail.use_rows([_rail_row("", {"sleep": "window"})])
	s.step()
	s.now = 20 * 60
	p3._snap_phil()
	p3._bed_near = true
	play.refresh()
	var r: Dictionary = p3.rep_action()
	p3.press_e()
	var opened: bool = play.overlay == "sleep" and play.sleep_buttons.size() > 2
	play.sleep_buttons[1].pressed.emit()  # 1시간 → 21:00
	_check(str(r.get("kind", "")) == "sleep" and opened and s.now == 21 * 60 and not s.phil.sleeping and p3.rep_action().get("kind", "") != "wake",
		"침대 근처 [E] 「%s」 → 시간 창 → 「1시간」 → 누르자마자 %s · 깨어남" % [str(r.get("label", "")), Sim.clock(s.now)])
	_close(p3)


func _items_3d() -> void:
	print("5. 바닥 아이템 · [E] 줍기 · 보관함 열기 · 발밑에 버리기")
	var p3: Play3D = await _open(false)
	var play: PlayText = p3.play
	play.game.mem["rail_stage"] = 7
	play._start_day()
	p3._snap_phil()
	p3.sync_items()
	var pencil: Node3D = null
	for n: Node3D in p3.item_nodes:
		if str(n.get_meta("item")) == "pencil":
			pencil = n
	var at_desk: Vector3 = p3.town.spot_3d("lodg_rm1", "i_desk")
	_check(pencil != null and Vector2(pencil.position.x, pencil.position.z).distance_to(Vector2(at_desk.x, at_desk.z)) < 0.5,
		"바닥 아이템 상자 — 연필이 책상 spot(i_desk)에")
	var safe: Vector3 = p3.town.spot_3d("lodg_rm1", "i_safe")
	_walk_to(p3, Vector2(safe.x, safe.z))
	p3.update_near()
	var rb: Dictionary = p3.rep_action()
	if str(rb.get("kind", "")) == "box":
		p3.press_e()
	var box_open: bool = play.item_open == "box_lodg_rm1_safe" and not p3.can_walk()
	play.close_items()
	_walk_to(p3, Vector2(at_desk.x, at_desk.z))
	p3.update_near()
	var r: Dictionary = p3.rep_action()
	p3.press_e()
	p3.sync_items()
	var gone: bool = true
	for n: Node3D in p3.item_nodes:
		gone = gone and str(n.get_meta("item")) != "pencil"
	_check(str(rb.get("kind", "")) == "box" and box_open and str(r.get("kind", "")) == "pickup" and play.sim.items.count("phil", "pencil") == 1 and gone,
		"금고 spot 근처 [E] 「%s」 → 보관함 창(걷기 잠금) · 책상 근처 [E] 「%s」 → 소지품 · 상자 사라짐" % [str(rb.get("label", "")), str(r.get("label", ""))])
	_push(p3, Vector2(1, 0), 20)
	var feet: Vector3 = p3.phil_body.position
	play.open_bag()
	(play.item_buttons["drop:pencil"] as Button).pressed.emit()
	play.close_items()
	p3.sync_items()
	var near_feet: bool = false
	for n: Node3D in p3.item_nodes:
		if str(n.get_meta("item")) == "pencil" and Vector2(n.position.x, n.position.z).distance_to(Vector2(feet.x, feet.z)) < 0.2:
			near_feet = true
	_check(near_feet, "소지품 창 [버리기] → 필의 발밑에 상자 (SP8-4 · 버린 자리 x·z)")
	var ned: ActorState = play.sim.actor("ned")
	ned.place = "lodg_rm1"
	ned.moving = false
	ned.shown = true
	ned.take_snapshot()
	p3.toggle_list()
	var trade_b: Button = null
	var steal_b: Button = null
	for c: Node in play._people.get_children():
		if c is Button and (c as Button).text.contains("거래"):
			trade_b = c
		if c is Button and (c as Button).text.contains("훔치기"):
			steal_b = c
	if trade_b != null:
		trade_b.pressed.emit()
	_check(trade_b != null and steal_b != null and play._people.visible and play.item_open == "trade:ned" and not p3.can_walk() and p3.rep_action().is_empty(),
		"G6c-2 [R] 목록에 [💰 거래]·[🕶 훔치기] → 교환 화면 (걷기·[E] 잠금)")
	play.close_items()
	_close(p3)


func _combat_3d() -> void:
	print("6. 전투 — [F] 공격 · 머리 위 체력 바 · 15m 벗어나면 도망")
	var p3: Play3D = await _open(false)
	var play: PlayText = p3.play
	play.game.mem["rail_stage"] = 7
	play._start_day()
	p3._snap_phil()
	var s: Sim = play.sim
	var frank: ActorState = s.actor("frank")
	frank.place = s.phil.place
	frank.moving = false
	frank.road = ""
	frank.shown = true
	frank.take_snapshot()
	p3._update_view(0.0)
	play.press_strike("punch", "frank")
	play.advance()
	play.speed = 1
	p3._update_view(0.016)
	p3.update_near()
	var bars: bool = (p3.npc_nodes["frank"].get_node("Hp") as Label3D).text.contains("█") and (p3.phil_body.get_node("Figure/Hp") as Label3D).text.contains("█")
	var hint: bool = p3.prompt.text.contains("[F] 공격")
	var n0: int = s.combat.rounds
	play.combat_key("attack")
	var round_sec: float = Data.cfg_float("sec_per_min") * 100.0 / Data.cfg_float("combat_clock_pct") / Combat.rounds_per_min()
	play._fight_3d(round_sec + 0.001)
	var hit: bool = s.combat.rounds == n0 + 1 and s.combat.lines[s.combat.lines.size() - 1].contains("필 공격")
	_check(s.combat.foe == "frank" and bars and hint and hit,
		"[👊 주먹] → 프랭크와 전투 · 머리 위 체력 바 둘 · 안내 [F]·[G]·[Space] · [F] → 다음 합에 공격 (한 합 %.2f초 · 시계 %d%%)" % [round_sec, Data.cfg_int("combat_clock_pct")])
	p3.phil_body.position = p3.npc_nodes["frank"].position + Vector3(float(Data.cfg_int("flee_distance")) + 2.0, 0, 0)
	p3._check_flee()
	var fled: bool = Array(s.combat.lines).any(func(l: String) -> bool: return l.contains("fled"))
	_check(fled and s.combat.foe == "" and frank.node() != "on__fight", "%dm 넘게 떨어짐 → 벗어남(fled) → 프랭크 노드 fail (CB6)" % Data.cfg_int("flee_distance"))
	play.speed = 0
	_close(p3)


func _bubble_3d() -> void:
	print("7. 말풍선 — 머리 위")
	var p3: Play3D = await _open(false)
	var play: PlayText = p3.play
	play.game.mem["rail_stage"] = 7
	play._start_day()
	var s: Sim = play.sim
	var guard: int = 0
	while s.now < 11 * 60 + 29 and guard < 3000:
		guard += 1
		if play.overlay != "":
			if not _press_panel(play):
				play.panel.close()
		else:
			play.advance()
	s.phil.place = s.actor("bruce").place
	s.phil.take_snapshot()
	p3._snap_phil()
	var n: int = 0
	while n < 10 and not s.overhear.bubbles.any(func(b: Dictionary) -> bool: return str(b["who"]) == "bruce" and int(b["t"]) == s.now - 1):
		n += 1
		play.advance()
	p3._update_view(0.016)
	var l: Label3D = p3.npc_nodes["bruce"].get_node("Bubble")
	_check(l.text.contains("소곤소곤"), "들린 줄이 말하는 사람(브루스) 머리 위에 — 「%s」" % l.text)
	_close(p3)


# ── G6f-3 원형 메뉴 (5.1) — 라디오 곁 [R] → 둥근 메뉴(순위 순 · 시간 멈춤 · 이동 잠금) · 숫자 키로 고르기 · 회색은 이유 · 대상 없으면 목록 창 ──
func _radial_3d() -> void:
	print("8. 원형 메뉴")
	var p3: Play3D = await _open(false)
	var s: Sim = p3.play.sim
	s.rail.use_rows([])
	s.rail.update()
	var lay: TownLayout = p3.town.layout
	_walk_to(p3, lay.ref_point("lodg_rm1"))
	p3._update_view(DT)
	var radio: Node3D = p3.npc_nodes["radio"]
	_walk_to(p3, Vector2(radio.position.x, radio.position.z) + Vector2(0.9, 0.0))
	p3._update_prompt()
	var prompt: String = p3.prompt.text
	var spm: float = Data.cfg_float("sec_per_min")
	p3.play.speed = 1
	var t0: int = s.now
	p3.press_r()
	var labels: PackedStringArray = []
	for o: Dictionary in p3.radial_opts:
		labels.append(str(o["label"]))
	p3.play._process(spm * 3.0)
	var opened: bool = p3.play.radial_open and not p3.play.list_open and s.now == t0 and not p3.can_walk() and p3._radial.visible and p3._radial.get_child_count() == labels.size() + 2
	_check(opened and labels.size() >= 2 and labels[0] == "💬 말 걸기" and Array(labels).any(func(l: String) -> bool: return l.contains("라디오 끄기")) and prompt.contains("+%d" % (labels.size() - 1)),
		"라디오 곁 [R] → 원형 메뉴 %s · 순위 순(말 걸기 50 먼저) · 시간 멈춤 · 이동 잠금 · 안내 「%s」" % [str(labels), prompt])
	var esc: InputEventKey = InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	p3._input(esc)
	var closed: bool = not p3.play.radial_open and p3.play.menu_tab() == ""
	p3.press_r()
	var k: InputEventKey = InputEventKey.new()
	k.pressed = true
	k.physical_keycode = KEY_2
	p3._input(k)
	_check(closed and not p3.play.radial_open and bool(s.world.vars.get("radio_silenced", false)), "[Esc]로 닫힘(메뉴 창 안 열림) · 숫자 2 → 라디오 끄기 (radio_silenced %s)" % str(s.world.vars.get("radio_silenced", false)))
	# 회색 — 화술이 모자라면 칭찬하기 🔒 · 누르면 혼잣말 bark · 시간 안 씀
	s.world.stats["phil"]["speech"] = 0
	s.actor("martha").snap = s.phil.public_state().duplicate()  # 마사를 필 곁에 (시험용 — 분 시작 기록만)
	var opts: Array[Dictionary] = p3.radial_options({"kind": "person", "id": "martha"})
	var gi: int = -1
	for i: int in opts.size():
		if str(opts[i]["do"]) == "act" and str(opts[i]["arg"]) == "compliment":
			gi = i
	var barks0: int = s.barks.size()
	p3.radial_subject_now = {"kind": "person", "id": "martha"}
	p3.radial_opts = opts
	p3.play.radial_open = true
	p3.radial_pick(gi)
	_check(gi >= 0 and str(opts[gi]["label"]).begins_with("🔒") and s.barks.size() == barks0 + 1 and s.barks[s.barks.size() - 1].contains("bk001_speech_low") and s.phil.action != "act",
		"회색 행동(칭찬하기 · 화술 부족) 🔒 → 누르면 필 혼잣말 %s · 시간 안 씀" % (s.barks[s.barks.size() - 1] if not s.barks.is_empty() else "-"))
	# 대상이 없으면 [R] = 목록 창
	p3.phil_body.position = Town.to3(lay.ref_point("lodg_rm1") + Vector2(0.0, 3.5))
	p3.update_near()
	p3.press_r()
	_check(not p3.play.radial_open and p3.play.list_open, "가까운 대상이 없으면 [R] = 목록 창 (스스로 죽음도 여기)")
	_close(p3)


# ── G6i 3D 봇 조종 — ideal 봇이 필을 움직이면 3D 필이 따라감 · 직접 이동·[E]·[R] 잠금 ──
func _debug_bot_3d() -> void:
	print("9. 디버그 봇 (3D)")
	var p3: Play3D = await _open(false)
	p3.play.open_debug()
	p3.play.set_debug_bot("ideal")
	var start: Vector3 = p3.phil_body.position
	var locked: bool = not p3.can_walk()
	p3.press_r()
	var no_r: bool = not p3.play.list_open and not p3.play.radial_open
	var moved_3d: float = 0.0
	var guard: int = 0
	while p3.play.sim.now < 7 * 60 + 30 and guard < 4000:
		guard += 1
		if p3.play.overlay in ["talk", "cut"]:
			p3.play._process(1.0)
		elif p3.play.overlay != "":
			break
		else:
			p3.play.advance()
		p3._update_view(DT)
		moved_3d = maxf(moved_3d, p3.phil_body.position.distance_to(start))
	_check(locked and no_r and moved_3d > 5.0 and p3.play.sim.rail.passed.size() >= 3,
		"봇 조종 중 직접 이동·[R] 잠금 · 3D 필이 봇 이동을 따라감 (최대 %.1fm · 레일 %d구간 · %s)" % [moved_3d, p3.play.sim.rail.passed.size(), p3.play.sim.phil.place])
	_close(p3)


# ── 고칠 점 1 화면 배치 — 상단 줄과 정보 칸 분리 · 폭 고정 · 글자는 자르지 않고 줄바꿈 ──
func _layout_ok(pl: PlayText) -> Dictionary:
	var top_bottom: float = pl._top.position.y + pl._top.size.y
	return {
		"w": pl._info_margin.size.x,
		"below": pl._info_margin.position.y >= top_bottom - 0.5,
		"over": pl.overflow_items(),
		"log": pl._log.size.x <= pl.info_width() + 0.5,
	}


func _layout_3d() -> void:
	print("10. 화면 배치")
	var p3: Play3D = await _open(false)
	var pl: PlayText = p3.play
	pl.debug_mode = true
	pl.list_open = true
	pl.refresh()
	pl._set_badge("bot", "🤖 봇 조종 (ideal)")  # 배지 셋 모두 (봇은 행동 줄을 숨기므로 배지만)
	var long_b: Button = pl._btn(pl._acts, "💬 아주 긴 행동 버튼 글자 — 노라 할머니의 차가 또 말썽이라는 소문을 확인하러 간다", func() -> void: pass)
	pl._say("올리브: 들었어요? 오늘 결혼식이래요. 프레드 선생님이랑 데비 씨. 아주 긴 기록 줄도 칸 안에서 줄바꿈되는지 봅니다.", Color.WHITE)
	for i: int in 3:
		await get_tree().process_frame
	var r: Dictionary = _layout_ok(pl)
	var badges: String = pl.badge_text()
	_check(float(r["w"]) <= PlayText.PANEL_MAX + 0.5 and float(r["w"]) >= PlayText.PANEL_MIN - 0.5 and bool(r["below"]) and (r["over"] as PackedStringArray).is_empty() and bool(r["log"]) and badges.contains("시간 멈춤") and badges.contains("봇 조종") and badges.contains("디버그"),
		"배지 셋을 켜도 정보 칸 폭 %dpx(400~520) · 상단 줄 아래에서 시작 · 넘치는 항목 %d개 · 기록도 칸 안 (%s)" % [int(r["w"]), (r["over"] as PackedStringArray).size(), badges])
	_check(long_b.autowrap_mode != TextServer.AUTOWRAP_OFF and long_b.get_combined_minimum_size().x <= pl.info_width() + 0.5 and long_b.get_combined_minimum_size().y > 40.0,
		"긴 행동 버튼은 자르지 않고 버튼 안에서 줄바꿈 (폭 %d · 높이 %d)" % [int(long_b.get_combined_minimum_size().x), int(long_b.get_combined_minimum_size().y)])
	var vp: Vector2 = p3.get_viewport().get_visible_rect().size
	var c: Vector2 = p3.view_center()
	_check(absf(c.x - (pl.panel_w + vp.x) * 0.5) < 0.5 and absf(p3.prompt.offset_left - pl.panel_w) < 0.5,
		"[R] 안내·원형 메뉴는 3D가 보이는 영역 가운데 (x %d · 정보 칸 %.1f · 안내 왼쪽 %.1f)" % [int(c.x), pl.panel_w, p3.prompt.offset_left])
	var h1: float = pl.top_h
	get_tree().root.content_scale_factor = 1.6  # 보이는 폭 800px — 좁은 화면·큰 글자
	for i: int in 4:
		await get_tree().process_frame
	r = _layout_ok(pl)
	var h2: float = pl.top_h
	var w2: float = pl.panel_w
	get_tree().root.content_scale_factor = 1.0  # 되돌리면 바로 다시 배치됨 — 값은 그 전에 읽음
	_check(h2 > h1 + 20.0 and absf(w2 - PlayText.PANEL_MIN) < 0.5 and bool(r["below"]) and (r["over"] as PackedStringArray).is_empty(),
		"좁은 화면 — 상단 줄이 두 줄로 넘어감(높이 %d→%d) · 정보 칸은 그 아래 · 폭 최소 %d · 넘침 %s" % [int(h1), int(h2), int(w2), str(r["over"])])
	_close(p3)


# ── 고침 2 3D 표시 — 원형 메뉴는 대상 둘레(3D 영역 안)·불투명 버튼 · 같은 자리 사람 간격·이름표 엇갈림 · 화면 크기 ──
func _marks_3d() -> void:
	print("11. 3D 표시")
	var p3: Play3D = await _open(false)
	var vp: Vector2 = p3.get_viewport().get_visible_rect().size
	_check(p3.play.size.is_equal_approx(vp),
		"PlayText가 크기 직접 지정 없이 화면에 맞음 (%s · 화면 %s) — 경고 없앰" % [p3.play.size, vp])
	var rp: Vector3 = p3.npc_nodes["radio"].position
	p3.phil_body.position = Vector3(rp.x + 0.9, p3.phil_body.position.y, rp.z)
	p3._update_view(0.0)
	var opened: bool = p3.open_radial()
	await get_tree().process_frame
	var anchor: Vector2 = p3.cam.unproject_position(p3.radial_anchor_world(p3.radial_subject_now))
	var c: Vector2 = p3.radial_center()
	var r: float = p3._radial_radius()
	var inside: bool = c.x - r - 80.0 >= p3.play.panel_w and c.x + r + 80.0 <= vp.x and c.y - r >= p3.play.top_h
	var near: bool = c.distance_to(anchor) <= r  # 대상이 둥근 메뉴 안쪽에 보임
	var solid: bool = true
	for b: Node in p3._radial.get_children():
		if b is Button:
			var sb: StyleBoxFlat = (b as Button).get_theme_stylebox("normal") as StyleBoxFlat
			solid = solid and sb != null and is_equal_approx(sb.bg_color.a, 1.0)
	_check(opened and inside and near and solid,
		"원형 메뉴는 대상(라디오) 둘레 · 3D 영역 안 · 불투명 버튼 (가운데 %s · 대상 %s)" % [c.round(), anchor.round()])
	p3.close_radial()
	var s: Sim = p3.play.sim
	var pair: Array[ActorState] = []
	for a: ActorState in s.actors:
		if not a.is_event and a.shown and not a.moving and a.place == "lodg_rm1" and pair.is_empty():
			pair.append(a)
	for a: ActorState in s.actors:
		if not a.is_event and a.shown and not a.moving and pair.size() == 1 and a != pair[0] and a.id != "radio":
			pair.append(a)
	var ok: bool = pair.size() == 2
	if ok:
		for a: ActorState in pair:
			a.place = "lodg_rm1"
			a.pc = -1  # 둘 다 entry — 같은 자리
		p3._update_view(0.0)
		var n0: Node3D = p3.npc_nodes[pair[0].id]
		var n1: Node3D = p3.npc_nodes[pair[1].id]
		var gap: float = Vector2(n0.position.x, n0.position.z).distance_to(Vector2(n1.position.x, n1.position.z))
		var y0: float = (n0.get_node("Name") as Label3D).position.y
		var y1: float = (n1.get_node("Name") as Label3D).position.y
		var b0: float = (n0.get_node("Bubble") as Label3D).position.y
		var b1: float = (n1.get_node("Bubble") as Label3D).position.y
		_check(gap >= Play3D.STACK_GAP - 0.05 and absf(y0 - y1) >= 0.3 and absf(b0 - b1) >= 0.7,
			"같은 자리 두 사람(%s·%s) — 간격 %.2fm · 이름표 높이 %.2f/%.2f · 말풍선 %.2f/%.2f" % [pair[0].id, pair[1].id, gap, y0, y1, b0, b1])
	else:
		_check(false, "같은 자리 시험용 두 사람을 못 찾음")
	_close(p3)
