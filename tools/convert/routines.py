"""루틴 처리 — tpl 펼치기 · label → 행 번호 · 트리거 (system 4.6·4.8·4.12·4.16 · 부록 D3·D4·D5)."""
import re
from collections import Counter
from typing import Dict, List, Optional, Set, Tuple

from common import PLACEHOLDER_RE, Issues, Row, Sheet, set_cell, where_of

JUMP_KEYS = ("next", "else", "fail")
AFTER = "_after"  # 묶음을 펼친 바로 다음 행 (TP9)
TPL_ROW_KEYS = {"_line", "label", "cond", "start", "start_force", "action", "target", "param"}  # TP4
ATTACH_KEYS = ("label", "cond", "start", "start_force")  # tpl 행 → 펼친 첫 행 (TP4)


class Template:
    def __init__(self, name: str, line: int, params: List[str]) -> None:
        self.name = name
        self.line = line
        self.params = params
        self.rows: List[Row] = []


class Expanded:
    """펼친 루틴 한 장의 중간 결과."""

    def __init__(self) -> None:
        self.after_markers: List[Tuple[str, Row]] = []  # (_after 표지, 묶음 마지막 행) — _after를 쓴 묶음만
        self.report: List[str] = []


def load_templates(tpl: Sheet, issues: Issues) -> Dict[str, Template]:
    """tpl.csv → 묶음 목록 (TP1·TP2 · D5)."""
    templates: Dict[str, Template] = {}
    current: Optional[Template] = None
    for row in tpl.out_rows:
        name = row.get("tpl")
        if isinstance(name, str):
            params = row.get("params", [])
            current = Template(name, int(str(row["_line"])), params if isinstance(params, list) else [])
            if name in templates:
                issues.error(f"tpl:{row['_line']} tpl", f"묶음 이름 중복 {name!r} (TP1)")
            templates[name] = current
        if current is None:
            issues.error(f"tpl:{row['_line']}", "묶음 이름(tpl 칸)보다 앞에 있는 행")
            continue
        body = {k: v for k, v in row.items() if k not in ("tpl", "params")}
        current.rows.append(body)
    for t in templates.values():
        if not t.rows:
            issues.warn(f"tpl:{t.line}", f"행이 없는 묶음 {t.name!r}")
        for r in t.rows:
            label = r.get("label")
            if isinstance(label, str) and label.startswith("on_"):
                issues.error(f"tpl:{r['_line']} label", "묶음 안에 처리 구간 on_ label (4.16)")
            for key, val in r.items():
                if not isinstance(val, str):
                    continue
                for ph in PLACEHOLDER_RE.findall(val):
                    if not ph.startswith("self.") and ph not in t.params:
                        issues.error(f"tpl:{r['_line']} {key}", f"{{{ph}}}가 params에 없음 (TP2)")
    return templates


def _parse_args(raw: object, where: str, issues: Issues) -> Dict[str, str]:
    args: Dict[str, str] = {}
    if not isinstance(raw, str) or raw == "":
        return args
    for part in raw.split("|"):
        if "=" not in part:
            issues.error(where, f"param은 이름=값 (TP4): {part!r}")
            continue
        k, v = part.split("=", 1)
        args[k.strip()] = v.strip()
    return args


def _substitute(row: Row, tpl_sheet: Sheet, args: Dict[str, str], owner: Row, where: str,
                issues: Issues) -> Row:
    """본문 행의 {x}·{self.x}를 값으로 바꾸고 칸 타입대로 다시 변환."""
    out: Row = {}
    subst: List[str] = []
    for key, val in row.items():
        if not isinstance(val, str) or not PLACEHOLDER_RE.search(val):
            out[key] = val
            continue

        def fill(m: "re.Match[str]") -> str:
            name = m.group(1)
            if name.startswith("self."):
                v = owner.get(name[5:])
                if v is None or v == "":
                    issues.error(f"{where} {key}", f"{{{name}}} — 주인의 값이 비어 있음 (TP3 · BD6)")
                    return ""
                return str(v)
            return args.get(name, "")

        raw = PLACEHOLDER_RE.sub(fill, val)
        if raw == "":
            continue  # 빈 값 = 빈 칸
        set_cell(out, key, tpl_sheet.type_of(key), raw, f"{where} {key}", issues)
        subst.append(key)
    if subst:
        out["_subst"] = subst  # 펼친 뒤 ref 검사할 칸 (출력 전에 지움)
    return out


