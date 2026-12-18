"""부록 D2·D3 나머지 검사 (G2b) — 예약어 · 상태값 대상 · set · 스탯 · 루틴 칸 종류.

D2 첫 줄(괄호·모르는 이름·없는 id)은 exprs.py, D3 label 3줄은 routines.py가 본다.
여기서는 펼친 루틴 행(out_rows)과 표를 보고 나머지를 본다.
공동 행동 짝(GT5)·열리지 않은 구간 release(GD4)는 G2c.
"""
import re
from typing import Dict, List, Set

from common import Issues, Row, Sheet, where_of
from exprs import END_REASONS, FAIL_CODES, FUNCTIONS, KEYWORDS, STATE_VALUES

DOOR_STATES = {"open", "locked", "sealed"}
ATTR_RE = re.compile(r"\b([a-z0-9_]+)\.(node|active|talking)\b")
FAIL_CMP_RE = re.compile(r"\.fail\s*(?:==|!=)\s*([A-Za-z_][A-Za-z0-9_]*)")
TIME_KEYS = ("start", "duration", "end")
# 사용자 결정 전까지 경고로만 내는 검사 (godot.md G2b 결정 대기) — 답을 받으면 오류로 되돌리거나 지움
PENDING: Set[str] = set()  # 예: {"stay_anim"} — G2b 세 건은 2026-12-18 결정으로 비움


def _strict(issues: Issues, key: str, where: str, msg: str) -> None:
    if key in PENDING:
        issues.warn(where, msg + " [결정 대기]")
    else:
        issues.error(where, msg)


def _routines(sheets: Dict[str, Sheet]) -> List[Sheet]:
    return [s for s in sheets.values() if s.kind == "routine"]


def _reserved(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]]) -> Dict[str, str]:
    """예약어 → 종류 (4.5: enum 값·상태값·함수·행동 이름)."""
    out: Dict[str, str] = {}
    for a in ids.get("action", set()):
        out[a] = "행동 이름"
    for f in FUNCTIONS:
        out[f] = "함수"
    for v in STATE_VALUES:
        out[v] = "상태값"
    for k in KEYWORDS:
        out[k] = "식 낱말"
    for v in FAIL_CODES | END_REASONS | DOOR_STATES:
        out.setdefault(v, "enum 값")
    # 데이터 칸(설정표 action.csv의 형식 칸 제외)의 enum 값 — 식에서 비교하는 값들
    for sheet in sheets.values():
        if sheet.name == "action":
            continue
        for k, t in zip(sheet.keys, sheet.types):
            if t.startswith("enum:") and not k.startswith("_"):
                for v in t[5:].split("|"):
                    out.setdefault(v, f"enum 값 ({sheet.name}.{k})")
    return out


def check_reserved(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues) -> None:
    """예약어를 id·변수·label·트리거 id로 씀 / 변수 이름에 . / id와 같은 변수 (D2)."""
    reserved = _reserved(sheets, ids)
    all_ids: Set[str] = set()
    for table in ("character", "event", "place", "item", "shop", "container"):
        for v in sorted(ids.get(table, set())):
            all_ids.add(v)
            kind = reserved.get(v)
            # enum 값이 그 id 자체를 뜻하는 경우(대상 종류 phil 등)는 허용 — 행동·함수·상태값만 막음
            if kind and not kind.startswith("enum"):
                issues.error(f"{table} id", f"{v!r}는 예약어({kind}) — id로 못 씀 (4.5)")
    for r in sheets["variable"].out_rows:
        v = str(r["id"])
        where = where_of("variable", r, "id")
        if "." in v:
            issues.error(where, f"변수 이름에 . {v!r} (4.5)")
        if v in reserved:
            issues.error(where, f"변수 {v!r}는 예약어({reserved[v]}) (4.5)")
        if v in all_ids:
            issues.error(where, f"변수 {v!r}가 id와 같음 (4.5)")
    for sheet in list(_routines(sheets)) + [sheets["tpl"]]:
        for r in sheet.out_rows:
            label = str(r.get("label", "") or "")
            if "#" in label:
                continue  # 묶음에서 펼친 label은 tpl 시트에서 한 번 봄
            name = label
            if name and name in reserved:
                issues.error(where_of(sheet.name, r, "label"), f"label {name!r}는 예약어({reserved[name]}) (4.5)")
    for sheet in sheets.values():
        if sheet.kind != "trigger":
            continue
        for r in sheet.out_rows:
            v = str(r.get("id", ""))
            if v in reserved:
                issues.error(where_of(sheet.name, r, "id"), f"트리거 id {v!r}는 예약어({reserved[v]}) (4.5)")


