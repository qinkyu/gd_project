class_name Play3D
extends Node3D
## 3D 플레이 (G5b) — 회색 박스 마을(Town) 위에서 필을 직접 걷게 함 · 시간·규칙·창은 PlayText(3D 모드)를 그대로 겹쳐 씀 (⭐11)
## 규칙은 새로 만들지 않음 — 입력은 Sim의 필 함수만: 경계 넘기 phil_cross · 말 걸기·행동·기다리기·잠은 PlayText press_*
##  - 카메라: 약 55° 비스듬히 따라가는 3인칭 · 휠 확대 (⭐6)
##  - 조작: WASD·화살표 4 m/s · 벽·잠긴 문짝은 충돌 (⭐7) · 대화·컷신·자동 이동·hurry·집중 모드·기다리기·잠 중에는 이동 키 잠금 (⭐8)
##  - 필 위치: 서 있는 곳의 장소(RM10)가 바뀌면 phil_cross → 도착 기록 / 레일 밖이면 문턱에서 되돌리고 돌아서기 혼잣말 (⭐8)
##    시뮬레이션이 필을 걷게 하면(자동 이동·hurry·escort) 내비게이션 경로 위로 보간 · 순간 이동(체포 등)은 그 장소 entry로
##  - NPC: 캡슐 + 이름표 · 머묾 = 노드 spot(없으면 entry) · 걷기 = 경로 위 진행률 (1분 처리 결과만 따름, ⭐9)
##  - [E] = 대표 행동(말 걸기 등 — 할 것이 없으면 아무것도 안 함) · [R] = 사람·행동 목록 창 열기/닫기(떠 있는 동안 시간 멈춤·이동 잠금, 목록에서 행동하면 닫힘)
##    기다리기는 의자 근처, 잠은 침대 근처 (⭐10 — 2026-12-18 사용자 의견으로 E 길게 → R로 나눔)
##  - 아이템 (G6b-2): 바닥 아이템 = 작은 상자 + 이름표 (버린 자리 x·z 또는 아이템 spot) · 가까이 가면 [E] 줍기 · 보관함 spot 근처 [E] 열기 · [I] 소지품
## 실행 인자: PlayText와 같음 (-- --skip-opening · --stage N · --to HH:MM · --stop-at-talk) + --list = 목록 창을 연 채

const WALK_SPEED: float = 4.0
const TALK_RANGE: float = 3.0
const NEAR_SPOT: float = 2.0  # 의자·침대 근처
const TURN_COOL: float = 1.5  # 돌아서기 혼잣말 간격 (초)
const SETTLE_SPEED: float = 6.0  # 머물 자리로 다가가는 속도

var town: Town
var play: PlayText
var phil_body: CharacterBody3D
var cam: Camera3D
const STACK_GAP: float = 1.2  # 같은 자리에 선 사람 사이 (전 0.7m — 이름표가 겹침 · 고침 2)
const STACK_NAME_LIFT: float = 0.35  # n번째 사람의 이름표를 이만큼씩 위로
const STACK_BUBBLE_LIFT: float = 0.8  # 말풍선은 이만큼씩
var cam_dist: float = 14.0
var cam_pitch: float = 55.0
var prompt: Label
var npc_nodes: Dictionary[String, Node3D] = {}
var turn_backs: int = 0  # 문턱에서 돌아선 횟수 (시험)
var crossings: PackedStringArray = []  # 경계 넘기 기록 "HH:MM 장소" (시험)
var move_input: Vector2 = Vector2.ZERO  # 시험이 직접 넣는 이동 입력 (비면 키보드)
var auto_input: bool = false  # 시험 — 키보드를 읽지 않음
var play_opening: bool = true  # 새 게임 컷신 (시험은 끔)
var play_wake: bool = true  # 06:00 기상 반응 (시험은 끔)

var _last_ok: Vector3 = Vector3.ZERO
var _turn_cool: float = 0.0
var _shake: Dictionary[String, float] = {}  # 인물 id → 흔들림이 끝나는 실제 시각 (맞음 · G6d-2 회색 박스 연출)
var _hp_seen: Dictionary[String, int] = {}  # 인물 id → 지난 프레임 건강 (줄면 흔듦)
var _legs: Dictionary[String, Dictionary] = {}  # 인물 id → {key, path: PackedVector3Array, len}
var _seat_near: bool = false
var _bed_near: bool = false
var item_nodes: Array[Node3D] = []  # 바닥 아이템 상자 (시험)
var _items_sig: String = ""
var _items_root: Node3D