def expand_rows(rows: List[Row], sheet: Sheet, tpl_sheet: Sheet, templates: Dict[str, Template],
                owner: Row, state: Expanded, issues: Issues, stack: List[str],
                counter: Counter) -> List[Row]:
    """tpl 행을 묶음 본문으로 펼침 (TP4~TP9). stack = 펼치는 중인 묶음 (순환 검사)."""
    out: List[Row] = []
    for row in rows:
        if row.get("action") != "tpl":
            if not stack and any(row.get(k) == AFTER for k in JUMP_KEYS):
                issues.error(where_of(sheet.name, row), "루틴 시트에 _after (TP9)")
            out.append(row)
            continue
        where = where_of(sheet.name, row)
        name = str(row.get("target", ""))
        template = templates.get(name)
        if template is None:
            issues.error(f"{where} target", f"없는 묶음 {name!r} (4.16)")
            continue
        if name in stack:
            issues.error(f"{where} target", f"묶음 순환 {' → '.join(stack + [name])} (TP6)")
            continue
        extra = sorted(k for k in row if k not in TPL_ROW_KEYS and not k.startswith("_"))
        if extra:
            issues.error(where, f"tpl 행에는 label·cond·start·target·param만 씀 (TP4): {', '.join(extra)}")
        args = _parse_args(row.get("param"), f"{where} param", issues)
        for k in args:
            if k not in template.params:
                issues.error(f"{where} param", f"묶음 {name}에 없는 값 이름 {k!r} (TP2)")
        for p in template.params:
            if p not in args:
                issues.error(f"{where} param", f"묶음 {name}의 값 {p!r}이 빠짐 (TP2)")
        counter[name] += 1
        tag = f"{name}#{counter[name]}"
        body: List[Row] = []
        for tr in template.rows:
            b = _substitute(tr, tpl_sheet, args, owner, where, issues)
            b.setdefault("_tpl_line", tr["_line"])
            b["_tpl"] = tag if "_tpl" not in tr else f"{tag}>{tr['_tpl']}"
            b["_line"] = row["_line"]
            body.append(b)
        body = expand_rows(body, sheet, tpl_sheet, templates, owner, state, issues, stack + [name], counter)
        if not body:
            continue
        # 묶음 안 label 고유화 (TP5) · _after 표지 (TP9)
        local = {str(b["label"]) for b in body if "label" in b}
        marker = f"{tag}.{AFTER}"
        uses_after = False
        for b in body:
            if "label" in b:
                b["label"] = f"{tag}.{b['label']}"
            for k in JUMP_KEYS:
                v = b.get(k)
                if v == AFTER:
                    b[k] = marker
                    uses_after = True
                elif isinstance(v, str) and v in local:
                    b[k] = f"{tag}.{v}"
        if uses_after:
            state.after_markers.append((marker, body[-1]))
        first = body[0]
        for k in ATTACH_KEYS:
            if k in row:
                if k in first and k != "start_force":
                    issues.error(f"{where} {k}", f"tpl 행의 {k}와 묶음 첫 행의 {k}가 겹침 (TP4)")
                first[k] = row[k]
        state.report.append(f"- {sheet.name}:{row['_line']} `{name}` → {tag} ({len(body)}행)")
        out.extend(body)
    return out


def owner_rows(sheets: Dict[str, Sheet]) -> Dict[str, Row]:
    """루틴 시트 이름 → 주인 행 (character / event — TP3 {self.…})."""
    owners: Dict[str, Row] = {}
    for table, prefix in (("character", "npc"), ("event", "event")):
        for r in sheets[table].out_rows:
            num = r.get("sheet_num")
            if isinstance(num, int):
                owners[f"{prefix}_{num:03d}"] = r
    return owners


def flows_on(row: Row, can_fail: Set[str]) -> str:
    """행 순서로 다음 행에 갈 수 있는 길 (빈 next·else·fail = 다음 행, 4.8).
    "next"·"else" = 늘 생길 수 있는 길 (오류) / "fail" = 실패할 때만 (경고) / "" = 없음."""
    act = row.get("action")
    if act in ("end", "return"):
        return ""
    if "next" not in row:
        return "next"
    if ("cond" in row or act == "branch") and act != "goto" and "else" not in row:
        return "else"
    if act == "goto" and "cond" in row and "else" not in row:
        return "else"
    may_fail = act in can_fail or "start" in row or ("duration" in row and "end" in row)
    if may_fail and "fail" not in row:
        return "fail"
    return ""