def check_state_targets(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues) -> None:
    """상태값 대상 (필의 .node · NPC의 .active · 이벤트의 .talking) · 실패 코드 비교 (D2)."""
    players = {str(r["id"]) for r in sheets["character"].out_rows if r.get("kind") == "player"}
    chars = ids.get("character", set())
    events = ids.get("event", set())
    for sheet in sheets.values():
        if sheet.name == "tpl":
            continue
        keys = [k for k, t in zip(sheet.keys, sheet.types) if t == "expr" and not k.startswith("_")]
        for r in sheet.out_rows:
            for key in keys:
                text = r.get(key)
                if not isinstance(text, str):
                    continue
                where = where_of(sheet.name, r, key)
                for who, attr in ATTR_RE.findall(text):
                    bad = ((attr == "node" and who in players)
                           or (attr == "active" and who in chars)
                           or (attr == "talking" and who in events))
                    if bad:
                        issues.error(where, f"{who}.{attr} — 이 대상에는 없는 상태값 (4.5 · ET5)")
                for code in FAIL_CMP_RE.findall(text):
                    if code not in FAIL_CODES:
                        issues.error(where, f"없는 실패 코드 {code!r} (4.9)")


def check_sets(sheets: Dict[str, Sheet], issues: Issues) -> None:
    """루틴 set — 값 타입 · mem 금지 · 남의 스탯·남에게서 나가는 관계 금지 (D2 · 4.18 · RS2)."""
    var_type = {str(r["id"]): str(r.get("type", "")) for r in sheets["variable"].out_rows}
    stats = {str(r["id"]) for r in sheets["stat"].out_rows}
    owner_of = _sheet_owner(sheets)
    for sheet in _routines(sheets):
        me = owner_of.get(sheet.name, "")
        is_event = sheet.name.startswith("event_")
        for r in sheet.out_rows:
            if r.get("action") != "set":
                continue
            where = where_of(sheet.name, r, "target")
            target = str(r.get("target", "") or "").replace(" ", "")
            value = str(r.get("param", "") or "").strip()
            if target.startswith("mem."):
                issues.error(where, f"루틴 set이 {target}를 바꿈 — 기억은 필만 얻음 (4.18)")
                continue
            if target.startswith("rel("):
                args = target[4:].rstrip(")").split(",")
                if not is_event and len(args) == 3 and args[0] not in ("self", me):
                    issues.error(where, f"남에게서 나가는 관계 {target} (RS2 — 자기 관계만)")
                continue
            if "." in target:
                who, stat = target.split(".", 1)
                if not is_event and who not in ("self", me):
                    _strict(issues, "rs2_stat", where, f"남의 스탯 {target} (RS2 — 자기 스탯만)")
                if stat not in stats:
                    issues.error(where, f"없는 스탯 {stat!r} (4.17)")
                continue
            t = var_type.get(target)
            if t is None:
                issues.error(where, f"없는 변수 {target!r} (4.18)")
                continue
            is_bool = value.upper() in ("TRUE", "FALSE")
            if t == "bool" and not is_bool:
                issues.error(where, f"bool 변수 {target}에 {value!r} (TRUE·FALSE만)")
            if t == "int" and is_bool:
                issues.error(where, f"int 변수 {target}에 {value!r}")