func _ready() -> void:
	Settings.ensure()  # 이동·상호작용 키 (G6f-2)
	town = Town.new()
	add_child(town)
	town.build(TownLayout.from_data())
	_add_light()
	_items_root = Node3D.new()
	_items_root.name = "GroundItems"
	add_child(_items_root)
	phil_body = _make_phil()
	add_child(phil_body)
	cam = Camera3D.new()
	cam.far = 500.0
	cam.fov = 50.0
	add_child(cam)
	var ui: CanvasLayer = CanvasLayer.new()
	add_child(ui)
	play = PlayText.new()
	play.mode_3d = true
	play.phil3d_get = func() -> Dictionary:  # 저장할 3D 위치·방향 (SV4)
		return {"x": phil_body.position.x, "z": phil_body.position.z, "r": (phil_body.get_node("Figure") as Node3D).rotation.y}
	play.play_opening = play_opening
	play.play_wake = play_wake
	ui.add_child(play)
	# CanvasLayer 아래 — 앵커·오프셋으로 화면에 맞춤 (size를 직접 넣으면 "non-equal opposite anchors" 경고 · 고침 2)
	play.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt = Label.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.anchor_left = 0.0
	prompt.anchor_right = 1.0
	prompt.offset_left = play.panel_w
	prompt.offset_top = -64
	prompt.offset_bottom = -24
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 8)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(prompt)
	play.layout_changed.connect(_fit_overlays)  # 정보 칸 폭이 바뀌면 [R] 안내·원형 메뉴를 3D 영역 가운데로
	play.rewound.connect(func() -> void:  # 책갈피 불러오기 — 그 순간의 장소에 세움
		_legs.clear()
		_snap_phil())
	_snap_phil()
	if not play.loaded_phil3d.is_empty() and play.sim != null and not play.sim.phil.moving:
		var p: Dictionary = play.loaded_phil3d  # 이어하기 — 저장된 자리에 세움 (SV4) · 장소가 맞을 때만
		var pos: Vector3 = Vector3(float(p["x"]), phil_body.position.y, float(p["z"]))
		if town.layout.place_at_3d(pos) == play.sim.phil.place:
			phil_body.position = pos
			_last_ok = pos
			(phil_body.get_node("Figure") as Node3D).rotation.y = float(p.get("r", 0.0))
	_update_view(0.0)
	if OS.get_cmdline_user_args().has("--list"):
		toggle_list()  # 화면 확인용 — 목록 창을 연 채 시작
	if OS.get_cmdline_user_args().has("--radial") and npc_nodes.has("radio"):
		var rp: Vector3 = npc_nodes["radio"].position  # 화면 확인용 — 라디오 곁에서 원형 메뉴
		phil_body.position = Vector3(rp.x + 0.9, phil_body.position.y, rp.z)
		_update_view(0.0)
		open_radial()


func _add_light() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	add_child(sun)
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.18, 0.2, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.7)
	env.environment = e
	add_child(env)


func _make_phil() -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	body.name = "Phil"
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body.collision_layer = 0
	body.collision_mask = 1 << (Town.LAYER_WALL - 1)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	shape.shape = cap
	shape.position.y = 0.85
	body.add_child(shape)
	body.add_child(_figure("필", Color(0.25, 0.45, 0.95)))
	return body


## 캡슐 + 이름표 (필·NPC 공용)
func _figure(label: String, c: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Figure"
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.7
	mi.mesh = cm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	mi.material_override = m
	mi.position.y = 0.85
	root.add_child(mi)
	var l: Label3D = Label3D.new()
	l.name = "Name"
	l.text = label
	l.font_size = 64
	l.pixel_size = 0.006
	l.position.y = 2.1
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 10
	l.no_depth_test = true
	root.add_child(l)
	var hp: Label3D = Label3D.new()  # 머리 위 체력 바 (싸우는 동안만 · CB5)
	hp.name = "Hp"
	hp.font_size = 48
	hp.pixel_size = 0.006
	hp.position.y = 2.7
	hp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp.outline_size = 8
	hp.no_depth_test = true
	hp.modulate = Color(1.0, 0.45, 0.4)
	root.add_child(hp)
	var bub: Label3D = Label3D.new()  # 머리 위 말풍선 (7.2 · 들린 줄만 · G6e-2)
	bub.name = "Bubble"
	bub.font_size = 44
	bub.pixel_size = 0.006
	bub.position.y = 3.0
	bub.width = 520.0
	bub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bub.outline_size = 10
	bub.no_depth_test = true
	bub.modulate = Color(0.95, 1.0, 0.9)
	root.add_child(bub)
	return root


func sim() -> Sim:
	return play.sim


# ── 매 물리 프레임: 이동 · 경계 · 보간 ──

func _physics_process(delta: float) -> void:
	if play.sim == null:
		return
	_sync_doors()
	var dir: Vector2 = move_input if auto_input else _read_keys()
	_check_flee()
	if dir != Vector2.ZERO and can_walk():
		walk_step(dir, delta)
	elif dir != Vector2.ZERO and play.sim.phil.action == "wait" and play.overlay == "" and not play.list_open and not play.radial_open:
		play.sim.phil_stop_wait()  # 기다리다 걸음 — 텍스트의 phil_go처럼 멈춤
		play.refresh()
	else:
		phil_body.velocity = Vector3.ZERO
	_update_view(delta)


func _process(_delta: float) -> void:
	if play.sim == null:
		return
	sync_items()
	_update_prompt()


# ── 바닥 아이템 (EQ6 · SP8 · G6b-2) ──

## 바닥 아이템이 바뀌었으면 상자를 다시 놓음
func sync_items() -> void:
	var sig: String = JSON.stringify(JSON.from_native(play.sim.items.ground))
	if sig == _items_sig:
		return
	_items_sig = sig
	for n: Node3D in item_nodes:
		n.queue_free()
	item_nodes.clear()
	for pid: Variant in play.sim.items.ground:
		var used: Dictionary = {}
		for e: Dictionary in play.sim.items.ground[pid]:
			var pos: Vector3 = item_pos(str(pid), e)
			var key: String = "%.1f,%.1f" % [pos.x, pos.z]
			var k: int = int(used.get(key, 0))
			used[key] = k + 1
			pos += Vector3(0.45 * k, 0, 0)  # 같은 자리에 여럿이면 옆으로
			var node: Node3D = _item_box(str(e["item"]), int(e["n"]))
			node.position = pos
			node.set_meta("item", str(e["item"]))
			node.set_meta("place", str(pid))
			_items_root.add_child(node)
			item_nodes.append(node)


## 바닥 아이템 자리 — 3D에서 버린 자리(x·z) · 아니면 아이템 spot (없으면 장소 기준점)
func item_pos(pid: String, e: Dictionary) -> Vector3:
	if e.has("x"):
		return Vector3(float(e["x"]), 0.0, float(e["z"]))
	return town.spot_3d(pid, str(e.get("spot", "i_entry")))


func _item_box(item: String, n: int) -> Node3D:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.35, 0.25, 0.35)
	mi.mesh = bm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.75, 0.25)
	mi.material_override = m
	mi.position.y = 0.13
	root.add_child(mi)
	var l: Label3D = Label3D.new()
	l.text = PlayNames.target(item) + ("" if n == 1 else " ×%d" % n)
	l.font_size = 48
	l.pixel_size = 0.005
	l.position.y = 0.6
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 8
	l.modulate = Color(1.0, 0.9, 0.6)
	root.add_child(l)
	return root


