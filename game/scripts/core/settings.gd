class_name Settings
extends RefCounted
## 설정 (G6f-2 · godot.md 8장) — `user://settings.cfg` 한 파일 (프로필과 따로 · 기기 단위)
## 음량(전체·음악·효과 0~100 → 오디오 버스) · 전체 화면 · 글자 크기(화면 배율) · 키(입력 동작 InputMap)
## 키 바꾸기는 동작마다 첫 키만 · 다른 동작이 쓰던 키면 서로 맞바꿈 · 둘째 키(방향키)는 그대로

## [동작 id, 이름, 기본 키(첫 키는 바꿀 수 있음)]
const ACTIONS: Array = [
	["interact", "상호작용", [KEY_E]],
	["list", "목록", [KEY_R]],
	["bag", "소지품", [KEY_I]],
	["bookmarks", "책갈피", [KEY_B]],
	["journal", "일지", [KEY_J]],
	["stats", "스탯", [KEY_K]],
	["menu", "메뉴", [KEY_ESCAPE]],
	["attack", "공격", [KEY_F]],
	["guard", "방어", [KEY_G]],
	["dodge", "피하기", [KEY_SPACE]],
	["move_up", "앞으로", [KEY_W, KEY_UP]],
	["move_down", "뒤로", [KEY_S, KEY_DOWN]],
	["move_left", "왼쪽", [KEY_A, KEY_LEFT]],
	["move_right", "오른쪽", [KEY_D, KEY_RIGHT]],
]
const DEFAULTS: Dictionary = {"master": 80, "music": 80, "sfx": 80, "fullscreen": false, "text": "normal", "debug_rect": []}  # debug_rect = 디버그 창 자리 (G6i)
const TEXT_SIZES: Array = [["small", "작게", 0.9], ["normal", "보통", 1.0], ["large", "크게", 1.15]]
const BUSES: Dictionary = {"master": "Master", "music": "Music", "sfx": "SFX"}

static var path: String = "user://settings.cfg"  # 시험은 다른 파일
static var values: Dictionary = {}
static var keys: Dictionary = {}  # 동작 → 첫 키 (physical_keycode)
static var _loaded: bool = false


## 처음 한 번 — 파일을 읽어 적용 (타이틀·플레이 화면 시작 때)
static func ensure() -> void:
	if not _loaded:
		load_file()


static func load_file() -> void:
	_loaded = true
	values = DEFAULTS.duplicate()
	keys = default_keys()
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(path) == OK:
		for k: String in DEFAULTS:
			values[k] = cf.get_value("settings", k, DEFAULTS[k])
		for a: Array in ACTIONS:
			keys[a[0]] = int(cf.get_value("keys", a[0], keys[a[0]]))
	apply()


static func save_file() -> void:
	var cf: ConfigFile = ConfigFile.new()
	for k: String in values:
		cf.set_value("settings", k, values[k])
	for k: String in keys:
		cf.set_value("keys", k, keys[k])
	cf.save(path)


static func default_keys() -> Dictionary:
	var out: Dictionary = {}
	for a: Array in ACTIONS:
		out[a[0]] = int((a[2] as Array)[0])
	return out


## [기본값으로]
static func reset() -> void:
	values = DEFAULTS.duplicate()
	keys = default_keys()
	apply()
	save_file()


static func set_value(k: String, v: Variant) -> void:
	values[k] = v
	apply()
	save_file()


## 키 바꾸기 — 다른 동작이 그 키를 쓰면 서로 맞바꿈 · 맞바꾼 동작 id (없으면 "")
static func set_key(action: String, keycode: int) -> String:
	var other: String = ""
	for k: String in keys:
		if k != action and int(keys[k]) == keycode:
			other = k
	if other != "":
		keys[other] = keys[action]
	keys[action] = keycode
	apply()
	save_file()
	return other


static func key_name(action: String) -> String:
	ensure()
	var kc: int = int(keys.get(action, 0))
	return {KEY_ESCAPE: "Esc", KEY_SPACE: "Space"}.get(kc, OS.get_keycode_string(kc as Key))


static func action_name(action: String) -> String:
	for a: Array in ACTIONS:
		if a[0] == action:
			return str(a[1])
	return action


static func apply() -> void:
	_apply_keys()
	_apply_audio()
	_apply_window()


static func _apply_keys() -> void:
	var firsts: Array = keys.values()
	for a: Array in ACTIONS:
		var id: String = a[0]
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		InputMap.action_erase_events(id)
		var list: Array = [int(keys[id])]
		for extra: Variant in (a[2] as Array).slice(1):
			if not firsts.has(int(extra)) and not list.has(int(extra)):
				list.append(int(extra))  # 둘째 키 — 다른 동작의 첫 키가 되었으면 뺌
		for kc: int in list:
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = kc as Key
			InputMap.action_add_event(id, ev)


## 음량 → 오디오 버스 (음악·효과 버스가 없으면 만듦 — 소리 파일은 아직 없음)
static func _apply_audio() -> void:
	for k: String in BUSES:
		var bus: String = BUSES[k]
		var i: int = AudioServer.get_bus_index(bus)
		if i < 0:
			AudioServer.add_bus()
			i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
		var v: float = clampf(float(values.get(k, 80)) / 100.0, 0.0, 1.0)
		AudioServer.set_bus_mute(i, v <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))


static func text_scale() -> float:
	for t: Array in TEXT_SIZES:
		if t[0] == str(values.get("text", "normal")):
			return float(t[2])
	return 1.0


static func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if bool(values.get("fullscreen", false)) else DisplayServer.WINDOW_MODE_WINDOWED
	var now: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if (want == DisplayServer.WINDOW_MODE_FULLSCREEN) != (now == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(want)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.root.content_scale_factor = text_scale()