def check_stats(sheets: Dict[str, Sheet], issues: Issues) -> None:
    """스탯 이름이 상태값과 겹침 · phil_cap 범위 · ~N 그룹 (D2 · 4.17 · GR9)."""
    for r in sheets["stat"].out_rows:
        sid = str(r["id"])
        where = where_of("stat", r)
        if sid in STATE_VALUES:
            issues.error(f"{where} id", f"스탯 {sid!r}가 상태값과 겹침 (4.17)")
        cap = r.get("phil_cap")
        if isinstance(cap, str) and cap.strip().lstrip("-").isdigit():
            n = int(cap)
            lo, hi = r.get("default"), r.get("max")
            if (isinstance(lo, int) and n < lo) or (isinstance(hi, int) and n > hi):
                issues.error(f"{where} phil_cap", f"phil_cap {n}이 default {lo} ~ max {hi} 밖 (GR9)")
        wake = str(r.get("phil_wake", "") or "")
        parts = [p.strip() for p in wake.split(" / ") if p.strip()]
        if "reset" in parts and len(parts) > 1:
            issues.error(f"{where} phil_wake", "reset과 다른 항목이 섞임 (4.17)")
        if any(p.startswith("~") for p in parts) and r.get("group") in ("combat", "skill", "body"):
            issues.warn(f"{where} phil_wake", f"~N을 {r.get('group')} 그룹에 씀 (GR9)")


def _sheet_owner(sheets: Dict[str, Sheet]) -> Dict[str, str]:
    out: Dict[str, str] = {}
    for r in sheets["character"].out_rows:
        if isinstance(r.get("sheet_num"), int):
            out["npc_%03d" % r["sheet_num"]] = str(r["id"])
    for r in sheets["event"].out_rows:
        if isinstance(r.get("sheet_num"), int):
            out["event_%03d" % r["sheet_num"]] = str(r["id"])
    return out