## 필 근처(NEAR_SPOT)의 가장 가까운 바닥 아이템 — 이 장소 것만
func nearest_item() -> String:
	var best: String = ""
	var best_d: float = NEAR_SPOT
	for n: Node3D in item_nodes:
		if str(n.get_meta("place")) != play.sim.phil.place:
			continue
		var d: float = Vector2(n.position.x, n.position.z).distance_to(Vector2(phil_body.position.x, phil_body.position.z))
		if d <= best_d:
			best_d = d
			best = str(n.get_meta("item"))
	return best


## 필 근처의 손 닿는 보관함 (보관함 spot · 차 안은 열린 문 앞이면 거리 없이)
func nearest_box() -> String:
	var best: String = ""
	var best_d: float = NEAR_SPOT
	for box: String in play.near_boxes():
		var row: Dictionary = Data.row("container", box)
		if str(row.get("place", "")) != play.sim.phil.place:
			return box  # 차 밖에서 — 문 앞이면 바로
		var p: Vector3 = town.spot_3d(str(row["place"]), str(row.get("spot", "")))
		var d: float = Vector2(p.x, p.z).distance_to(Vector2(phil_body.position.x, phil_body.position.z))
		if d <= best_d:
			best_d = d
			best = box
	return best


func _read_keys() -> Vector2:
	var v: Vector2 = Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		v.x -= 1
	if Input.is_action_pressed("move_right"):
		v.x += 1
	if Input.is_action_pressed("move_up"):
		v.y -= 1
	if Input.is_action_pressed("move_down"):
		v.y += 1
	return v.normalized()


## 필이 직접 걸을 수 있는가 (⭐8 — 창·하루 끝·대화·컷신·데려감·행동·잠 · 시뮬레이션이 걷게 함 · 자동 이동 구간 · 집중 모드 · 기다리기)
func can_walk() -> bool:
	var s: Sim = play.sim
	if play.overlay != "" or play.day_over or play.list_open or play.radial_open or play.item_open != "" or play.bookmark_open or s.phil_block() != "" or s.phil.moving or play.debug_bot != null:
		return false  # 봇 조종 중(G6i)에도 잠금  # 목록·소지품·책갈피 창이 떠 있으면 시간이 멈추므로 걷기도 잠금
	if s.rail.move_block() != "":
		return false
	return s.phil.action not in ["wait", "sleep"]


## 이동 한 걸음 (키보드·시험 공용) — 충돌 뒤 장소가 바뀌었으면 phil_cross
func walk_step(dir: Vector2, delta: float) -> void:
	_turn_cool = maxf(0.0, _turn_cool - delta)
	phil_body.velocity = Vector3(dir.x, 0, dir.y).normalized() * WALK_SPEED
	var motion: Vector3 = phil_body.velocity * delta
	var col: KinematicCollision3D = phil_body.move_and_collide(motion)
	if col != null:
		# 벽을 따라 미끄러짐
		var rest: Vector3 = col.get_remainder().slide(col.get_normal())
		rest.y = 0.0
		phil_body.move_and_collide(rest)
	phil_body.position.y = 0.0
	if Vector2(dir.x, dir.y) != Vector2.ZERO:
		(phil_body.get_node("Figure") as Node3D).rotation.y = atan2(-dir.x, -dir.y)
	_check_cross()


## 서 있는 곳의 장소(RM10)가 시뮬레이션의 필 장소와 다르면 넘김 — 거절이면 문턱 안쪽으로 되돌림
func _check_cross() -> void:
	var s: Sim = play.sim
	var here: String = town.layout.place_at_3d(phil_body.position)
	if here == s.phil.place:
		_last_ok = phil_body.position
		return
	if here == "" or _turn_cool > 0.0:
		phil_body.position = _last_ok  # 걸을 곳 밖(맵 가장자리) · 방금 돌아섬
		return
	var r: String = s.phil_cross(here)
	if r == "":
		_last_ok = phil_body.position
		crossings.append("%s %s" % [Sim.clock(s.now), here])
		play._collect()
		play.refresh()
		return
	phil_body.position = _last_ok
	if r == "turn_back":
		turn_backs += 1
		_turn_cool = TURN_COOL
		play._collect()
		play.refresh()


## 잠긴 장소의 문짝만 충돌 — 필이 열쇠를 가졌거나 그 장소 안에 있으면(안에서는 열고 나감) 열림 (system 3.1 · KY)
func _sync_doors() -> void:
	var s: Sim = play.sim
	var inside: String = s.phil.place
	for pid: String in town.door_bodies:
		var state: String = str(s.world.doors.get(pid, "open"))
		var locked: bool = state == "sealed" or (state == "locked" and not s.world.has_key("phil", pid))
		if inside == pid:
			locked = false
		if town.is_locked(pid) != locked:
			town.set_locked(pid, locked)


# ── 보간 (⭐9) ──