def resolve_labels(sheet: Sheet, rows: List[Row], state: Expanded, can_fail: Set[str],
                   refs: Set[str], issues: Issues) -> Dict[str, int]:
    """label → 행 번호 · 빈 next/else/fail 채움 · 처리 구간 흐름 검사 (4.6 · 4.8 · TR2-3 · TR10)."""
    labels: Dict[str, int] = {}
    for i, r in enumerate(rows):
        label = r.get("label")
        if isinstance(label, str):
            if label in labels:
                issues.error(where_of(sheet.name, r, "label"), f"label 중복 {label!r} (4.6)")
            labels[label] = i
    index = {id(r): i for i, r in enumerate(rows)}
    for marker, last in state.after_markers:
        target = index[id(last)] + 1
        if target >= len(rows):
            issues.error(where_of(sheet.name, last), "_after를 쓴 묶음이 루틴 마지막에서 펼쳐짐 (TP9)")
        labels[marker] = target
    # 처리 구간: 첫 on_ label 아래는 on_ 구간만 (TR10) · 행 순서로 on_에 흘러듦 금지 (TR2-3)
    first_on = next((i for i, r in enumerate(rows) if str(r.get("label", "")).startswith("on_")), len(rows))
    for i, r in enumerate(rows):
        label = str(r.get("label", ""))
        if i > first_on and label and not label.startswith("on_") and "#" not in label:
            issues.error(where_of(sheet.name, r, "label"), f"첫 on_ 구간 아래에 on_이 아닌 label {label!r} (TR10)")
        if i + 1 < len(rows) and str(rows[i + 1].get("label", "")).startswith("on_"):
            way = flows_on(r, can_fail)
            msg = f"빈 {way}로 처리 구간 {rows[i + 1]['label']}에 흘러듦 (TR2-3)"
            if way in ("next", "else"):
                issues.error(where_of(sheet.name, r), msg)
            elif way == "fail":
                issues.warn(where_of(sheet.name, r), msg + " — 실패할 때만")
    for i, r in enumerate(rows):
        for k in JUMP_KEYS:
            v = r.get(k)
            if v is None:
                r[k] = i + 1 if i + 1 < len(rows) else -1  # -1 = 루틴 끝
            elif isinstance(v, str):
                refs.add(v)
                if v in labels:
                    r[k] = labels[v]
                else:
                    issues.error(where_of(sheet.name, r, k), f"없는 label {v!r} (4.6)")
    return labels


def section_rows(rows: List[Row], start: int, first_on: int, can_fail: Set[str]) -> List[Row]:
    """처리 구간에서 실제로 갈 수 있는 행 (label 해석 뒤 · next/else/fail을 따라감).
    본 루틴 영역(첫 on_ 위)으로 나가면 처리 구간 끝 (TR10)."""
    seen: Set[int] = set()
    todo = [start]
    while todo:
        i = todo.pop()
        if i < first_on or i >= len(rows) or i in seen:
            continue
        seen.add(i)
        r = rows[i]
        act = r.get("action")
        if act in ("end", "return"):
            continue
        keys = ["next"]
        if "cond" in r or act == "branch":
            keys.append("else")
        if act in can_fail or "start" in r or ("duration" in r and "end" in r):
            keys.append("fail")
        for k in keys:
            t = r.get(k)
            if isinstance(t, int) and t >= 0:
                todo.append(t)
    return [rows[i] for i in sorted(seen)]