def check_routine_cells(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues) -> None:
    """D3 — 칸 종류·시간 칸·대화 칸·일지·anim·user·actor·이벤트 잠금 · 0분 고리."""
    actions = {str(r["id"]): r for r in sheets["action"].out_rows}
    chars = ids.get("character", set())
    events = ids.get("event", set())
    places = ids.get("place", set())
    containers = ids.get("container", set())
    items = ids.get("item", set())
    dialogues = ids.get("dialogue", set())
    cuts = set(sheets["cutscene"].extra.get("cutscenes", {}) or {}) if "cutscene" in sheets else set()
    spot_anim = {str(r.get("name", "")) for r in sheets["spot"].out_rows if r.get("anim")}
    speakers: Dict[str, Set[str]] = {}
    for sheet in sheets.values():
        if sheet.kind != "dialogue":
            continue
        current = ""
        for r in sheet.out_rows:
            if r.get("dlg"):
                current = str(r["dlg"])
            if r.get("speaker"):
                speakers.setdefault(current, set()).add(str(r["speaker"]))
    for sheet in _routines(sheets):
        is_event = sheet.name.startswith("event_")
        gathered: Set[str] = set()
        if is_event:
            for r in sheet.out_rows:
                if r.get("action") == "gather":
                    gathered |= {x.strip().rstrip("?") for x in str(r.get("target", "") or "").split("|") if x.strip()}
        for r in sheet.out_rows:
            act = str(r.get("action", "") or "")
            info = actions.get(act)
            if info is None:
                continue  # 없는 행동은 ref 검사가 냄
            w = lambda key: where_of(sheet.name, r, key)  # noqa: E731
            target = str(r.get("target", "") or "").strip()
            param = str(r.get("param", "") or "").strip()
            actor = str(r.get("actor", "") or "").strip()
            # user · actor (ET4)
            if is_event and info.get("user") == "npc":
                issues.error(w("action"), f"NPC 전용 행동 {act}을 이벤트 시트에 씀 (ET4)")
            if not is_event and actor:
                issues.error(w("actor"), "NPC 시트에 actor (ET4-1)")
            if is_event and info.get("actor") == "required" and not actor:
                issues.error(w("actor"), f"이벤트 {act}에 actor 없음 (ET4-2)")
            if is_event and actor and gathered and actor not in gathered:
                issues.error(w("actor"), f"actor {actor}가 이 이벤트 gather 대상에 없음 (ET4-5)")
            if is_event and act in ("lock", "unlock", "seal") and not actor:
                issues.warn(w("action"), f"actor 없는 {act} = 세계 차원 잠금 (ET6-3)")
            # target 종류 (4.11)
            kind = info.get("target")
            ok = True
            if kind == "none":
                ok = target == ""
            elif kind == "place":
                ok = target in places
            elif kind == "character":
                ok = target in chars or target == "self"
            elif kind == "phil":
                ok = target in ("", "phil")
            elif kind == "leader":
                ok = target in chars or target in events
            elif kind == "characters":  # a|b? (? = 선택) · release는 비우면 모두 (GD)
                ok = (target == "" and act == "release") or (
                    target != "" and all(x.strip().rstrip("?") in chars for x in target.split("|")))
            elif kind == "container":  # 비움 = 바닥 (5.x take·drop)
                ok = target == "" or target in containers
            elif kind == "lockable":
                ok = target in places or target in containers
            elif kind == "variable":
                ok = target != ""
            if not ok:
                hint = " — 이벤트 id는 캐릭터 자리에 못 씀 (ET2-2)" if target in events else ""
                issues.error(w("target"), f"{act}의 target 종류 {kind}에 {target!r}{hint} (4.11)")
            # param 종류
            pkind = info.get("param")
            pok = True
            if pkind == "none":
                pok = param == ""
            elif pkind == "place":
                pok = param in places
            elif pkind == "bark_id":
                pok = param in dialogues
            elif pkind == "item":
                pok = param in items
            elif pkind == "scene_id":
                pok = param in cuts or not cuts
            elif pkind in ("value", "situation_id"):
                pok = param != ""
            if not pok:
                issues.error(w("param"), f"{act}의 param 종류 {pkind}에 {param!r} (4.11)")
            # 시간 칸 (4.7 · 4.11)
            has_time = False
            for key in TIME_KEYS:
                v = r.get(key)
                if v is None or v == "":
                    continue
                has_time = True
                rule = info.get(key)
                if rule is False or rule == "forbid":
                    issues.error(w(key), f"{act}에는 {key} 칸을 못 씀 (4.11)")
            if info.get("time_required") and not has_time:
                issues.error(w("duration"), f"{act}은 시간 칸이 필요함 (time_required · 4.11)")
            # 대화 칸 · 일지 (NC4 · JN6)
            for key, col in (("talk_id", "talk"), ("overhear_id", "overhear")):
                rule = info.get(col)
                filled = bool(r.get(key))
                if rule == "required" and not filled:
                    _strict(issues, "talk_overhear", w(key), f"{act}에는 {key}가 필요함 (4.11)")
                if rule == "none" and filled:
                    issues.error(w(key), f"{act}에는 {key}를 못 씀 (NC4)")
            if r.get("journal") and not info.get("journal"):
                issues.error(w("journal"), f"{act}에는 journal을 못 씀 (JN6)")
            # stay 동작 (4.14)
            if act == "stay" and not r.get("anim") and str(r.get("spot", "") or "") not in spot_anim:
                issues.warn(w("anim"), "stay에 anim도 spot 기본 동작도 없음 → default_anim (4.14)")
            # 이벤트 actor가 대화 화자에 없음 (ET4-6)
            talk = str(r.get("talk_id", "") or "")
            if is_event and actor and talk in speakers and actor not in speakers[talk]:
                issues.warn(w("actor"), f"actor {actor}가 대화 {talk}의 화자에 없음 (ET4-6)")
        _zero_loops(sheet, actions, issues)