func _update_view(delta: float) -> void:
	var s: Sim = play.sim
	if s == null:
		return
	var frac: float = play.minute_frac()
	# 필 — 시뮬레이션이 걷게 하면 경로 위로, 순간 이동이면 entry로, 기다리기·잠은 의자·침대로
	if s.phil.moving:
		phil_body.position = _leg_pos(s.phil, phil_body.position, frac)
		_last_ok = phil_body.position
	else:
		_legs.erase("phil")
		var here: String = town.layout.place_at_3d(phil_body.position)
		if here != s.phil.place:
			_snap_phil()
		else:
			var rest: String = ""
			if s.phil.sleeping:
				rest = "bed_"
			elif s.phil.action == "wait":
				rest = "seat_"
			if rest != "":
				var spot: Vector3 = _nearest_spot(s.phil.place, rest, phil_body.position)
				if not is_nan(spot.x):
					phil_body.position = phil_body.position.move_toward(spot, SETTLE_SPEED * maxf(delta, 0.016))
					_last_ok = phil_body.position
	# NPC
	var slot: Dictionary[String, int] = {}
	for a: ActorState in s.actors:
		if a.is_event:
			continue
		var node: Node3D = _npc_node(a.id)
		node.visible = a.shown
		if not a.shown:
			continue
		if a.moving:
			node.position = _leg_pos(a, node.position, frac)
			_stack(node, 0)
		else:
			_legs.erase(a.id)
			var target: Vector3 = _stay_pos(a)
			var key: String = "%.2f,%.2f" % [target.x, target.z]
			var n: int = slot.get(key, 0)
			slot[key] = n + 1
			if n > 0:
				target += Vector3(STACK_GAP, 0, 0).rotated(Vector3.UP, n * 2.1)
			_stack(node, n)
			if node.position.distance_to(target) > 30.0 or delta == 0.0:
				node.position = target
			else:
				node.position = node.position.move_toward(target, SETTLE_SPEED * maxf(delta, 0.016))
	_update_fight()
	_update_bubbles()
	# 카메라 (⭐6)
	var back: Vector3 = Vector3(0, sin(deg_to_rad(cam_pitch)), cos(deg_to_rad(cam_pitch))) * cam_dist
	cam.position = phil_body.position + back
	cam.look_at(phil_body.position + Vector3(0, 1.0, 0), Vector3.UP)


## 같은 자리 n번째 사람 — 이름표·체력 바·말풍선을 조금씩 높여 겹치지 않게 (고침 2)
func _stack(node: Node3D, n: int) -> void:
	var lift: int = mini(n, 3)
	var nm: Label3D = node.get_node_or_null("Name")
	if nm == null:
		return
	nm.position.y = 2.1 + STACK_NAME_LIFT * lift
	(node.get_node("Hp") as Label3D).position.y = 2.7 + STACK_NAME_LIFT * lift
	(node.get_node("Bubble") as Label3D).position.y = 3.0 + STACK_BUBBLE_LIFT * lift


func _npc_node(id: String) -> Node3D:
	if not npc_nodes.has(id):
		var n: Node3D = _figure(PlayNames.person(id), Color(0.85, 0.45, 0.3))
		n.name = "Npc_" + id
		add_child(n)
		npc_nodes[id] = n
		var a: ActorState = play.sim.actor(id)
		n.position = _stay_pos(a) if a != null else Vector3.ZERO
	return npc_nodes[id]


## 머무는 자리 — 지금 노드의 spot (없으면 entry) · {self.bed}는 그 사람 침대
func _stay_pos(a: ActorState) -> Vector3:
	var spot: String = ""
	if a.pc >= 0 and a.pc < a.rows.size():
		spot = str(a.rows[a.pc].get("spot", ""))
	if spot == "{self.bed}":
		spot = a.bed
	return town.spot_3d(a.place, spot if spot != "" else "entry")


## 걷는 사람의 위치 — 이번 구간 경로(지금 위치 → 도착 장소 entry) 위 진행률
func _leg_pos(a: ActorState, current: Vector3, frac: float) -> Vector3:
	var key: String = "%s|%d|%d|%d" % [a.leg_to(), a.path_i, a.leg_start, a.leg_end]
	var leg: Dictionary = _legs.get(a.id, {})
	if leg.is_empty() or str(leg["key"]) != key:
		var to: Vector2 = town.layout.ref_point(a.leg_to())
		var path: PackedVector3Array = town.nav_path(Vector2(current.x, current.z), to)
		if path.is_empty():
			path = PackedVector3Array([current, Town.to3(to)])
		var total: float = 0.0
		for i: int in range(1, path.size()):
			total += path[i - 1].distance_to(path[i])
		leg = {"key": key, "path": path, "len": total}
		_legs[a.id] = leg
	# 화면 시각 = 방금 처리한 분(now - 1) + 분 안 진행률 — Sim.step은 처리 끝에 now를 1 올리므로
	# now를 그대로 쓰면 걷기 시작 분에 1분어치 점프함 (2026-12-18 사용자 발견)
	var span: float = maxf(1.0, float(a.leg_end - a.leg_start))
	var t: float = clampf((float(play.sim.now - 1 - a.leg_start) + frac) / span, 0.0, 1.0)
	return _along(leg["path"], float(leg["len"]) * t)


static func _along(path: PackedVector3Array, d: float) -> Vector3:
	var left: float = d
	for i: int in range(1, path.size()):
		var seg: float = path[i - 1].distance_to(path[i])
		if left <= seg and seg > 0.0:
			var p: Vector3 = path[i - 1].lerp(path[i], left / seg)
			return Vector3(p.x, 0, p.z)
		left -= seg
	var last: Vector3 = path[path.size() - 1]
	return Vector3(last.x, 0, last.z)


## 필을 시뮬레이션 장소로 옮김 (새 하루·순간 이동) — 자는 중이면 침대, 아니면 entry
func _snap_phil() -> void:
	var s: Sim = play.sim
	if s == null:
		return
	var pos: Vector3 = town.spot_3d(s.phil.place, "entry")
	if s.phil.sleeping:
		var bed: Vector3 = _nearest_spot(s.phil.place, "bed_", pos)
		if not is_nan(bed.x):
			pos = bed
	phil_body.position = pos
	_last_ok = pos


