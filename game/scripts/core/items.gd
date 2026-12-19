class_name Items
extends RefCounted
## 세상의 아이템 (system 5.4 · G6b) — 소지품 · 장착 · 바닥 · 보관함 내용물
## 루프마다 item_init대로 되돌림 (IN2) · persist 보관함 내용물만 ①(GameState.boxes)에서 이어받음 (PB1·PB4)
## 열쇠는 지금 몸에 지닌 것으로 판정 (KY4 — 보관함·바닥의 열쇠는 쳐 주지 않음)

var sim: Sim
var bag: Dictionary = {}  # 사람·보관함 → {아이템: 개수} (장착품 제외)
var worn: Dictionary = {}  # 사람 → {슬롯: 아이템}
var ground: Dictionary = {}  # 장소 → [{item, n, spot, x, z}] (x·z = 3D에서 버린 자리 · SP8-4 · 없으면 spot)
var from_keep: Dictionary = {}  # 필이 persist 보관함에서 꺼내 든 아이템 → 개수 (BM5 복제 방지)


func _init(owner: Sim) -> void:
	sim = owner


## 루프 시작 (IN2·IN5) — g = 이어받을 ① (null = 시험 하루 · persist 보관함도 처음 내용물)
func reset(g: GameState) -> void:
	bag.clear()
	worn.clear()
	ground.clear()
	from_keep.clear()
	var keep: bool = g != null and g.boxes_seeded
	for r: Dictionary in Data.sheet("item_init"):
		var holder: String = str(r.get("holder", ""))
		var item: String = str(r.get("item", ""))
		var n: int = maxi(1, int(r.get("count", 1)))
		if keep and is_persist(holder):
			continue  # 게임 시작 때 한 번만 (PB4)
		if str(r.get("cond_x", "")) != "" and not sim.eval.test(str(r["cond_x"]), "", "", "item_init:%s" % str(r.get("_line", ""))):
			continue  # 루프 시작 때 한 번 판정 (IN5)
		if not Data.row("place", holder).is_empty():
			put_ground(holder, item, n, str(r.get("spot", "")))
		elif bool(r.get("equipped", false)):
			_wear(holder, item)
		else:
			add(holder, item, n)
	if keep:
		for box: Variant in g.boxes:
			bag[str(box)] = (g.boxes[box] as Dictionary).duplicate()


## 하루 끝 — persist 보관함 내용물 (① 저장 · PB1·PB10 사망으로 끝나도 남음)
func kept_boxes() -> Dictionary:
	var out: Dictionary = {}
	for r: Dictionary in Data.sheet("container"):
		if bool(r.get("persist", false)):
			out[str(r["id"])] = (bag.get(str(r["id"]), {}) as Dictionary).duplicate()
	return out


static func is_persist(box: String) -> bool:
	return bool(Data.row("container", box).get("persist", false))


static func is_box(id: String) -> bool:
	return not Data.row("container", id).is_empty()


static func info(item: String) -> Dictionary:
	return Data.row("item", item)


# ── 세기 ──

## 가진 개수 = 소지품 + 장착 (has() 4.5)
func count(who: String, item: String) -> int:
	var n: int = int((bag.get(who, {}) as Dictionary).get(item, 0))
	for s: Variant in worn.get(who, {}):
		if str(worn[who][s]) == item:
			n += 1
	return n


func is_worn(who: String, item: String) -> bool:
	return (worn.get(who, {}) as Dictionary).values().has(item)


## 소지품 칸 수 — 아이템마다 stack까지 한 칸에 겹침 · 장착품은 안 셈 (5.4 소지 한도)
func slots_used(holder: String, extra: Dictionary = {}) -> int:
	var total: Dictionary = (bag.get(holder, {}) as Dictionary).duplicate()
	for k: Variant in extra:
		total[k] = int(total.get(k, 0)) + int(extra[k])
	var used: int = 0
	for k: Variant in total:
		var n: int = int(total[k])
		if n > 0:
			used += ceili(float(n) / maxi(1, int(info(str(k)).get("stack", 1))))
	return used


## 한도 — 필 = phil_slots · persist·한도 있는 보관함 = capacity · NPC·한도 없는 보관함 = -1(무한)
func capacity(holder: String) -> int:
	if holder == sim.phil.id:
		return Data.cfg_int("phil_slots")
	var box: Dictionary = Data.row("container", holder)
	if not box.is_empty() and box.has("capacity"):
		return int(box["capacity"])
	return -1


func fits(holder: String, extra: Dictionary) -> bool:
	var cap: int = capacity(holder)
	return cap < 0 or slots_used(holder, extra) <= cap


# ── 옮기기 ──