def _zero_loops(sheet: Sheet, actions: Dict[str, Row], issues: Issues) -> None:
    """0분 행끼리만 도는 고리 (4.8 · zero_loop_max) — 경고."""
    rows = sheet.out_rows
    zero = [str(actions.get(str(r.get("action", "")), {}).get("base_time", "")) == "zero"
            and r.get("duration") in (None, "") for r in rows]
    nexts: List[Set[int]] = []
    for r in rows:
        nexts.append({int(r[k]) for k in ("next", "else", "fail") if isinstance(r.get(k), int) and r[k] >= 0})
    color = [0] * len(rows)
    reported: Set[int] = set()

    def visit(i: int) -> None:
        color[i] = 1
        for j in nexts[i]:
            if j >= len(rows) or not zero[j]:
                continue
            if color[j] == 1 and j not in reported:
                reported.add(j)
                issues.warn(where_of(sheet.name, rows[j]), "0분 행끼리 도는 고리 (4.8 — zero_loop_max에서 멈춤)")
            elif color[j] == 0:
                visit(j)
        color[i] = 2

    for i in range(len(rows)):
        if zero[i] and color[i] == 0:
            visit(i)


def check_groups(sheets: Dict[str, Sheet], issues: Issues) -> None:
    """GT5 밖 talk의 상대 시트에 짝 join · GD4 열리지 않은 구간의 release (G2c)."""
    owner_of = _sheet_owner(sheets)
    sheet_of = {v: k for k, v in owner_of.items()}
    for sheet in _routines(sheets):
        me = owner_of.get(sheet.name, "")
        rows = sheet.out_rows
        has_gather = any(r.get("action") == "gather" for r in rows)
        for r in rows:
            if r.get("action") != "talk" or has_gather:
                continue  # 공동 구간 안 talk(GT4)는 그 구간 참여자가 대상
            target = str(r.get("target", "") or "")
            other = sheets.get(sheet_of.get(target, ""))
            if other is None:
                continue
            if not any(x.get("action") == "join" and x.get("target") == me for x in other.out_rows):
                issues.error(where_of(sheet.name, r, "target"),
                             f"공동 구간 밖 talk의 상대 {target} 시트에 join {me}가 없음 (GT5 — busy로 절대 성립 안 함)")
        # GD4 — gather 실패 갈래에서만 닿는 release
        for i, r in enumerate(rows):
            if r.get("action") != "gather":
                continue
            ok_path = _reach(rows, r.get("next"))
            fail_path = _reach(rows, r.get("fail"))
            for j in sorted(fail_path - ok_path):
                if rows[j].get("action") == "release":
                    issues.warn(where_of(sheet.name, rows[j]), "gather 실패 갈래의 release — 열리지 않은 구간이라 아무 일도 없음 (GD4)")


def _reach(rows: List[Row], start: object) -> Set[int]:
    """start 행에서 next·else·fail로 닿는 행 (gather를 다시 만나면 멈춤)."""
    seen: Set[int] = set()
    todo = [start] if isinstance(start, int) else []
    while todo:
        i = todo.pop()
        if not isinstance(i, int) or i < 0 or i >= len(rows) or i in seen:
            continue
        seen.add(i)
        if rows[i].get("action") in ("gather", "end"):
            continue
        todo += [rows[i].get(k) for k in ("next", "else", "fail")]
    return seen


def check_all(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues) -> None:
    check_reserved(sheets, ids, issues)
    check_state_targets(sheets, ids, issues)
    check_sets(sheets, issues)
    check_stats(sheets, issues)
    check_routine_cells(sheets, ids, issues)
    check_groups(sheets, issues)