## 그 장소에서 이름이 prefix로 시작하는 가장 가까운 spot (없으면 NAN)
func _nearest_spot(pid: String, prefix: String, from: Vector3) -> Vector3:
	var best: Vector3 = Vector3(NAN, NAN, NAN)
	var best_d: float = INF
	for sp: Dictionary in town.layout.spots:
		if sp["place"] != pid or not str(sp["name"]).begins_with(prefix):
			continue
		var p: Vector3 = Town.to3(sp["pos"])
		var d: float = p.distance_to(from)
		if d < best_d:
			best_d = d
			best = p
	return best


# ── 상호작용 (⭐10) ──

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = maxf(5.0, cam_dist * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = minf(45.0, cam_dist * 1.1)
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.is_action_pressed("interact"):  # 입력 동작 (G6f-2 — 설정에서 키를 바꿈)
			press_e()
		elif event.is_action_pressed("list"):
			press_r()
		elif event.is_action_pressed("attack"):
			play.combat_key("attack")  # 전투 — 다음 합에 공격 (G6d ⭐4)
		elif event.is_action_pressed("dodge"):
			play.combat_key("dodge")  # 전투 — 다음 합에 구르기 (방어는 누르는 동안)


## [R] — 목록 창 열기/닫기 (대화·컷신·하루 끝 창이 떠 있으면 무시)
func press_r() -> void:
	if play.debug_bot != null:
		return  # 봇 조종 중 — 필 입력 잠금 (G6i)
	if play.radial_open:
		close_radial()
		return
	if play.overlay != "" or play.day_over or play.item_open != "" or play.bookmark_open:
		return
	if not play.list_open and open_radial():
		return  # 가까운 대상이 있으면 원형 메뉴 (5.1 · G6f-3) · 없으면 목록 창
	toggle_list()


# ── 원형 메뉴 (5.1 · G6f-3) — [R] = 가까운 대상(사람 > 바닥 아이템 > 보관함)의 행동을 둥글게 · 떠 있는 동안 시간 멈춤 ──
## 순서 = 대표 순위(높은 것부터 · 같으면 행 순서) · 할 수 없는 것은 회색 — 누르면 이유(행동의 locked면 필 혼잣말 bark)
## 고르기: 마우스 · 숫자 키 1~9 · 닫기: [R]·[Esc] · 스스로 죽음은 대상 없는 목록 창 그대로 (G6f ⭐11)

var radial_subject_now: Dictionary = {}  # 열려 있는 원형 메뉴의 대상 {kind, id}
var radial_opts: Array[Dictionary] = []  # {label, gray, do, arg, target, prio}
var _radial: Control
var _radial_count_key: String = ""  # 안내 "+n" 셈 — 대상·분이 바뀔 때만 다시
var _radial_count: int = 0


## 지금 [E]·[R]의 대상 — 사람 > 바닥 아이템 > 보관함 (rep_action 순서와 같음)
func radial_subject() -> Dictionary:
	var s: Sim = play.sim
	if s == null or play.overlay != "" or play.day_over or play.item_open != "" or play.bookmark_open or s.phil.sleeping:
		return {}
	var who: String = nearest_person()
	if who != "":
		return {"kind": "person", "id": who}
	var item: String = nearest_item()
	if item != "":
		return {"kind": "item", "id": item}
	var box: String = nearest_box()
	if box != "":
		return {"kind": "box", "id": box}
	return {}


func radial_options(subj: Dictionary) -> Array[Dictionary]:
	var s: Sim = play.sim
	var out: Array[Dictionary] = []
	var id: String = str(subj.get("id", ""))
	var off: String = s.phil_block()
	if off == "" and s.phil.moving:
		off = "걷는 중"
	var fight: String = "싸우는 중" if s.combat.active() else ""
	var focus: bool = not s.rail.focus_list().is_empty()
	match str(subj.get("kind", "")):
		"person":
			out.append({"label": "💬 말 걸기", "gray": off if off != "" else fight, "do": "talk", "arg": id, "prio": Data.cfg_int("prio_talk")})
			if str(Data.row("character", id).get("kind", "")) == "npc" and not focus:
				out.append({"label": "💰 거래", "gray": off if off != "" else fight, "do": "trade", "arg": id, "prio": Data.cfg_int("prio_trade")})
				out.append({"label": "🕶 훔치기", "gray": off if off != "" else fight, "do": "steal", "arg": id, "prio": Data.cfg_int("prio_steal")})
			if not focus and not s.combat.active():
				for ov: Dictionary in s.overhear.targets():
					if str(ov["owner"]) != id:
						continue
					var faces: PackedStringArray = []
					for m: String in ov["members"]:
						faces.append("%s%s" % ["🔴" if bool(ov["judge"][m]) else "🟢", PlayNames.person(m)])
					out.append({"label": "👂 엿듣기 " + " ".join(faces), "gray": "", "do": "overhear", "arg": id, "prio": 1})
			if not focus:
				for st: Dictionary in s.phil_strikes():
					if str(st["target"]) != id:
						continue
					var g: String = off
					if g == "" and s.combat.active() and s.combat.foe != id:
						g = "다른 사람과 싸우는 중"
					out.append({"label": "%s %s" % ["👊" if str(st["id"]) == "punch" else "✋", st["name"]], "gray": g, "do": "strike", "arg": str(st["id"]), "target": id, "prio": 0})
		"item":
			out.append({"label": "✋ 줍기", "gray": off, "do": "pickup", "arg": id, "prio": Data.cfg_int("prio_pickup")})
		"box":
			var locked: bool = s.world.doors.get(id, "open") != "open"
			out.append({"label": ("🔒 " if locked else "🗄 ") + "열기", "gray": off, "do": "box", "arg": id, "prio": Data.cfg_int("prio_pickup")})
	if not s.combat.active():
		for a: Dictionary in s.phil_actions():
			if str(a["target"]) != id:
				continue
			var gray: bool = str(a["gray"]) != ""
			out.append({"label": ("🔒 " if gray else "✋ ") + str(a["name"]), "gray": off if off != "" else ("잠김" if gray else ""), "do": "act", "arg": str(a["id"]), "target": id,
				"prio": int(Data.row("player_action", str(a["id"])).get("priority", 0))})
	var order: Array[Dictionary] = []
	for i: int in out.size():
		out[i]["n"] = i
		order.append(out[i])
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["prio"]) > int(y["prio"]) or (int(x["prio"]) == int(y["prio"]) and int(x["n"]) < int(y["n"])))
	return order