func add(holder: String, item: String, n: int = 1) -> void:
	if not bag.has(holder):
		bag[holder] = {}
	bag[holder][item] = int(bag[holder].get(item, 0)) + n


## 빼기 — 소지품에서 먼저, 모자라면 장착품을 풀어서 (NPC give·훔치기) · 모자라면 false (아무것도 안 뺌)
func remove(holder: String, item: String, n: int = 1) -> bool:
	if count(holder, item) < n:
		return false
	var b: Dictionary = bag.get(holder, {})
	var from_bag: int = mini(n, int(b.get(item, 0)))
	if from_bag > 0:
		b[item] = int(b[item]) - from_bag
		if int(b[item]) <= 0:
			b.erase(item)
	for _i: int in n - from_bag:
		_unwear(holder, item)
	if holder == sim.phil.id and from_keep.has(item):
		from_keep[item] = maxi(0, int(from_keep[item]) - n)
	return true


## 장착 (EQ · IA) — 소지품에서 · 같은 슬롯 장비는 소지품으로 · "" = 됨
func equip(who: String, item: String) -> String:
	var slot: String = str(info(item).get("slot", "none"))
	if slot in ["", "none"]:
		return "장착할 수 없음"
	if int((bag.get(who, {}) as Dictionary).get(item, 0)) < 1:
		return "no_item"
	var b: Dictionary = bag[who]
	b[item] = int(b[item]) - 1
	if int(b[item]) <= 0:
		b.erase(item)
	var old: String = str((worn.get(who, {}) as Dictionary).get(slot, ""))
	if old != "":
		add(who, old)
	_wear(who, item)
	return ""


func unequip(who: String, item: String) -> String:
	if not is_worn(who, item):
		return "no_item"
	_unwear(who, item)
	add(who, item)
	return ""


func _wear(who: String, item: String) -> void:
	if not worn.has(who):
		worn[who] = {}
	worn[who][str(info(item).get("slot", "none"))] = item


func _unwear(who: String, item: String) -> void:
	var w: Dictionary = worn.get(who, {})
	for s: Variant in w.keys():
		if str(w[s]) == item:
			w.erase(s)
			return


# ── 바닥 (SP8 · EQ6) ──

func put_ground(place: String, item: String, n: int = 1, spot: String = "", x: float = NAN, z: float = NAN, owner: String = "") -> void:
	if not ground.has(place):
		ground[place] = []
	var e: Dictionary = {"item": item, "n": n, "spot": spot if spot.begins_with("i_") else "i_entry"}
	if owner != "":
		e["owner"] = owner  # NPC가 잠깐 내려놓은 것 (G6c — 필이 주우면 훔치기)
	if not is_nan(x):
		e["x"] = x
		e["z"] = z
	(ground[place] as Array).append(e)


## 그 장소 바닥의 아이템 목록 (같은 아이템은 합침)
func on_ground(place: String) -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in ground.get(place, []):
		out[e["item"]] = int(out.get(e["item"], 0)) + int(e["n"])
	return out


## 바닥 아이템의 주인 — 처음 놓인 것 (take_ground가 집을 것) · 없으면 ""
func ground_owner(place: String, item: String) -> String:
	for e: Dictionary in ground.get(place, []):
		if e["item"] == item:
			return str(e.get("owner", ""))
	return ""


## 바닥에서 하나 집기 — 처음 놓인 것부터 · 없으면 false
func take_ground(place: String, item: String) -> bool:
	var list: Array = ground.get(place, [])
	for i: int in list.size():
		var e: Dictionary = list[i]
		if e["item"] == item:
			e["n"] = int(e["n"]) - 1
			if int(e["n"]) <= 0:
				list.remove_at(i)
			return true
	return false


# ── 판정 ──

## 열쇠 (KY1~KY4 · BX5) — 지금 소지품·장착품 중 key_for에 그 장소·보관함이 있는가
func has_key(who: String, place: String) -> bool:
	for it: Variant in (bag.get(who, {}) as Dictionary):
		if int(bag[who][it]) > 0 and (info(str(it)).get("key_for", []) as Array).has(place):
			return true
	for s: Variant in worn.get(who, {}):
		if (info(str(worn[who][s])).get("key_for", []) as Array).has(place):
			return true
	return false


## 장착 보너스 합 (CB4)
func bonus(who: String, stat: String) -> int:
	var n: int = 0
	for s: Variant in worn.get(who, {}):
		for b: Variant in info(str(worn[who][s])).get("bonus_x", []):
			if str(b[0]) == stat:
				n += int(b[1])
	return n


## 세상 요약용 (SV3)
func to_dict() -> Dictionary:
	return {"bag": bag, "worn": worn, "ground": ground, "keep": from_keep}