def check_triggers(sheets: Dict[str, Sheet], refs: Set[str], can_fail: Set[str], issues: Issues) -> None:
    """트리거 시트 (4.12 · 부록 D4)."""
    for name, sheet in sheets.items():
        if sheet.kind != "trigger" or name[:-4] not in sheets:
            continue
        routine = sheets[name[:-4]]
        labels = routine.extra.get("labels", {})
        assert isinstance(labels, dict)
        is_event = name.startswith("event_")
        first_on = next((i for i, x in enumerate(routine.out_rows) if str(x.get("label", "")).startswith("on_")),
                        len(routine.out_rows))
        seen: Dict[str, int] = {}
        same: Dict[Tuple[object, object], int] = {}
        for r in sheet.out_rows:
            w = f"{name}:{r['_line']}"
            tid = str(r.get("id", ""))
            if tid in seen:
                issues.error(f"{w} id", f"트리거 id 중복 {tid!r} (앞 {seen[tid]}줄 · TR3)")
            seen[tid] = int(str(r["_line"]))
            if "cond" not in r:
                issues.error(f"{w} cond", "트리거 조건이 빈 칸 (TR3)")
            mode = r.get("mode")
            label = r.get("label")
            if mode in ("jump", "call"):
                if not isinstance(label, str):
                    issues.error(f"{w} label", f"{mode}인데 label 없음 (TR3)")
                    continue
                refs.add(label)
                if not label.startswith("on_"):
                    issues.error(f"{w} label", f"처리 구간 label은 on_으로 시작 (TR2-1): {label!r}")
                if label not in labels:
                    issues.error(f"{w} label", f"루틴 {routine.name}에 없는 label {label!r} (TR2-4)")
                    continue
                r["row"] = labels[label]
                section = section_rows(routine.out_rows, int(labels[label]), first_on, can_fail)
                acts = [s.get("action") for s in section]
                if mode == "jump" and "return" in acts:
                    issues.error(f"{w} label", f"jump 구간 {label}에 return (TR2-5 · TR4-2)")
                if mode == "call" and "return" not in acts:
                    issues.warn(f"{w} label", f"call 구간 {label}에 return 없음 (TR2-5)")
                if "end" in acts:
                    issues.warn(f"{w} label", f"처리 구간 {label} 안에 end (TR10)")
            elif mode == "bark":
                if "param" not in r:
                    issues.error(f"{w} param", "bark인데 대사(param)가 없음 (TR3)")
                if label is not None:
                    issues.error(f"{w} label", "bark에는 label을 쓰지 않음 (TR3)")
                if r.get("force") is True:
                    issues.warn(f"{w} force", "bark에 force (TR3)")
            if not is_event and "actor" in r:
                issues.error(f"{w} actor", "NPC 트리거에 actor (TR3)")
            if is_event and mode == "bark" and "actor" not in r:
                issues.error(f"{w} actor", "이벤트 bark에 actor 없음 (TR3)")
            key = (r.get("priority"), r.get("cond"))
            if key in same:
                issues.warn(f"{w}", f"같은 priority·같은 조건의 트리거 (앞 {same[key]}줄 · TR3)")
            same[key] = int(str(r["_line"]))


def process_routines(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues,
                     report: List[str]) -> Set[str]:
    """모든 루틴 시트: 펼치기 → label → 트리거. 가리켜진 label 이름 모음을 돌려줌."""
    tpl_sheet = sheets["tpl"]
    templates = load_templates(tpl_sheet, issues)
    owners = owner_rows(sheets)
    can_fail = {str(r["id"]) for r in sheets["action"].out_rows if r.get("fail_pre") or r.get("fail_run")}
    refs: Set[str] = set()
    used_templates: Set[str] = set()
    for name, sheet in sheets.items():
        if sheet.kind != "routine":
            continue
        state = Expanded()
        counter: Counter = Counter()
        rows = expand_rows(sheet.out_rows, sheet, tpl_sheet, templates, owners.get(name, {}),
                           state, issues, [], counter)
        used_templates.update(counter)
        _check_subst_refs(sheet, rows, tpl_sheet, ids, issues)
        sheet.extra["labels"] = resolve_labels(sheet, rows, state, can_fail, refs, issues)
        sheet.out_rows = rows
        report.extend(state.report)
    for t in templates.values():
        if t.name not in used_templates:
            report.append(f"- (안 쓰는 묶음) `{t.name}`")
    check_triggers(sheets, refs, can_fail, issues)
    return refs


def _check_subst_refs(sheet: Sheet, rows: List[Row], tpl_sheet: Sheet, ids: Dict[str, Set[str]],
                      issues: Issues) -> None:
    """묶음 값으로 채운 ref: 칸 검사 (D1 — label은 resolve_labels가 봄)."""
    for r in rows:
        keys = r.pop("_subst", [])
        assert isinstance(keys, list)
        for key in keys:
            t = tpl_sheet.type_of(key)
            if not t.startswith("ref:") or t == "ref:label":
                continue
            pool = ids.get(t[4:], set())
            if r.get(key) not in pool:
                issues.error(where_of(sheet.name, r, key), f"{t}에 없는 값 {r.get(key)!r}")