## 열기 — 대상이 없거나 고를 것이 없으면 false (→ 목록 창)
func open_radial() -> bool:
	var subj: Dictionary = radial_subject()
	if subj.is_empty():
		return false
	var opts: Array[Dictionary] = radial_options(subj)
	if opts.is_empty():
		return false
	radial_subject_now = subj
	radial_opts = opts
	play.radial_open = true
	_draw_radial()
	play.refresh()
	return true


func close_radial() -> void:
	play.radial_open = false
	radial_opts = []  # 새 배열 (넘겨준 목록을 비우지 않게)
	radial_subject_now = {}
	if _radial != null:
		_radial.visible = false
	play.refresh()


## i번째 고르기 — 닫고 실행 · 회색이면 이유 (행동의 locked는 sim이 필 혼잣말 bark)
func radial_pick(i: int) -> void:
	if i < 0 or i >= radial_opts.size():
		return
	var o: Dictionary = radial_opts[i]
	close_radial()
	if str(o["gray"]) != "" and str(o["do"]) != "act":
		play._say("(%s — %s)" % [str(o["label"]).substr(2), o["gray"]], Color(0.6, 0.6, 0.6))
		return
	var arg: String = str(o["arg"])
	match str(o["do"]):
		"talk":
			play.press_talk(arg)
		"trade":
			play.open_trade(arg)
		"steal":
			play.open_steal(arg)
		"overhear":
			play.press_overhear(arg)
		"strike":
			play.press_strike(arg, str(o["target"]))
		"pickup":
			play.press_pickup(arg)
		"box":
			play.open_box(arg)
		"act":
			play.press_act(arg, str(o["target"]))
	play.refresh()


## 3D가 보이는 영역(정보 칸 오른쪽 · 상단 줄 아래)의 가운데 — [R] 안내·원형 메뉴
func view_center() -> Vector2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	return Vector2((play.panel_w + vp.x) * 0.5, (play.top_h + vp.y) * 0.5)


## 원형 메뉴의 대상이 선 자리 (3D) — 사람·바닥 아이템은 그 노드 · 보관함은 spot (차 밖이면 필)
func radial_anchor_world(subj: Dictionary) -> Vector3:
	var id: String = str(subj.get("id", ""))
	match str(subj.get("kind", "")):
		"person":
			if npc_nodes.has(id):
				return (npc_nodes[id] as Node3D).position + Vector3(0, 1.1, 0)
		"item":
			for n: Node3D in item_nodes:
				if str(n.get_meta("item")) == id and str(n.get_meta("place")) == play.sim.phil.place:
					return n.position + Vector3(0, 0.4, 0)
		"box":
			var row: Dictionary = Data.row("container", id)
			if str(row.get("place", "")) == play.sim.phil.place:
				return town.spot_3d(str(row["place"]), str(row.get("spot", ""))) + Vector3(0, 0.6, 0)
	return phil_body.position + Vector3(0, 1.1, 0)


## 원형 메뉴 가운데 (화면) — 대상 둘레 · 버튼이 3D 영역(정보 칸 오른쪽 · 상단 줄 아래) 밖으로 나가지 않게
func radial_center() -> Vector2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if radial_subject_now.is_empty() or cam == null:
		return view_center()
	var p: Vector2 = cam.unproject_position(radial_anchor_world(radial_subject_now))
	var r: float = _radial_radius()
	var lo: Vector2 = Vector2(play.panel_w + r + 90.0, play.top_h + r + 30.0)
	var hi: Vector2 = Vector2(vp.x - r - 90.0, vp.y - r - 60.0)
	if lo.x > hi.x:
		p.x = (lo.x + hi.x) * 0.5
	else:
		p.x = clampf(p.x, lo.x, hi.x)
	if lo.y > hi.y:
		p.y = (lo.y + hi.y) * 0.5
	else:
		p.y = clampf(p.y, lo.y, hi.y)
	return p


func _radial_radius() -> float:
	return 120.0 + 12.0 * maxi(0, radial_opts.size() - 4)


func _fit_overlays() -> void:
	if prompt != null:
		prompt.offset_left = play.panel_w
	if _radial != null:
		var vp: Vector2 = get_viewport().get_visible_rect().size
		var c: Vector2 = radial_center()
		_radial.anchor_left = c.x / vp.x
		_radial.anchor_right = c.x / vp.x
		_radial.anchor_top = c.y / vp.y
		_radial.anchor_bottom = c.y / vp.y


func _draw_radial() -> void:
	if _radial == null:
		_radial = Control.new()
		_radial.name = "Radial"
		_radial.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_radial.anchor_top = 0.5
		_radial.anchor_bottom = 0.5
		prompt.get_parent().add_child(_radial)
		_fit_overlays()
	for c: Node in _radial.get_children():
		_radial.remove_child(c)
		c.queue_free()
	_radial.visible = true
	var subj: Dictionary = radial_subject_now
	_fit_overlays()
	var title: Label = Label.new()
	title.text = PlayNames.person(str(subj["id"])) if str(subj["kind"]) == "person" else PlayNames.target(str(subj["id"]))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(-120, -16)
	title.size = Vector2(240, 32)
	_radial.add_child(title)
	var n: int = radial_opts.size()
	var radius: float = _radial_radius()
	title.position = Vector2(-120, -radius - 62)  # 이름은 둥근 메뉴 위 (가운데는 대상이 보이게)
	for i: int in n:
		var o: Dictionary = radial_opts[i]
		var b: Button = Button.new()
		b.text = "%d  %s" % [i + 1, o["label"]] if i < 9 else str(o["label"])
		b.tooltip_text = str(o["gray"])
		if str(o["gray"]) != "":
			b.modulate = Color(0.6, 0.6, 0.6)
		var ang: float = -PI / 2.0 + TAU * float(i) / float(n)
		b.position = Vector2(cos(ang), sin(ang)) * radius - Vector2(80, 18)
		b.custom_minimum_size = Vector2(160, 36)
		_solid_button(b)  # 불투명 배경 — 뒤 이름표와 겹쳐 보이지 않게 (고침 2)
		var k: int = i
		b.pressed.connect(func() -> void: radial_pick(k))
		_radial.add_child(b)
	var hint: Label = Label.new()
	hint.text = "숫자·클릭으로 고르기 · [%s]·[%s] 닫기 · 시간 멈춤" % [Settings.key_name("list"), Settings.key_name("menu")]
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 6)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(-200, radius + 30)
	hint.size = Vector2(400, 24)
	_radial.add_child(hint)


func _solid_button(b: Button) -> void:
	for st: Array in [["normal", Color(0.13, 0.14, 0.17)], ["hover", Color(0.22, 0.25, 0.32)], ["pressed", Color(0.3, 0.34, 0.45)], ["focus", Color(0.13, 0.14, 0.17)], ["disabled", Color(0.13, 0.14, 0.17)]]:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.set_corner_radius_all(8)
		sb.border_color = Color(0.45, 0.5, 0.6)
		sb.set_border_width_all(1)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		b.add_theme_stylebox_override(str(st[0]), sb)


## 원형 메뉴가 떠 있으면 키를 먼저 받음 — 숫자 = 고르기 · [R]·[Esc] = 닫기 (메뉴 창이 열리지 않게)
func _input(event: InputEvent) -> void:
	if not play.radial_open or not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	var kc: int = (event as InputEventKey).physical_keycode
	if event.is_action_pressed("list") or event.is_action_pressed("menu"):
		close_radial()
	elif kc >= KEY_1 and kc <= KEY_9:
		radial_pick(kc - KEY_1)
	get_viewport().set_input_as_handled()


## 안내 "+n" — 대표 행동 말고 원형 메뉴에 더 있는 개수 (5.1 `[E] 대화  +2`)
func radial_more() -> int:
	var subj: Dictionary = radial_subject()
	if subj.is_empty():
		return 0
	var key: String = "%s:%s:%d:%s" % [subj["kind"], subj["id"], play.sim.now, play.sim.phil.action]
	if key != _radial_count_key:
		_radial_count_key = key
		_radial_count = maxi(0, radial_options(subj).size() - 1)
	return _radial_count


## 사람·행동 목록 창 열기/닫기 — 떠 있는 동안 시간 멈춤 · 이동 키 잠금 (2026-12-18 사용자 의견)
func toggle_list() -> void:
	play.list_open = not play.list_open
	play.refresh()


## 대표 행동 — {label, kind, arg} (없으면 빈 사전)
## 순서: 집중 모드 허용 행동 → 가까운 사람에게 말 걸기 → 바닥 아이템 줍기 → 보관함 열기 → 의자 근처면 기다리기 → 침대 근처면 잠 → 문 앞(장소 대상) 행동
func rep_action() -> Dictionary:
	var s: Sim = play.sim
	if s == null or play.overlay != "" or play.day_over or play.item_open != "" or play.bookmark_open:
		return {}
	if s.phil.sleeping:
		return {}  # [일어나기] 없음 — 잠은 한 번에 경과 (SL4·SL5 2026-12-18)
	if s.phil_block() != "" or s.phil.moving:
		return {}
	if s.rail.focus_waiting() and not play.focus_buttons.is_empty():
		return {"label": play.focus_buttons[0].text.trim_prefix("🎯 "), "kind": "focus"}
	var who: String = nearest_person()
	if who != "":
		return {"label": "%s에게 말 걸기" % PlayNames.person(who), "kind": "talk", "arg": who}
	var item: String = nearest_item()  # 줍기 prio_pickup 45 < 말 걸기 prio_talk 50 (PI1)
	if item != "":
		return {"label": "줍기 — %s" % PlayNames.target(item), "kind": "pickup", "arg": item}
	var box: String = nearest_box()
	if box != "":
		return {"label": "%s 열기" % PlayNames.target(box), "kind": "box", "arg": box}
	var o: Dictionary = s.phil_options()
	var wait: int = int(o["wait"])
	if _seat_near and wait != -1 and bool(o["seat"]):
		var until: int = wait if wait >= 0 else s.now + 30
		return {"label": "%s까지 기다리기" % Sim.clock(until), "kind": "wait", "arg": until}
	if _bed_near and not (o["sleep_choices"] as PackedInt32Array).is_empty():
		return {"label": "잠자기…", "kind": "sleep"}
	for a: Dictionary in s.phil_actions():
		if str(a["gray"]) == "" and str(a["target"]) != s.phil.place and town.layout.places.has(str(a["target"])):
			return {"label": "%s → %s" % [a["name"], PlayNames.target(str(a["target"]))], "kind": "act", "arg": a["id"], "target": a["target"]}
	return {}


## [E] — 대표 행동 하나. 할 것이 없으면 아무것도 안 함 (목록은 [R])
func press_e() -> void:
	if play.debug_bot != null:
		return
	var r: Dictionary = rep_action()
	if r.is_empty():
		return
	match str(r["kind"]):
		"focus":
			play.focus_buttons[0].pressed.emit()
		"talk":
			play.press_talk(str(r["arg"]))
		"wait":
			play.press_wait(int(r["arg"]))
		"sleep":
			play.open_sleep_window()  # 시간 창 (SL3)
		"act":
			play.press_act(str(r["arg"]), str(r["target"]))
		"pickup":
			play.press_pickup(str(r["arg"]))
		"box":
			play.open_box(str(r["arg"]))


## 곁(같은 장소, sim.people_near)이면서 3D로 TALK_RANGE 안의 가장 가까운 사람
func nearest_person() -> String:
	var best: String = ""
	var best_d: float = TALK_RANGE
	for id: String in play.sim.people_near():
		if not npc_nodes.has(id):
			continue
		var d: float = npc_nodes[id].position.distance_to(phil_body.position)
		if d <= best_d:
			best_d = d
			best = id
	return best


func _update_prompt() -> void:
	var s: Sim = play.sim
	var seat: Vector3 = _nearest_spot(s.phil.place, "seat_", phil_body.position)
	var bed: Vector3 = _nearest_spot(s.phil.place, "bed_", phil_body.position)
	var seat_near: bool = not is_nan(seat.x) and seat.distance_to(phil_body.position) <= NEAR_SPOT
	var bed_near: bool = not is_nan(bed.x) and bed.distance_to(phil_body.position) <= NEAR_SPOT
	if seat_near != _seat_near or bed_near != _bed_near:
		_seat_near = seat_near
		_bed_near = bed_near
		play.seat_near = seat_near
		play.bed_near = bed_near
		play.refresh()
	var r: Dictionary = rep_action()
	if play.overlay != "" or play.day_over:
		prompt.text = ""
		return
	if s.combat.active():
		prompt.text = "⚔ [%s] 공격 · [%s] 방어(누르는 동안) · [%s] 피하기 · %dm 벗어나면 도망   ·   [%s] 목록" % [Settings.key_name("attack"), Settings.key_name("guard"), Settings.key_name("dodge"), Data.cfg_int("flee_distance"), Settings.key_name("list")]
		return
	if play.radial_open:
		prompt.text = ""
		return
	var tail: String = "[%s] 목록 %s" % [Settings.key_name("list"), "닫기" if play.list_open else ""]
	var more: int = radial_more() if not r.is_empty() and str(r["kind"]) in ["talk", "pickup", "box"] else 0
	if more > 0:
		tail = "[%s] +%d" % [Settings.key_name("list"), more]  # 대상의 다른 행동은 원형 메뉴에
	prompt.text = ("[%s] %s   ·   %s" % [Settings.key_name("interact"), r["label"], tail]) if not r.is_empty() else tail


# ── 전투 (G6d-2 · CB6·CB7) ──

## 싸우는 상대에게서 flee_distance m 넘게 떨어지면 벗어남 (CB6) — 재실행 기록에 남도록 입력으로
func _check_flee() -> void:
	var s: Sim = play.sim
	if not s.combat.active() or not npc_nodes.has(s.combat.foe):
		return
	if npc_nodes[s.combat.foe].position.distance_to(phil_body.position) > float(Data.cfg_int("flee_distance")):
		s.phil_combat("flee")
		play._after_round()


## 머리 위 체력 바 (싸우는 둘만) · 건강이 줄면 캡슐을 잠깐 흔듦
func _update_fight() -> void:
	var s: Sim = play.sim
	var foe: String = s.combat.foe if s.combat.active() else ""
	var now_t: float = Time.get_ticks_msec() / 1000.0
	var who: Dictionary[String, Node3D] = {"phil": phil_body.get_node("Figure")}
	for id: String in npc_nodes:
		who[id] = npc_nodes[id]  # NPC 노드 = 인물 모양 그 자체
	for id: String in who:
		var root: Node3D = who[id]
		var hp_l: Label3D = root.get_node_or_null("Hp")
		if hp_l == null:
			continue
		var fighting: bool = foe != "" and (id == foe or id == "phil")
		hp_l.text = play.hp_bar(id) if fighting else ""
		var hp: int = s.stat(id, "health")
		if hp < int(_hp_seen.get(id, hp)):
			_shake[id] = now_t + 0.25
		_hp_seen[id] = hp
		var mesh: Node3D = root.get_child(0) as Node3D
		if mesh != null:
			var shaking: bool = float(_shake.get(id, 0.0)) > now_t
			mesh.position.x = sin(now_t * 80.0) * 0.08 if shaking else 0.0


## 말풍선 — 지난 분에 필에게 들린 줄을 말하는 사람 머리 위에 (그 분 동안 · 한 사람에 마지막 줄)
func _update_bubbles() -> void:
	var s: Sim = play.sim
	var say: Dictionary = {}
	var list: Array[Dictionary] = s.overhear.bubbles
	var i: int = list.size() - 1
	while i >= 0 and int(list[i]["t"]) >= s.now - 1:
		var who: String = str(list[i]["who"])
		if not say.has(who):
			say[who] = str(list[i]["text"])
		i -= 1
	for id: String in npc_nodes:
		var l: Label3D = npc_nodes[id].get_node_or_null("Bubble")
		if l != null:
			l.text = str(say.get(id, ""))


## 시험용: 근처 판정을 바로 갱신
func update_near() -> void:
	_update_prompt()
